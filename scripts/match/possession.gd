extends RefCounted
## Possession, pass selection, pass flight, interceptions and loose-ball recovery.
const FIELD := Vector2(105.0, 68.0)
const PASS_SPEED := 14.5
const CONTROL_RADIUS := 1.8
const INTERCEPTION_RADIUS := 1.10
const MIN_PASS_DISTANCE := 5.0
const MAX_PASS_DISTANCE := 32.0
const Calibration := preload("res://scripts/match/calibration.gd")
const DecisionModel := preload("res://scripts/match/decision_model.gd")
const TeamBrain := preload("res://scripts/match/team_brain.gd")

static func advance(players: Array, ball: Dictionary, possession_team: int, possession_player: int, possession_elapsed: float, delta: float, team_sheets: Array = [], rng: RandomNumberGenerator = null) -> Dictionary:
	var updated_ball: Dictionary = ball.duplicate(true)
	var next_team := possession_team
	var next_player := possession_player
	var next_elapsed := possession_elapsed
	if updated_ball.has("pass"):
		var flight: Dictionary = updated_ball["pass"].duplicate(true)
		var start: Vector2 = flight.start
		var target: Vector2 = flight.target
		var previous: Vector2 = updated_ball.get("position", start)
		flight.elapsed = float(flight.elapsed) + delta
		var duration := maxf(0.05, float(flight.duration))
		var progress := clampf(float(flight.elapsed) / duration, 0.0, 1.0)
		var current := start.lerp(target, progress)
		updated_ball["position"] = current
		updated_ball["velocity"] = (current - previous) / maxf(delta, 0.001)
		# An attacker who was offside when the ball was played commits an
		# offence when they become involved by touching/playing the ball.
		for candidate_index in flight.get("offside_players", []):
			var candidate := int(candidate_index)
			if candidate < 0 or candidate >= players.size():
				continue
			if int(players[candidate].get("team", -1)) != int(flight.team):
				continue
			if Vector2(players[candidate].get("position", current)).distance_to(current) <= CONTROL_RADIUS:
				updated_ball.erase("pass")
				updated_ball["position"] = current
				updated_ball["velocity"] = Vector2.ZERO
				return {
					"ball": updated_ball,
					"possession_team": -1,
					"possession_player": -1,
					"possession_elapsed": 0.0,
					"offside": {"team": int(flight.team), "position": Vector2(players[candidate].get("position", current))}
				}
		var interceptor := _find_interceptor(players, int(flight.team), previous, current)
		if interceptor >= 0:
			next_team = int(players[interceptor].team)
			next_player = int(players[interceptor].shirt) - 1
			next_elapsed = 0.0
			updated_ball.erase("pass")
			updated_ball["position"] = players[interceptor].position
			updated_ball["velocity"] = Vector2.ZERO
			updated_ball["last_touch_team"] = int(players[interceptor].team)
			updated_ball["in_play"] = true
		elif progress >= 1.0:
			var receiver_index := int(flight.receiver_index)
			if receiver_index >= 0 and receiver_index < players.size() and Vector2(players[receiver_index].position).distance_to(current) <= CONTROL_RADIUS:
				next_team = int(flight.team)
				next_player = int(players[receiver_index].shirt) - 1
				next_elapsed = 0.0
				updated_ball.erase("pass")
				updated_ball["position"] = players[receiver_index].position
				updated_ball["velocity"] = Vector2.ZERO
				updated_ball["last_touch_team"] = int(flight.team)
			else:
				updated_ball.erase("pass")
				next_team = -1
				next_player = -1
				next_elapsed = 0.0
		else:
			updated_ball["pass"] = flight
			next_team = -1
			next_player = -1
			next_elapsed = 0.0
	elif next_team >= 0:
		next_elapsed += delta
		var carrier_index := next_team * 11 + next_player
		if carrier_index >= 0 and carrier_index < players.size():
			var pressure := _nearest_opponent_distance(players, carrier_index)
			var tactics := _tactics_for(team_sheets, next_team)
			var tempo := int(tactics.get("tempo", 2))
			var decision_delay := Calibration.pass_delay_seconds(tempo)
			# Do not wait for a defender to be within tackling distance before
			# considering an escape pass. The threshold scales with the carrier's
			# awareness and composure; should_pass still rejects poor options.
			var pressure_triggered := next_elapsed < decision_delay and next_elapsed >= 3.2 and pressure <= DecisionModel.pressure_escape_distance(players[carrier_index])
			if next_elapsed >= decision_delay or pressure_triggered:
				var pass_choice := select_pass(players, carrier_index, team_sheets)
				if not pass_choice.is_empty():
					pass_choice["decision_reason"] = "pressure" if pressure_triggered else "tempo"
					pass_choice["decision_pressure_distance"] = pressure
					pass_choice["decision_possession_elapsed"] = next_elapsed
					var offside_state: Dictionary = TeamBrain.detect_offside(players, Vector2(pass_choice.get("start", Vector2.ZERO)))
					pass_choice["offside_players"] = offside_state.get("players", []).duplicate()
					# Execute the chosen pass through the same seeded RNG as the rest
					# of the match. A good decision can still be technically misplaced.
					var receiver_index := int(pass_choice.get("receiver_index", -1))
					if receiver_index >= 0 and receiver_index < players.size():
						var receiver: Dictionary = players[receiver_index]
						var execution_quality := pass_execution_quality(players[carrier_index], receiver, pass_choice)
						pass_choice["execution_quality"] = execution_quality
						pass_choice["intended_target"] = pass_choice.target
						var random_source := rng
						if random_source == null:
							random_source = RandomNumberGenerator.new()
							random_source.seed = 1
						if random_source.randf() > execution_quality:
							var distance := Vector2(pass_choice.start).distance_to(Vector2(pass_choice.target))
							var pressure_penalty := maxf(0.0, 3.0 - pressure) * 0.35
							var miss_distance := random_source.randf_range(1.8, 3.2) + distance * (1.0 - execution_quality) * 0.55 + pressure_penalty
							var miss_angle := random_source.randf_range(0.0, TAU)
							pass_choice["target"] = (Vector2(pass_choice.target) + Vector2.RIGHT.rotated(miss_angle) * miss_distance).clamp(Vector2(0.5, 0.5), FIELD - Vector2(0.5, 0.5))
							pass_choice["execution_outcome"] = "misplaced"
						else:
							var small_error := random_source.randf_range(0.0, (1.0 - execution_quality) * 1.2)
							var small_angle := random_source.randf_range(0.0, TAU)
							pass_choice["target"] = (Vector2(pass_choice.target) + Vector2.RIGHT.rotated(small_angle) * small_error).clamp(Vector2(0.5, 0.5), FIELD - Vector2(0.5, 0.5))
							pass_choice["execution_outcome"] = "accurate"
					pass_choice["actual_target"] = pass_choice.target
					updated_ball["pass"] = pass_choice
					# The passer is the last player to touch the ball until another
					# player controls or deflects it. Restart decisions rely on this.
					updated_ball["last_touch_team"] = int(pass_choice.team)
					updated_ball["position"] = pass_choice.start
					updated_ball["velocity"] = (pass_choice.target - pass_choice.start).normalized() * PASS_SPEED
					next_team = -1
					next_player = -1
					next_elapsed = 0.0
	else:
		var claimant := _find_loose_ball_claimant(players, Vector2(updated_ball.get("position", Vector2.ZERO)))
		if claimant >= 0:
			next_team = int(players[claimant].team)
			next_player = int(players[claimant].shirt) - 1
			next_elapsed = 0.0
			updated_ball["position"] = players[claimant].position
			updated_ball["velocity"] = Vector2.ZERO
			updated_ball["last_touch_team"] = int(players[claimant].team)
	return {
		"ball": updated_ball,
		"possession_team": next_team,
		"possession_player": next_player,
		"possession_elapsed": next_elapsed
	}

static func select_pass(players: Array, carrier_index: int, team_sheets: Array = []) -> Dictionary:
	if carrier_index < 0 or carrier_index >= players.size():
		return {}
	var carrier: Dictionary = players[carrier_index]
	var team := int(carrier.team)
	var origin: Vector2 = carrier.position
	var direction := 1.0 if team == 0 else -1.0
	var tactics := _tactics_for(team_sheets, team)
	var passing_style := int(tactics.get("passing", 2))
	var width_level := int(tactics.get("width", 1))
	var risk_level := int(tactics.get("risk", tactics.get("mentality", 2)))
	var carrier_pressure := _nearest_opponent_distance(players, carrier_index)
	var max_distance := Calibration.pass_range(passing_style)
	var best_score := -INF
	var best: Dictionary = {}
	for i in players.size():
		if i == carrier_index or int(players[i].team) != team:
			continue
		var receiver: Dictionary = players[i]
		var receiver_position: Vector2 = receiver.position
		if is_offside_at_pass(players, team, i, origin):
			continue
		var distance := origin.distance_to(receiver_position)
		if distance < MIN_PASS_DISTANCE or distance > max_distance:
			continue
		var travel_time := distance / PASS_SPEED
		var receiver_speed := Calibration.player_speed(receiver)
		var predicted_target := receiver_position + Vector2(receiver.get("velocity", Vector2.ZERO)) * travel_time
		var lead_distance := DecisionModel.pass_lead_distance(receiver, travel_time, direction)
		predicted_target.x += direction * lead_distance
		predicted_target = predicted_target.clamp(Vector2(0.5, 0.5), FIELD - Vector2(0.5, 0.5))
		var arrival_time := receiver_position.distance_to(predicted_target) / maxf(receiver_speed, 0.1)
		if arrival_time > travel_time + 0.15:
			continue
		var forward_gain := (predicted_target.x - origin.x) * direction
		var lane_clearance := _lane_clearance(players, team, origin, predicted_target)
		var receiver_pressure := _nearest_opponent_to_point(players, team, predicted_target)
		var score := DecisionModel.pass_utility(carrier, receiver, forward_gain, distance, lane_clearance, arrival_time, passing_style, receiver_pressure)
		score += DecisionModel.build_up_utility(forward_gain, predicted_target.y - origin.y, carrier_pressure, receiver_pressure, width_level, risk_level)
		if score > best_score:
			best_score = score
			best = {
				"decision_score": score,
				"team": team,
				"passer_index": carrier_index,
				"receiver_index": i,
				"receiver_shirt": int(receiver.shirt),
				"start": origin,
				"target": predicted_target,
				"elapsed": 0.0,
				"duration": maxf(0.18, origin.distance_to(predicted_target) / PASS_SPEED),
				"arrival_time": arrival_time,
				"lane_clearance": lane_clearance,
				"receiver_pressure": receiver_pressure,
				"carrier_pressure": carrier_pressure,
				"lead_distance": lead_distance
			}
	# Do not force a pass just because a teammate is technically reachable.
	# Low-quality options are rejected; the carrier keeps possession and can
	# move, protect the ball or reassess on the next simulation tick.
	if not best.is_empty() and not DecisionModel.should_pass(carrier, best_score, passing_style, carrier_pressure):
		return {}
	return best

## Technical execution quality is separate from choosing the right option.
## The result responds to the passer, receiver, distance and release pressure.
static func pass_execution_quality(passer: Dictionary, receiver: Dictionary, pass_data: Dictionary) -> float:
	var passing := Calibration.effective_attribute(passer, "passing") / 100.0
	var vision := Calibration.effective_attribute(passer, "vision") / 100.0
	var technique := Calibration.effective_attribute(passer, "technique") / 100.0
	var first_touch := Calibration.effective_attribute(receiver, "first_touch") / 100.0
	var skill := passing * 0.55 + vision * 0.25 + technique * 0.10 + first_touch * 0.10
	var start: Vector2 = pass_data.get("start", Vector2.ZERO)
	var target: Vector2 = pass_data.get("target", start)
	var distance := start.distance_to(target)
	var pressure := float(pass_data.get("carrier_pressure", 99.0))
	var distance_cost := clampf(distance / 32.0, 0.0, 1.0) * 0.075
	var pressure_cost := clampf((3.0 - pressure) / 3.0, 0.0, 1.0) * 0.085
	var fatigue_cost := (1.0 - clampf(float(passer.get("stamina_current", passer.get("stamina", 100.0))) / 100.0, 0.0, 1.0)) * 0.06
	return clampf(0.72 + skill * 0.24 - distance_cost - pressure_cost - fatigue_cost, 0.58, 0.975)

## Law 11: a teammate is offside at the moment the ball is played if they are
## in the opponents' half and nearer the goal line than both ball and second-last opponent.
static func is_offside_at_pass(players: Array, attacking_team: int, receiver_index: int, ball_position: Vector2) -> bool:
	if receiver_index < 0 or receiver_index >= players.size() or int(players[receiver_index].get("team", -1)) != attacking_team:
		return false
	var direction := 1.0 if attacking_team == 0 else -1.0
	var receiver_x := float(Vector2(players[receiver_index].get("position", Vector2.ZERO)).x)
	var in_opponent_half := receiver_x > 52.5 if attacking_team == 0 else receiver_x < 52.5
	if not in_opponent_half:
		return false
	var defenders: Array[float] = []
	for player in players:
		if int(player.get("team", -1)) != attacking_team:
			defenders.append(float(Vector2(player.get("position", Vector2.ZERO)).x))
	defenders.sort()
	if defenders.size() < 2:
		return false
	var second_last := defenders[defenders.size() - 2] if attacking_team == 0 else defenders[1]
	var beyond_ball := receiver_x > ball_position.x + 0.2 if attacking_team == 0 else receiver_x < ball_position.x - 0.2
	var beyond_defence := receiver_x > second_last + 0.2 if attacking_team == 0 else receiver_x < second_last - 0.2
	return beyond_ball and beyond_defence

static func estimate_arrival_time(player: Dictionary, target: Vector2) -> float:
	var speed := Calibration.player_speed(player)
	return Vector2(player.get("position", Vector2.ZERO)).distance_to(target) / maxf(speed, 0.1)

static func _tactics_for(team_sheets: Array, team: int) -> Dictionary:
	if team < 0 or team >= team_sheets.size() or not (team_sheets[team] is Dictionary):
		return {}
	var sheet: Dictionary = team_sheets[team]
	var tactics: Variant = sheet.get("tactics", sheet.get("tactic", {}))
	return tactics if tactics is Dictionary else {}

static func _nearest_opponent_distance(players: Array, carrier_index: int) -> float:
	var carrier: Dictionary = players[carrier_index]
	var best := INF
	for i in players.size():
		if int(players[i].team) == int(carrier.team):
			continue
		best = minf(best, Vector2(players[i].position).distance_to(Vector2(carrier.position)))
	return best

static func _nearest_opponent_to_point(players: Array, team: int, point: Vector2) -> float:
	var nearest := INF
	for player in players:
		if int(player.get("team", -1)) == team:
			continue
		nearest = minf(nearest, Vector2(player.get("position", point)).distance_to(point))
	return nearest if is_finite(nearest) else 99.0

static func _lane_clearance(players: Array, team: int, start: Vector2, finish: Vector2) -> float:
	var nearest := INF
	for player in players:
		if int(player.team) == team:
			continue
		# A defender pressing the carrier can be close to the ball without
		# occupying the actual passing lane. Ignore that immediate contact
		# radius here; interception checks independently handle the pass flight.
		if Vector2(player.position).distance_to(start) < 1.5:
			continue
		nearest = minf(nearest, _distance_to_segment(Vector2(player.position), start, finish))
	return nearest if is_finite(nearest) else 20.0

static func _find_interceptor(players: Array, passing_team: int, start: Vector2, finish: Vector2) -> int:
	var best_index := -1
	var best_distance := INTERCEPTION_RADIUS
	for i in players.size():
		if int(players[i].team) == passing_team:
			continue
		var defender_end: Vector2 = players[i].get("position", start)
		var defender_start: Vector2 = players[i].get("previous_position", defender_end)
		# A defender within the immediate 1.5m pressure radius is challenging the
		# carrier, not intercepting a pass that has already travelled. The
		# tackle system owns that release-point contact; beyond it, compare both
		# moving paths over the same tick. This matches the pressure trigger and
		# avoids turning almost every pressured pass into an instant turnover.
		if defender_start.distance_to(start) < 1.5:
			continue
		var distance := _moving_path_clearance(start, finish, defender_start, defender_end)
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return best_index

## Minimum separation between two objects moving linearly over the same tick.
## Relative motion turns the two paths into one segment from t=0 to t=1.
static func _moving_path_clearance(ball_start: Vector2, ball_end: Vector2, player_start: Vector2, player_end: Vector2) -> float:
	var relative_start := player_start - ball_start
	var relative_motion := (player_end - player_start) - (ball_end - ball_start)
	var denominator := relative_motion.length_squared()
	var progress := 0.0
	if denominator > 0.0001:
		progress = clampf(-relative_start.dot(relative_motion) / denominator, 0.0, 1.0)
	return (relative_start + relative_motion * progress).length()

static func _find_loose_ball_claimant(players: Array, position: Vector2) -> int:
	var best_index := -1
	var best_distance := CONTROL_RADIUS
	for i in players.size():
		var distance := Vector2(players[i].position).distance_to(position)
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return best_index

static func _distance_to_segment(point: Vector2, start: Vector2, finish: Vector2) -> float:
	var segment := finish - start
	var length_squared := segment.length_squared()
	if length_squared <= 0.0001:
		return point.distance_to(start)
	var projection := clampf((point - start).dot(segment) / length_squared, 0.0, 1.0)
	return point.distance_to(start + segment * projection)
