extends RefCounted
## Shot decisions, keeper outcomes, rebounds and tackles.
const FIELD := Vector2(105.0, 68.0)
const Endurance := preload("res://scripts/match/endurance.gd")
const Calibration := preload("res://scripts/match/calibration.gd")
const GOAL_Y := 34.0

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
	var p: Vector2 = carrier.get("position", Vector2(52.5, 34.0))
	var direction := 1.0 if team == 0 else -1.0
	var goal_x := FIELD.x if team == 0 else 0.0
	var distance := absf(goal_x - p.x)
	var angle_quality := clampf(1.0 - absf(p.y - GOAL_Y) / 42.0, 0.35, 1.0)
	var pressure_distance := _nearest_opponent_distance(players, team, p)
	var support_options := _nearby_support_count(players, team, team * 11 + shirt, p, 14.0)
	var shot_chance := Calibration.shot_decision_chance(carrier, distance, angle_quality, pressure_distance, support_options)
	if distance <= 25.0 and elapsed >= 1.0 and not b.has("pass") and rng.randf() < shot_chance:
		var keeper: Dictionary = players[11 if team == 0 else 0]
		var kp: Vector2 = keeper.get("position", Vector2(goal_x - direction * 3.0, GOAL_Y))
		var distance_quality := clampf(1.0 - distance / 38.0, 0.2, 0.95)
		var keeper_reach := clampf(1.0 - absf(kp.y - GOAL_Y) / 30.0, 0.45, 1.0)
		var keeper_quality := clampf(Endurance.effective_rating(keeper, "keeping") / 100.0, 0.1, 0.95)
		var goal_chance := Calibration.shot_goal_chance(carrier, keeper, angle_quality, distance_quality, keeper_reach)
		b.erase("pass")
		if rng.randf() < goal_chance:
			goals[team] = 1
			b = {"position": Vector2(goal_x, GOAL_Y), "velocity": Vector2.ZERO, "height": 0.0, "in_play": false}
			event = "goal"
		else:
			var saved := rng.randf() < keeper_quality
			var parried_wide := saved and rng.randf() < 0.2571
			var shot_y := clampf(p.y + rng.randf_range(-8.0, 8.0), 2.0, 66.0)
			if saved and not parried_wide:
				b["position"] = Vector2(clampf(goal_x - direction * rng.randf_range(1.0, 4.0), 1.0, 104.0), shot_y)
				b["last_touch_team"] = 1 - team
			else:
				# A missed shot or a keeper parry crosses the end line. The
				# restart resolver uses last_touch_team to distinguish a goal
				# kick from a corner.
				b["position"] = Vector2(goal_x + direction * 0.5, shot_y)
				b["last_touch_team"] = team if not saved else 1 - team
			b["velocity"] = Vector2.ZERO
			b["in_play"] = true
			event = "save" if saved else "miss"
		next_team = -1
		next_shirt = -1
		next_elapsed = 0.0
		var shot_diagnostics := {"shot_distance": distance, "shot_x": p.x, "shot_y": p.y, "shot_angle_quality": angle_quality, "shot_distance_quality": distance_quality, "shot_goal_chance": goal_chance, "shot_keeper_quality": keeper_quality}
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
