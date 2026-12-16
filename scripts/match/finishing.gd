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
	var tackle_cooldown := maxf(0.0, float(b.get("tackle_cooldown", 0.0)) - 0.1)
	if tackle_cooldown > 0.0:
		b["tackle_cooldown"] = tackle_cooldown
	else:
		b.erase("tackle_cooldown")
	var shot_cooldown := maxf(0.0, float(b.get("shot_cooldown", 0.0)) - 0.1)
	if shot_cooldown > 0.0:
		b["shot_cooldown"] = shot_cooldown
	else:
		b.erase("shot_cooldown")
	var shot_decision_cooldown := maxf(0.0, float(b.get("shot_decision_cooldown", 0.0)) - 0.1)
	if shot_decision_cooldown > 0.0:
		b["shot_decision_cooldown"] = shot_decision_cooldown
	else:
		b.erase("shot_decision_cooldown")
	var p: Vector2 = carrier.get("position", Vector2(52.5, 34.0))
	var direction := 1.0 if team == 0 else -1.0
	var goal_x := FIELD.x if team == 0 else 0.0
	var distance := absf(goal_x - p.x)
	if distance <= 25.0 and elapsed >= 1.0 and shot_cooldown <= 0.0 and shot_decision_cooldown <= 0.0 and not b.has("pass"):
		# Shot decisions are spaced out in simulated time rather than rolled ten
		# times per second while a player remains in range.
		b["shot_decision_cooldown"] = 2.0
		if rng.randf() < Calibration.shot_decision_chance(carrier):
			var keeper: Dictionary = players[11 if team == 0 else 0]
			var kp: Vector2 = keeper.get("position", Vector2(goal_x - direction * 3.0, GOAL_Y))
			var angle_quality := clampf(1.0 - absf(p.y - GOAL_Y) / 42.0, 0.35, 1.0)
			var distance_quality := clampf(1.0 - distance / 38.0, 0.2, 0.95)
			var composure_factor := clampf(0.85 + Endurance.effective_rating(carrier, "composure") * 0.003, 0.85, 1.15)
			var shot_quality := clampf(Endurance.effective_rating(carrier, "shooting") / 100.0 * angle_quality * distance_quality * composure_factor, 0.05, 0.88)
			var keeper_quality := clampf(Endurance.effective_rating(keeper, "keeping") / 100.0, 0.1, 0.95)
			var keeper_reach := clampf(1.0 - absf(kp.y - GOAL_Y) / 30.0, 0.45, 1.0)
			var goal_chance := clampf(shot_quality * 0.78 * (1.0 - keeper_quality * 0.72 * keeper_reach), 0.01, 0.35)
			b.erase("pass")
			if rng.randf() < goal_chance:
				goals[team] = 1
				b = {"position": Vector2(goal_x, GOAL_Y), "velocity": Vector2.ZERO, "height": 0.0, "in_play": false}
				event = "goal"
			else:
				b["position"] = Vector2(clampf(goal_x - direction * rng.randf_range(2.0, 9.0), 1.0, 104.0), clampf(p.y + rng.randf_range(-8.0, 8.0), 2.0, 66.0))
				b["velocity"] = Vector2(-direction * rng.randf_range(2.0, 5.0), rng.randf_range(-2.0, 2.0))
				b["in_play"] = true
				event = "save" if rng.randf() < keeper_quality else "miss"
			if event != "goal":
				b["shot_cooldown"] = 4.0
			next_team = -1
			next_shirt = -1
			next_elapsed = 0.0
			return _result(b, next_team, next_shirt, next_elapsed, goals, event)
	var tackler_index := _nearest_opponent(players, team, p)
	var challenge_occurred := false
	if tackler_index >= 0 and tackle_cooldown <= 0.0:
		var tackler: Dictionary = players[tackler_index]
		var tackle_distance := Vector2(tackler.position).distance_to(p)
		if tackle_distance <= 1.35:
			# Failed challenges consume the same action window as successful ones.
			challenge_occurred = true
			b["tackle_cooldown"] = 2.0
			if rng.randf() < Calibration.tackle_chance(tackler):
				b.erase("pass")
				b["position"] = Vector2(tackler.position)
				b["velocity"] = Vector2.ZERO
				b["in_play"] = true
				b["tackle_cooldown"] = 1.5
				next_team = int(tackler.get("team", 1 - team))
				next_shirt = int(tackler.get("shirt", 1)) - 1
				next_elapsed = 0.0
				event = "tackle"
	var outcome := _result(b, next_team, next_shirt, next_elapsed, goals, event)
	outcome["challenge_occurred"] = challenge_occurred
	return outcome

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

static func _result(ball: Dictionary, team: int, shirt: int, elapsed: float, goals: Dictionary, event: String) -> Dictionary:
	return {"ball": ball, "possession_team": team, "possession_player": shirt, "possession_elapsed": elapsed, "goals": goals, "event": event}
