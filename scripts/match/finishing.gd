extends RefCounted
## Shot decisions, keeper outcomes, rebounds and tackles.
const FIELD := Vector2(105.0, 68.0)
const Endurance := preload("res://scripts/match/endurance.gd")
const Calibration := preload("res://scripts/match/calibration.gd")
const GOAL_Y := 34.0
const GOAL_HALF_WIDTH := 3.66
const MAX_SHOT_DISTANCE := 25.0
const SHOT_BLOCK_RADIUS := 0.85

static func shot_angle_quality(position: Vector2, goal_x: float) -> float:
	## Normalized subtended angle between the two goalposts (7.32m width).
	## Eliminates inflated angle quality from extreme wide positions or the byline.
	var near_post := Vector2(goal_x, GOAL_Y - GOAL_HALF_WIDTH)
	var far_post := Vector2(goal_x, GOAL_Y + GOAL_HALF_WIDTH)
	var to_near := near_post - position
	var to_far := far_post - position
	if to_near.length_squared() < 0.0001 or to_far.length_squared() < 0.0001:
		return 1.0
	var angle := absf(to_near.angle_to(to_far))
	return clampf(angle / 0.87, 0.02, 1.0)

static func keeper_save_reach(keeper_position: Vector2, shooter_position: Vector2, shot_target: Vector2, keeper: Dictionary) -> float:
	## Reach reflects the keeper's actual proximity to the shot trajectory and goal line.
	var segment := shot_target - shooter_position
	var length_sq := segment.length_squared()
	var closest_point := shot_target
	if length_sq > 0.0001:
		var t := clampf((keeper_position - shooter_position).dot(segment) / length_sq, 0.0, 1.0)
		closest_point = shooter_position + segment * t
	var distance_to_line := keeper_position.distance_to(closest_point)
	var distance_to_target := keeper_position.distance_to(shot_target)
	var positioning := clampf(Endurance.effective_rating(keeper, "positioning") / 100.0, 0.1, 0.99)
	var effective_distance := minf(distance_to_line, distance_to_target)
	var spatial_reach := clampf(1.0 - maxf(0.0, effective_distance - 0.8) / 7.5, 0.15, 1.0)
	return clampf(spatial_reach * (0.85 + positioning * 0.15), 0.15, 1.0)

static func on_target_goal_chance(shooter: Dictionary, keeper: Dictionary, angle_quality: float, distance_quality: float, keeper_reach: float) -> float:
	## Conditional probability of beating the goalkeeper given an unblocked,
	## on-target shot. Avoids re-applying off-target or block penalties that
	## are already resolved upstream.
	var composure_factor := clampf(0.85 + Endurance.effective_rating(shooter, "composure") * 0.003, 0.85, 1.15)
	var shot_quality := clampf(Endurance.effective_rating(shooter, "shooting") / 100.0 * (0.45 + 0.55 * angle_quality) * (0.40 + 0.60 * distance_quality) * composure_factor, 0.08, 0.95)
	var keeper_quality := clampf(Endurance.effective_rating(keeper, "keeping") / 100.0, 0.10, 0.95)
	var save_resistance := clampf(keeper_quality * (0.35 + 0.65 * keeper_reach), 0.05, 0.88)
	return clampf(shot_quality * (1.0 - save_resistance), 0.02, 0.72)

static func advance(players: Array, ball: Dictionary, team: int, shirt: int, elapsed: float, rng: RandomNumberGenerator) -> Dictionary:
	var b: Dictionary = ball.duplicate(true)
	var event := ""
	var goals := {0: 0, 1: 0}
	var next_team := team
	var next_shirt := shirt
	var next_elapsed := elapsed
	if team < 0 or team * 11 + shirt < 0 or team * 11 + shirt >= players.size():
		return _result(b, next_team, next_shirt, next_elapsed, goals, event)
	var carrier: Dictionary = players[team * 11 + shirt]
	# Goalkeepers should distribute through the possession model, not shoot or
	# enter outfield tackle contests as if they were attacking players.
	if bool(carrier.get("is_goalkeeper", false)):
		return _result(b, next_team, next_shirt, next_elapsed, goals, event)
	var p: Vector2 = carrier.get("position", Vector2(52.5, 34.0))
	var direction := 1.0 if team == 0 else -1.0
	var goal_x := FIELD.x if team == 0 else 0.0
	var goal_center := Vector2(goal_x, GOAL_Y)
	var distance := p.distance_to(goal_center)
	var angle_quality := shot_angle_quality(p, goal_x)
	var pressure_distance := _nearest_opponent_distance(players, team, p)
	var support_options := _nearby_support_count(players, team, team * 11 + shirt, p, 14.0)
	var shot_chance := Calibration.shot_decision_chance(carrier, distance, angle_quality, pressure_distance, support_options)
	if bool(b.get("in_play", true)) and distance <= MAX_SHOT_DISTANCE and elapsed >= 1.0 and not b.has("pass") and rng.randf() < shot_chance:
		var keeper: Dictionary = players[11 if team == 0 else 0]
		var kp: Vector2 = keeper.get("position", Vector2(goal_x - direction * 3.0, GOAL_Y))
		var distance_quality := clampf(1.0 - distance / 38.0, 0.15, 0.95)
		var composure := clampf(Endurance.effective_rating(carrier, "composure") / 100.0, 0.1, 0.99)
		var shooting := clampf(Endurance.effective_rating(carrier, "shooting") / 100.0, 0.1, 0.99)
		var pressure_spread := (1.0 - clampf(pressure_distance / 5.0, 0.0, 1.0)) * 0.9
		var aim_spread := clampf((1.0 - (shooting * 0.6 + composure * 0.4)) * 2.2 + pressure_spread, 0.2, 2.8)
		var target_y := clampf(GOAL_Y + rng.randf_range(-GOAL_HALF_WIDTH * 0.85, GOAL_HALF_WIDTH * 0.85) + rng.randf_range(-aim_spread, aim_spread), 2.0, 66.0)
		var shot_target := Vector2(goal_x, target_y)
		var shot_dir := (shot_target - p).normalized()
		if shot_dir.length_squared() < 0.0001:
			shot_dir = Vector2(direction, 0.0)
		var keeper_reach := keeper_save_reach(kp, p, shot_target, keeper)
		var keeper_quality := clampf(Endurance.effective_rating(keeper, "keeping") / 100.0, 0.1, 0.95)
		var goal_chance := on_target_goal_chance(carrier, keeper, angle_quality, distance_quality, keeper_reach)
		var shot_diagnostics := {
			"shot_distance": distance,
			"shot_x": p.x,
			"shot_y": p.y,
			"shot_target_y": target_y,
			"shot_angle_quality": angle_quality,
			"shot_distance_quality": distance_quality,
			"shot_keeper_reach": keeper_reach,
			"shot_goal_chance": 0.0,
			"shot_keeper_quality": keeper_quality
		}
		b.erase("pass")
		# Check for an outfield defender blocking the shooting lane before the ball
		# reaches the goalkeeper.
		var blocker_index := _find_shot_blocker(players, team, p, shot_target)
		if blocker_index >= 0:
			var blocker_pos: Vector2 = players[blocker_index].get("position", p)
			var deflect_side := -1.0 if (blocker_pos.y - p.y) >= 0.0 else 1.0
			var deflect_dir := Vector2(-direction * rng.randf_range(0.35, 0.75), deflect_side * rng.randf_range(0.65, 0.95)).normalized()
			b["position"] = blocker_pos.clamp(Vector2(1.0, 1.5), Vector2(104.0, 66.5))
			b["velocity"] = deflect_dir * rng.randf_range(4.0, 8.0)
			b["last_touch_team"] = 1 - team
			b["in_play"] = true
			event = "miss"
			shot_diagnostics["shot_outcome"] = "blocked"
			shot_diagnostics["blocked"] = true
			shot_diagnostics["blocker_index"] = blocker_index
			return _result(b, -1, -1, 0.0, goals, event, shot_diagnostics)
		var on_target := absf(target_y - GOAL_Y) <= GOAL_HALF_WIDTH
		shot_diagnostics["on_target"] = on_target
		if on_target:
			shot_diagnostics["shot_goal_chance"] = goal_chance
			if rng.randf() < goal_chance:
				goals[team] = 1
				b = {"position": shot_target, "velocity": Vector2.ZERO, "height": 0.0, "in_play": false}
				event = "goal"
				shot_diagnostics["shot_outcome"] = "goal"
				next_team = -1
				next_shirt = -1
				next_elapsed = 0.0
			else:
				# On-target non-goal outcomes must always resolve as a goalkeeper
				# intervention (catch, parry wide, or rebound), never an off-target miss.
				var keeper_composure := clampf(Endurance.effective_rating(keeper, "composure") / 100.0, 0.1, 0.99)
				var keeper_touch := clampf(Endurance.effective_rating(keeper, "first_touch") / 100.0, 0.1, 0.99)
				var proximity_difficulty := clampf((14.0 - distance) / 14.0, 0.0, 1.0) * 0.35
				var catch_chance := clampf(0.42 + (keeper_quality * 0.25 + keeper_composure * 0.15 + keeper_touch * 0.10) - proximity_difficulty, 0.20, 0.85)
				var caught := rng.randf() < catch_chance
				var parried_wide := (not caught) and rng.randf() < 0.38
				var parry_side := -1.0 if target_y < GOAL_Y else 1.0
				if caught:
					# Clean catch: goalkeeper takes secure possession and clears any stale last-touch tag.
					b["position"] = kp
					b["velocity"] = Vector2.ZERO
					b.erase("last_touch_team")
					b["in_play"] = true
					next_team = 1 - team
					next_shirt = 0
					next_elapsed = 0.0
					shot_diagnostics["shot_outcome"] = "save_caught"
					shot_diagnostics["save_outcome"] = "caught"
				elif parried_wide:
					# Parry past the byline for a corner.
					var corner_y := clampf(GOAL_Y + parry_side * rng.randf_range(4.5, 9.0), 2.0, 66.0)
					b["position"] = Vector2(goal_x + direction * 0.5, corner_y)
					b["velocity"] = Vector2(direction * 4.5, parry_side * 3.5)
					b["last_touch_team"] = 1 - team
					b["in_play"] = true
					next_team = -1
					next_shirt = -1
					next_elapsed = 0.0
					shot_diagnostics["shot_outcome"] = "save_parried_wide"
					shot_diagnostics["save_outcome"] = "parried_wide"
				else:
					# Controlled rebound pushed away from the goal mouth into play.
					var rebound_dir := Vector2(-direction * rng.randf_range(0.60, 0.90), parry_side * rng.randf_range(0.55, 0.85)).normalized()
					b["position"] = (kp + rebound_dir * rng.randf_range(2.5, 5.5)).clamp(Vector2(1.0, 2.0), Vector2(104.0, 66.0))
					b["velocity"] = rebound_dir * rng.randf_range(3.5, 6.5)
					b["last_touch_team"] = 1 - team
					b["in_play"] = true
					next_team = -1
					next_shirt = -1
					next_elapsed = 0.0
					shot_diagnostics["shot_outcome"] = "save_rebound"
					shot_diagnostics["save_outcome"] = "rebound"
				event = "save"
		else:
			# Only genuinely off-target shots exit past the goal line off the attacking team for a goal kick.
			b["position"] = Vector2(goal_x + direction * 0.5, target_y)
			b["velocity"] = shot_dir * rng.randf_range(6.0, 10.0)
			b["last_touch_team"] = team
			b["in_play"] = true
			event = "miss"
			next_team = -1
			next_shirt = -1
			next_elapsed = 0.0
			shot_diagnostics["shot_outcome"] = "miss"
		return _result(b, next_team, next_shirt, next_elapsed, goals, event, shot_diagnostics)
	var tackle_data: Dictionary = {}
	var tackler_index := _nearest_opponent(players, team, p)
	if tackler_index >= 0:
		var tackler: Dictionary = players[tackler_index]
		var tackle_distance := Vector2(tackler.position).distance_to(p)
		if tackle_distance <= 2.2 and rng.randf() < Calibration.tackle_chance(tackler):
			# A challenge is not automatically a clean change of possession.
			# Winning the contact and controlling the ball are separate outcomes.
			var defending := Calibration.effective_attribute(tackler, "defending")
			var dribbling := Calibration.effective_attribute(carrier, "dribbling")
			var balance := Calibration.effective_attribute(carrier, "balance")
			var challenge_edge := (defending - (dribbling * 0.65 + balance * 0.35)) / 100.0
			var win_chance := clampf(0.34 + challenge_edge * 0.42, 0.16, 0.54)
			var wins_ball := rng.randf() < win_chance
			var outcome := "missed"
			if wins_ball:
				b["last_touch_team"] = int(tackler.get("team", 1 - team))
				var control_chance := clampf(0.58 + (Calibration.effective_attribute(tackler, "first_touch") - 65.0) * 0.004, 0.35, 0.78)
				if rng.randf() < control_chance:
					outcome = "clean_recovery"
					next_team = int(tackler.get("team", 1 - team))
					next_shirt = int(tackler.get("shirt", 1)) - 1
					next_elapsed = 0.0
					b.erase("pass")
					b["position"] = Vector2(tackler.position)
					b["velocity"] = Vector2.ZERO
				else:
					outcome = "loose_ball"
					next_team = -1
					next_shirt = -1
					next_elapsed = 0.0
					b.erase("pass")
					b["position"] = p.lerp(Vector2(tackler.position), 0.5)
					b["velocity"] = (Vector2(tackler.position) - p).normalized() * 2.2
			else:
				var deflection_chance := clampf(0.30 + challenge_edge * 0.10, 0.22, 0.38)
				if rng.randf() < deflection_chance:
					outcome = "loose_ball"
					b["last_touch_team"] = int(tackler.get("team", 1 - team))
					next_team = -1
					next_shirt = -1
					next_elapsed = 0.0
					b.erase("pass")
					var deflection := (p - Vector2(tackler.position)).normalized()
					if deflection.length_squared() < 0.01:
						deflection = Vector2(0.0, 1.0)
					b["position"] = p
					b["velocity"] = deflection * rng.randf_range(1.5, 3.5)
				else:
					outcome = "attacker_retains"
			event = "tackle"
			tackle_data = {
				"challenge_occurred": true,
				"tackle_outcome": outcome,
				"tackle_distance": tackle_distance,
				"defender_rating": defending,
				"carrier_dribbling": dribbling
			}
	return _result(b, next_team, next_shirt, next_elapsed, goals, event, tackle_data)


static func _find_shot_blocker(players: Array, team: int, shooter_position: Vector2, shot_target: Vector2) -> int:
	var segment := shot_target - shooter_position
	var length_sq := segment.length_squared()
	if length_sq <= 0.0001:
		return -1
	var best_index := -1
	var best_t := INF
	for i in players.size():
		var candidate: Dictionary = players[i]
		if int(candidate.get("team", -1)) == team or bool(candidate.get("is_goalkeeper", false)):
			continue
		var candidate_pos: Vector2 = candidate.get("position", shooter_position)
		var t := (candidate_pos - shooter_position).dot(segment) / length_sq
		# Ignore defenders standing behind the shooter or past the goal line.
		if t < 0.05 or t > 0.92:
			continue
		var projection := shooter_position + segment * t
		if candidate_pos.distance_to(projection) <= SHOT_BLOCK_RADIUS and t < best_t:
			best_t = t
			best_index = i
	return best_index

static func _nearest_opponent_distance(players: Array, team: int, position: Vector2) -> float:
	var nearest := INF
	for player in players:
		if int(player.get("team", -1)) == team or bool(player.get("is_goalkeeper", false)):
			continue
		nearest = minf(nearest, Vector2(player.get("position", position)).distance_to(position))
	return nearest if is_finite(nearest) else 99.0

static func _nearby_support_count(players: Array, team: int, carrier_index: int, position: Vector2, radius: float) -> int:
	var count := 0
	for i in players.size():
		if i == carrier_index or int(players[i].get("team", -1)) != team or bool(players[i].get("is_goalkeeper", false)):
			continue
		if Vector2(players[i].get("position", position)).distance_to(position) <= radius:
			count += 1
	return count

static func _nearest_opponent(players: Array, team: int, position: Vector2) -> int:
	var best := INF
	var index := -1
	for i in players.size():
		if int(players[i].get("team", -1)) == team or bool(players[i].get("is_goalkeeper", false)):
			continue
		var d := Vector2(players[i].get("position", Vector2.ZERO)).distance_to(position)
		if d < best:
			best = d
			index = i
	return index

static func _result(ball: Dictionary, team: int, shirt: int, elapsed: float, goals: Dictionary, event: String, event_data: Dictionary = {}) -> Dictionary:
	return {"ball": ball, "possession_team": team, "possession_player": shirt, "possession_elapsed": elapsed, "goals": goals, "event": event, "event_data": event_data.duplicate(true)}
