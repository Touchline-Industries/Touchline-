extends RefCounted
## Formation-aware team behaviour: support, pressing, marking and offside-line reads.
const DecisionModel := preload("res://scripts/match/decision_model.gd")
const Endurance := preload("res://scripts/match/endurance.gd")
const FIELD := Vector2(105.0, 68.0)
const CENTER := Vector2(52.5, 34.0)

static func calculate(players: Array, ball: Dictionary, possession_team: int, team_sheets: Array, transition_team: int = -1, possession_player: int = -1) -> Dictionary:
	var ball_position: Vector2 = ball.get("position", CENTER)
	var targets: Array = []
	for player in players:
		targets.append(Vector2(player.get("position", CENTER)))
	var pressers := {0: [], 1: []}
	var marked := {0: [], 1: []}
	for team in 2:
		var direction := 1.0 if team == 0 else -1.0
		var has_ball := team == possession_team
		var carrier_index := _carrier_index(players, team, possession_team, ball_position, possession_player)
		var tactic := _tactics_for(team_sheets, team)
		var width_level := clampf(float(tactic.get("width", 1)), 1.0, 3.0)
		var line_level := clampf(float(tactic.get("line", 1)), 1.0, 3.0)
		var press_level := clampi(int(tactic.get("press", 1)), 1, 3)
		var width_factor := 0.78 + width_level * 0.12
		for i in players.size():
			var player: Dictionary = players[i]
			if int(player.get("team", -1)) != team:
				continue
			var home: Vector2 = player.get("home_position", player.get("position", CENTER))
			var target := home
			var horizontal_shift := clampf((ball_position.x - CENTER.x) * 0.18, -8.0, 8.0)
			var vertical_shift := clampf((ball_position.y - CENTER.y) * 0.20, -7.0, 7.0)
			target.x += horizontal_shift
			target.y = CENTER.y + (home.y - CENTER.y) * width_factor + vertical_shift
			if has_ball:
				if i == carrier_index:
					# Carrier movement is space-seeking rather than a fixed sprint.
					# Advance into open grass, but evade a nearby defender laterally
					# when the direct route is crowded.
					var carrier_position: Vector2 = player.get("position", CENTER)
					var nearest_distance := INF
					var nearest_opponent := CENTER
					for opponent in players:
						if int(opponent.get("team", -1)) == team or bool(opponent.get("is_goalkeeper", false)):
							continue
						var opponent_position: Vector2 = opponent.get("position", CENTER)
						var opponent_distance := carrier_position.distance_to(opponent_position)
						if opponent_distance < nearest_distance:
							nearest_distance = opponent_distance
							nearest_opponent = opponent_position
					var forward_space := (FIELD.x - carrier_position.x) if direction > 0.0 else carrier_position.x
					var nearby_options := _nearby_support_count(players, team, i, carrier_position, 14.0)
					var risk_level := int(tactic.get("risk", tactic.get("mentality", 2)))
					var carries_ball := DecisionModel.should_dribble(player, nearest_distance, forward_space, nearby_options, risk_level)
					var dribble_direction := Vector2(direction, 0.0)
					if carries_ball and nearest_distance < 5.5:
						var evade_side := -1.0 if carrier_position.y <= nearest_opponent.y else 1.0
						dribble_direction = Vector2(direction * 0.55, evade_side * 0.85).normalized()
					var advance_distance := clampf(nearest_distance * 1.1, 2.5, 7.0) if carries_ball else 3.5
					target = _inside_field(carrier_position + dribble_direction * advance_distance)
				var role := str(player.get("role", "Balanced")).to_lower()
				var forward_push := 2.0
				if "attack" in role or "forward" in role or "wing" in role:
					forward_push = 6.0
				elif "defend" in role or "back" in role:
					forward_push = 1.0
				else:
					forward_push = 3.8
				target.x += direction * (forward_push + (line_level - 2.0) * 1.5)
			else:
				target.x += direction * ((line_level - 2.0) * 2.0)
			targets[i] = _inside_field(target)
			if bool(player.get("is_goalkeeper", false)):
				var keeper_target: Vector2 = targets[i]
				var own_goal_x := 4.0 if team == 0 else FIELD.x - 4.0
				var ball_distance_from_goal := maxf(0.0, (ball_position.x - own_goal_x) * direction)
				if i == carrier_index:
					# A goalkeeper in possession distributes the ball; they do not
					# become an outfield dribbler or carry the ball upfield.
					keeper_target.x = own_goal_x + direction * 2.5
					keeper_target.y = lerpf(CENTER.y, ball_position.y, 0.20)
				else:
					var keeper_depth := DecisionModel.goalkeeper_depth(player, ball_distance_from_goal, int(line_level))
					keeper_target.x = own_goal_x + direction * keeper_depth
					keeper_target.y = DecisionModel.goalkeeper_lateral_tracking(player, ball_position.y)
					# Sweep only for a loose ball or an opponent's pass when the keeper
					# has a realistic chance of reaching it before the nearest attacker.
					var incoming_threat := possession_team < 0
					if ball.has("pass"):
						incoming_threat = int(ball["pass"].get("team", team)) != team
					if incoming_threat and ball_distance_from_goal <= 28.0:
						var keeper_distance := Vector2(player.get("position", CENTER)).distance_to(ball_position)
						var attacker_distance := _nearest_opponent_distance(players, team, ball_position)
						if DecisionModel.goalkeeper_should_sweep(player, keeper_distance, attacker_distance, ball_distance_from_goal, int(line_level)):
							keeper_target = ball_position
				targets[i] = _inside_field(keeper_target)
		if not has_ball:
			var selected_pressers := _stable_pressers(players, team, ball_position, 3 + press_level)
			pressers[team] = selected_pressers
			var is_transition := team == transition_team
			if is_transition:
				# On the first tick after losing the ball, only the nearest two
				# players counterpress. Everyone else recovers toward goal-side
				# cover instead of chasing the new carrier.
				for rank in selected_pressers.size():
					var index := int(selected_pressers[rank])
					var defender: Dictionary = players[index]
					var distance := Vector2(defender.get("position", CENTER)).distance_to(ball_position)
					var urgency := DecisionModel.counterpress_utility(defender, distance, press_level)
					if rank < 2 and urgency >= 0.48:
						var player_position: Vector2 = defender.get("position", CENTER)
						var side := -1.0 if player_position.y < ball_position.y else 1.0
						targets[index] = _inside_field(ball_position + Vector2(-direction * 2.0, side * 1.2))
					else:
						var home_position: Vector2 = defender.get("home_position", defender.get("position", CENTER))
						var own_goal_x := 4.0 if team == 0 else FIELD.x - 4.0
						var recovery_lane := Vector2(own_goal_x + direction * 24.0, home_position.y)
						var recovery := home_position.lerp(recovery_lane, 0.35)
						targets[index] = _inside_field(recovery)
				for index in _nearest_outfield(players, team, ball_position, 11):
					if selected_pressers.has(index):
						continue
					var defender: Dictionary = players[int(index)]
					var home_position: Vector2 = defender.get("home_position", defender.get("position", CENTER))
					var own_goal_x := 4.0 if team == 0 else FIELD.x - 4.0
					var recovery_lane := Vector2(own_goal_x + direction * 24.0, home_position.y)
					var recovery := home_position.lerp(recovery_lane, 0.35)
					targets[int(index)] = _inside_field(recovery)
			for rank in selected_pressers.size():
				if is_transition:
					continue
				var index := int(selected_pressers[rank])
				var defender: Dictionary = players[index]
				var player_position: Vector2 = defender.get("position", CENTER)
				var distance_to_ball := player_position.distance_to(ball_position)
				var nearby_support := _nearby_defensive_support(players, team, index, ball_position, 12.0)
				var commits_to_press := DecisionModel.should_press(defender, distance_to_ball, press_level, nearby_support)
				# The nearest defender is the first presser. The second defender
				# must earn a press through the utility model: otherwise two players
				# abandon their lanes and collapse onto one carrier, leaving easy
				# outlets and unrealistic crowding. High press/support can still
				# send a second defender when the situation justifies it.
				if rank == 0 and distance_to_ball <= 24.0:
					commits_to_press = true
				# A loose ball must always be contested by the closest player.
				if possession_team < 0 and rank == 0:
					commits_to_press = true
				if commits_to_press:
					var side := -1.0 if player_position.y < ball_position.y else 1.0
					var approach_distance := 2.7 + float(rank) * 1.7
					var press_target := ball_position - Vector2(direction * approach_distance, side * (1.7 + rank * 0.6))
					if possession_team < 0 and rank == 0:
						press_target = ball_position
					targets[index] = _inside_field(press_target)
				else:
					var home_position: Vector2 = defender.get("home_position", player_position)
					var cover_direction := Vector2(-direction, 0.0)
					var cover_target := home_position.lerp(ball_position + cover_direction * 5.0, 0.18)
					targets[index] = _inside_field(cover_target)
			var mark_assignments := _assign_marks(players, team, selected_pressers, ball_position)
			marked[team] = mark_assignments.keys()
			for defender_index in mark_assignments:
				var opponent_index := int(mark_assignments[defender_index])
				var opponent_position: Vector2 = DecisionModel.predict_runner_position(players[opponent_index], 0.55)
				var defender: Dictionary = players[int(defender_index)]
				var goal_side := opponent_position - Vector2(direction * 2.2, 0.0)
				var home_position: Vector2 = defender.get("home_position", CENTER)
				var mark_target := goal_side.lerp(home_position, 0.30)
				# Coordinate the mark with nearby teammates. If another defender
				# already occupies the same cover pocket, preserve more of this
				# player's home lane instead of collapsing two defenders together.
				var nearby_coverage := _teammate_coverage(players, team, int(defender_index), mark_target, 5.5)
				var own_goal := Vector2(4.0 if team == 0 else FIELD.x - 4.0, CENTER.y)
				var goal_lane_distance := mark_target.distance_to(own_goal)
				var threat := clampf((35.0 - opponent_position.distance_to(own_goal)) / 30.0, 0.0, 1.0)
				var cover_utility := DecisionModel.defensive_cover_utility(defender, goal_lane_distance, threat, nearby_coverage)
				var home_weight := clampf(0.22 + nearby_coverage * 0.35 - cover_utility * 0.12, 0.18, 0.62)
				mark_target = goal_side.lerp(home_position, home_weight)
				targets[int(defender_index)] = _inside_field(mark_target)
		else:
			var attacking_transition := transition_team >= 0 and transition_team != team
			var support_indices := _stable_supporters(players, team, carrier_index, ball_position, 3)
			if attacking_transition:
				support_indices = _transition_supporters(players, team, carrier_index, ball_position, direction, 3)
			for rank in support_indices.size():
				var index := int(support_indices[rank])
				var player: Dictionary = players[index]
				var home: Vector2 = player.get("home_position", CENTER)
				var lateral := signf(home.y - CENTER.y)
				var player_position: Vector2 = player.get("position", CENTER)
				var forward_space := (FIELD.x - player_position.x) if direction > 0.0 else player_position.x
				var nearest_opponent_distance := _nearest_opponent_distance(players, team, player_position)
				var pressure := 1.0 - clampf(nearest_opponent_distance / 12.0, 0.0, 1.0)
				var support_role := DecisionModel.attacking_support_role(player, home.y, CENTER.y, forward_space, rank) if attacking_transition else DecisionModel.settled_support_role(player, home.y, CENTER.y, forward_space, int(width_level), rank, pressure)
				var forward_run := clampf(8.0 + Endurance.effective_rating(player, "pace") * 0.09 + Endurance.effective_rating(player, "off_the_ball") * 0.07, 8.0, 23.0)
				var run_target := ball_position + Vector2(direction * (5.0 + rank * 3.0), lateral * (4.0 + rank * 2.5))
				if support_role == "overlap":
					run_target = ball_position + Vector2(direction * forward_run * (0.85 if attacking_transition else 0.55), lateral * (12.0 if attacking_transition else 9.0))
				elif support_role == "underlap":
					run_target = ball_position + Vector2(direction * forward_run * (1.0 if attacking_transition else 0.55), lateral * 4.0)
				elif support_role == "outlet":
					run_target = ball_position + Vector2(-direction * 5.0, lateral * 8.0)
				elif support_role == "hold":
					run_target = home.lerp(ball_position, 0.22)
				else:
					run_target = ball_position + Vector2(direction * forward_run, lateral * 7.0)
				run_target.y = lerpf(run_target.y, home.y, 0.30)
				targets[index] = _inside_field(run_target)

	var offside := detect_offside(players, ball_position)
	return {
		"targets": targets,
		"pressers": pressers,
		"marked": marked,
		"offside_team": int(offside.team),
		"offside_players": offside.players,
		"offside_lines": offside.lines
	}

static func detect_offside(players: Array, ball_position: Vector2) -> Dictionary:
	var offenders: Array = []
	var lines := {0: 0.0, 1: 0.0}
	for attacking_team in 2:
		var defending_team := 1 - attacking_team
		var direction := 1.0 if attacking_team == 0 else -1.0
		var defender_x: Array[float] = []
		for player in players:
			if int(player.get("team", -1)) == defending_team:
				defender_x.append(float(Vector2(player.get("position", CENTER)).x))
		defender_x.sort()
		var second_last := 0.0
		if defender_x.size() >= 2:
			second_last = defender_x[defender_x.size() - 2] if attacking_team == 0 else defender_x[1]
		elif defender_x.size() == 1:
			second_last = defender_x[0]
		else:
			second_last = CENTER.x
		var line := maxf(ball_position.x, second_last) if attacking_team == 0 else minf(ball_position.x, second_last)
		lines[attacking_team] = line
		for i in players.size():
			var player: Dictionary = players[i]
			if int(player.get("team", -1)) != attacking_team or bool(player.get("is_goalkeeper", false)):
				continue
			var x := float(Vector2(player.get("position", CENTER)).x)
			var in_opponent_half := x > CENTER.x if attacking_team == 0 else x < CENTER.x
			var beyond_line := x > line + 0.2 if attacking_team == 0 else x < line - 0.2
			if in_opponent_half and beyond_line:
				offenders.append(i)
	return {"team": -1 if offenders.is_empty() else (0 if float(Vector2(players[int(offenders[0])].position).x) > CENTER.x else 1), "players": offenders, "lines": lines}

static func _tactics_for(team_sheets: Array, team: int) -> Dictionary:
	if team >= team_sheets.size() or not (team_sheets[team] is Dictionary):
		return {}
	var sheet: Dictionary = team_sheets[team]
	var tactics: Variant = sheet.get("tactics", sheet.get("tactic", {}))
	return tactics if tactics is Dictionary else {}

static func _nearest_outfield(players: Array, team: int, point: Vector2, count: int) -> Array:
	var candidates: Array = []
	for i in players.size():
		if int(players[i].get("team", -1)) == team and not bool(players[i].get("is_goalkeeper", false)):
			candidates.append({"index": i, "distance": Vector2(players[i].get("position", CENTER)).distance_to(point)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) < float(b.distance))
	var result: Array = []
	for i in mini(count, candidates.size()):
		result.append(int(candidates[i].index))
	return result

static func _transition_supporters(players: Array, team: int, carrier_index: int, point: Vector2, direction: float, count: int) -> Array:
	var candidates: Array = []
	for i in players.size():
		var player: Dictionary = players[i]
		if int(player.get("team", -1)) != team or i == carrier_index or bool(player.get("is_goalkeeper", false)):
			continue
		var position: Vector2 = player.get("position", CENTER)
		var distance := position.distance_to(point)
		var forward_space := (FIELD.x - position.x) if direction > 0.0 else position.x
		var utility := DecisionModel.attacking_transition_utility(player, distance, forward_space, 0.5)
		candidates.append({"index": i, "utility": utility})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.utility) > float(b.utility))
	var result: Array = []
	for i in mini(count, candidates.size()):
		result.append(int(candidates[i].index))
	return result

static func _stable_pressers(players: Array, team: int, point: Vector2, count: int) -> Array:
	var nearest := _nearest_outfield(players, team, point, count)
	var cutoff := INF
	if not nearest.is_empty():
		cutoff = Vector2(players[int(nearest[nearest.size() - 1])].get("position", CENTER)).distance_to(point)
	var retained: Array = []
	for i in players.size():
		var player: Dictionary = players[i]
		if int(player.get("team", -1)) != team or bool(player.get("is_goalkeeper", false)):
			continue
		var distance := Vector2(player.get("position", CENTER)).distance_to(point)
		if bool(player.get("pressing_assignment", false)) and distance <= cutoff + 3.5:
			retained.append(i)
	for index in nearest:
		if retained.size() >= count:
			break
		if not retained.has(index):
			retained.append(index)
	# Retain only the required number of assignments. Keeping overflow
	# candidates marked as active caused the retained set to depend on array
	# order when several players were within the hysteresis band.
	retained.sort_custom(func(a: int, b: int) -> bool:
		var da := Vector2(players[a].get("position", CENTER)).distance_to(point)
		var db := Vector2(players[b].get("position", CENTER)).distance_to(point)
		return da < db if not is_equal_approx(da, db) else a < b)
	retained = retained.slice(0, count)
	for i in players.size():
		if int(players[i].get("team", -1)) == team and not bool(players[i].get("is_goalkeeper", false)):
			players[i]["pressing_assignment"] = retained.has(i)
	return retained

static func _stable_supporters(players: Array, team: int, carrier_index: int, point: Vector2, count: int) -> Array:
	var nearest := _nearest_supporters(players, team, carrier_index, point, count)
	var cutoff := INF
	if not nearest.is_empty():
		cutoff = Vector2(players[int(nearest[nearest.size() - 1])].get("position", CENTER)).distance_to(point)
	var retained: Array = []
	for i in players.size():
		var player: Dictionary = players[i]
		if int(player.get("team", -1)) != team or i == carrier_index or bool(player.get("is_goalkeeper", false)):
			continue
		var distance := Vector2(player.get("position", CENTER)).distance_to(point)
		if bool(player.get("support_assignment", false)) and distance <= cutoff + 3.5:
			retained.append(i)
	for index in nearest:
		if retained.size() >= count:
			break
		if not retained.has(index):
			retained.append(index)
	retained.sort_custom(func(a: int, b: int) -> bool:
		var da := Vector2(players[a].get("position", CENTER)).distance_to(point)
		var db := Vector2(players[b].get("position", CENTER)).distance_to(point)
		return da < db if not is_equal_approx(da, db) else a < b)
	retained = retained.slice(0, count)
	for i in players.size():
		if int(players[i].get("team", -1)) == team:
			players[i]["support_assignment"] = retained.has(i)
	return retained

static func _nearest_supporters(players: Array, team: int, carrier_index: int, point: Vector2, count: int) -> Array:
	var result: Array = []
	for index in _nearest_outfield(players, team, point, 11):
		if int(index) != carrier_index:
			result.append(index)
			if result.size() >= count:
				break
	return result




static func _nearest_opponent_distance(players: Array, team: int, point: Vector2) -> float:
	var nearest := INF
	for opponent in players:
		if int(opponent.get("team", -1)) == team or bool(opponent.get("is_goalkeeper", false)):
			continue
		nearest = minf(nearest, point.distance_to(Vector2(opponent.get("position", CENTER))))
	return nearest

static func _nearby_support_count(players: Array, team: int, carrier_index: int, point: Vector2, radius: float) -> int:
	var count := 0
	for i in players.size():
		if i == carrier_index or int(players[i].get("team", -1)) != team or bool(players[i].get("is_goalkeeper", false)):
			continue
		if Vector2(players[i].get("position", CENTER)).distance_to(point) <= radius:
			count += 1
	return count

static func _nearby_defensive_support(players: Array, team: int, defender_index: int, ball_position: Vector2, radius: float) -> int:
	var count := 0
	for i in players.size():
		if i == defender_index or int(players[i].get("team", -1)) != team or bool(players[i].get("is_goalkeeper", false)):
			continue
		if Vector2(players[i].get("position", CENTER)).distance_to(ball_position) <= radius:
			count += 1
	return count


static func _teammate_coverage(players: Array, team: int, defender_index: int, target: Vector2, radius: float) -> float:
	var count := 0
	for i in players.size():
		if i == defender_index or int(players[i].get("team", -1)) != team or bool(players[i].get("is_goalkeeper", false)):
			continue
		if Vector2(players[i].get("position", CENTER)).distance_to(target) <= radius:
			count += 1
	return clampf(float(count) / 2.0, 0.0, 1.0)

static func _assign_marks(players: Array, team: int, pressers: Array, ball_position: Vector2) -> Dictionary:
	var assignments := {}
	var used_opponents: Array = []
	var defenders := _nearest_outfield(players, team, ball_position, 11)
	var direction := 1.0 if team == 0 else -1.0
	var own_goal := Vector2(4.0 if team == 0 else FIELD.x - 4.0, CENTER.y)
	for defender_index in defenders:
		if pressers.has(defender_index):
			continue
		var defender: Dictionary = players[defender_index]
		var defender_position: Vector2 = defender.get("position", CENTER)
		var best_index := -1
		var best_utility := -INF
		var previous_mark := int(defender.get("marked_opponent_index", -1))
		for opponent_index in players.size():
			var opponent: Dictionary = players[opponent_index]
			if int(opponent.get("team", -1)) == team or bool(opponent.get("is_goalkeeper", false)) or used_opponents.has(opponent_index):
				continue
			var opponent_position: Vector2 = opponent.get("position", CENTER)
			var predicted_position := DecisionModel.predict_runner_position(opponent, 0.55)
			var distance := defender_position.distance_to(predicted_position)
			if distance > 24.0:
				continue
			var goal_distance := predicted_position.distance_to(own_goal)
			var centrality := 1.0 - clampf(absf(predicted_position.y - CENTER.y) / 34.0, 0.0, 1.0)
			var utility := DecisionModel.marking_utility(defender, opponent, distance, goal_distance, centrality)
			utility += DecisionModel.runner_threat_utility(opponent, goal_distance, centrality) * 0.30
			# Prefer goal-side protection: a threatening attacker between the
			# defender and their own goal is more urgent to track.
			var goal_side := (opponent_position.x - defender_position.x) * direction > 0.0
			if goal_side:
				utility += 0.12
			# Keep the existing opponent unless a new assignment is meaningfully
			# better; tiny position changes should not make defenders swap marks.
			if opponent_index == previous_mark:
				utility += 0.45
			if utility > best_utility:
				best_utility = utility
				best_index = opponent_index
		if best_index >= 0:
			assignments[defender_index] = best_index
			used_opponents.append(best_index)
			defender["marked_opponent_index"] = best_index
		else:
			defender["marked_opponent_index"] = -1
		players[defender_index] = defender
	return assignments

static func _carrier_index(players: Array, team: int, possession_team: int, ball_position: Vector2, possession_player: int = -1) -> int:
	if possession_team == team and possession_player >= 0:
		var exact_index := team * 11 + possession_player
		if exact_index >= 0 and exact_index < players.size() and int(players[exact_index].get("team", -1)) == team:
			return exact_index
	if possession_team == team:
		for i in players.size():
			if int(players[i].get("team", -1)) == team and Vector2(players[i].get("position", CENTER)).distance_to(ball_position) <= 2.5:
				return i
	return -1

static func _inside_field(position: Vector2) -> Vector2:
	return position.clamp(Vector2(0.5, 0.5), FIELD - Vector2(0.5, 0.5))
