extends RefCounted
## Out-of-play decisions and legally staged restarts.
const FIELD := Vector2(105.0, 68.0)
const CENTER := Vector2(52.5, 34.0)
const EXCLUSION_RADIUS := 9.15
const Endurance := preload("res://scripts/match/endurance.gd")

static func detect_restart(ball: Dictionary, last_touch_team: int) -> Dictionary:
	var p: Vector2 = ball.get("position", CENTER)
	if p.x < 0.0 or p.x > FIELD.x:
		var defending_team := 1 - last_touch_team if last_touch_team >= 0 else 0
		if (p.x < 0.0 and last_touch_team == 0) or (p.x > FIELD.x and last_touch_team == 1):
			return {"type": "corner", "team": defending_team, "position": Vector2(0.0 if p.x < 0.0 else FIELD.x, 0.0 if p.y < CENTER.y else FIELD.y)}
		return {"type": "goal_kick", "team": defending_team, "position": Vector2(5.5 if defending_team == 0 else 99.5, CENTER.y)}
	if p.y < 0.0 or p.y > FIELD.y:
		return {"type": "throw_in", "team": 1 - last_touch_team if last_touch_team >= 0 else 0, "position": Vector2(clampf(p.x, 0.5, 104.5), 0.5 if p.y < 0.0 else 67.5)}
	return {}

static func stage_restart(players: Array, restart: Dictionary) -> Array:
	var updated: Array = players.duplicate(true)
	var team := int(restart.get("team", 0))
	var spot: Vector2 = restart.get("position", CENTER)
	var restart_type := str(restart.get("type", ""))
	var taker_index := -1
	var nearest_distance := INF
	for i in updated.size():
		var candidate: Dictionary = updated[i]
		if int(candidate.get("team", -1)) != team:
			continue
		if restart_type == "goal_kick" and bool(candidate.get("is_goalkeeper", false)):
			taker_index = i
			break
		if restart_type == "penalty" and bool(candidate.get("is_goalkeeper", false)):
			continue
		var distance := Vector2(candidate.get("position", CENTER)).distance_to(spot)
		if distance < nearest_distance:
			nearest_distance = distance
			taker_index = i
	var exclusion_distance := 2.0 if restart_type == "throw_in" else EXCLUSION_RADIUS
	for i in updated.size():
		var player: Dictionary = updated[i]
		var player_team := int(player.get("team", -1))
		if i == taker_index:
			player["position"] = spot
			player["velocity"] = Vector2.ZERO
			updated[i] = player
			continue
		var p: Vector2 = player.get("position", CENTER)
		if restart_type == "kickoff":
			# Every player other than the kicker must be in their own half.
			if player_team == 0 and p.x > CENTER.x:
				p.x = CENTER.x - 0.5
			elif player_team == 1 and p.x < CENTER.x:
				p.x = CENTER.x + 0.5
			if player_team != team and p.distance_to(spot) < EXCLUSION_RADIUS:
				var away := (p - spot).normalized()
				if away.length_squared() < 0.01:
					away = Vector2(1.0 if team == 0 else -1.0, 0.0)
				p = (spot + away * EXCLUSION_RADIUS).clamp(Vector2(0.5, 0.5), FIELD - Vector2(0.5, 0.5))
			player["position"] = p
			player["velocity"] = Vector2.ZERO
			updated[i] = player
			continue
		if restart_type == "penalty":
			if player_team != team and bool(player.get("is_goalkeeper", false)):
				player["position"] = Vector2(101.0 if team == 0 else 4.0, CENTER.y)
				player["velocity"] = Vector2.ZERO
				updated[i] = player
				continue
			if is_penalty_area(team, p) or p.distance_to(spot) < EXCLUSION_RADIUS:
				var safe_y := clampf(p.y, 3.0, 65.0)
				if absf(safe_y - CENTER.y) < 2.0:
					safe_y = 24.0 if p.y < CENTER.y else 44.0
				player["position"] = Vector2(84.0 if team == 0 else 21.0, safe_y)
				player["velocity"] = Vector2.ZERO
				updated[i] = player
			continue
		if restart_type == "goal_kick":
			# Opponents must stay outside the defending team's penalty area
			# until the goal kick is in play; there is no 9.15m circle rule.
			if player_team != team and is_penalty_area(1 - team, p):
				p.x = 18.0 if team == 0 else 87.0
				player["position"] = p
				player["velocity"] = Vector2.ZERO
				updated[i] = player
			continue
		if player_team == team:
			continue
		if p.distance_to(spot) < exclusion_distance:
			var away := (p - spot).normalized()
			if away.length_squared() < 0.01:
				away = Vector2(1.0 if team == 0 else -1.0, 0.0)
			player["position"] = (spot + away * exclusion_distance).clamp(Vector2(0.5, 0.5), FIELD - Vector2(0.5, 0.5))
			player["velocity"] = Vector2.ZERO
			updated[i] = player
	return updated

static func restart_ball(restart: Dictionary) -> Dictionary:
	return {"position": restart.get("position", CENTER), "velocity": Vector2.ZERO, "height": 0.0, "in_play": false, "restart": str(restart.get("type", "kickoff"))}

static func restart_is_legal(players: Array, restart: Dictionary) -> bool:
	var team := int(restart.get("team", 0))
	var spot: Vector2 = restart.get("position", CENTER)
	var restart_type := str(restart.get("type", ""))
	var taker_index := -1
	var nearest := INF
	if restart_type in ["penalty", "kickoff"]:
		for i in players.size():
			if int(players[i].get("team", -1)) == team and (restart_type != "penalty" or not bool(players[i].get("is_goalkeeper", false))):
				var distance := Vector2(players[i].get("position", CENTER)).distance_to(spot)
				if distance < nearest:
					nearest = distance
					taker_index = i
	for i in players.size():
		var player: Dictionary = players[i]
		var player_team := int(player.get("team", -1))
		var p: Vector2 = player.get("position", CENTER)
		if restart_type == "kickoff":
			if i != taker_index:
				if (player_team == 0 and p.x > CENTER.x + 0.01) or (player_team == 1 and p.x < CENTER.x - 0.01):
					return false
			if player_team != team and p.distance_to(spot) < EXCLUSION_RADIUS - 0.01:
				return false
		elif restart_type == "penalty":
			if i == taker_index or (player_team != team and bool(player.get("is_goalkeeper", false))):
				continue
			if is_penalty_area(team, p) or p.distance_to(spot) < EXCLUSION_RADIUS - 0.01:
				return false
		elif restart_type == "goal_kick":
			if player_team != team and is_penalty_area(1 - team, p):
				return false
		elif player_team != team:
			var required_distance := 2.0 if restart_type == "throw_in" else EXCLUSION_RADIUS
			if p.distance_to(spot) < required_distance - 0.01:
				return false
	return true

static func resolve_foul(players: Array, carrier_index: int, rng: RandomNumberGenerator, challenge_occurred: bool) -> Dictionary:
	if not challenge_occurred or carrier_index < 0 or carrier_index >= players.size():
		return {}
	var carrier: Dictionary = players[carrier_index]
	var opponent := -1
	var nearest := 1.35
	for i in players.size():
		if int(players[i].get("team", -1)) == int(carrier.get("team", -1)) or bool(players[i].get("is_goalkeeper", false)):
			continue
		var d := Vector2(players[i].get("position", CENTER)).distance_to(Vector2(carrier.get("position", CENTER)))
		if d < nearest:
			nearest = d
			opponent = i
	if opponent < 0 or rng.randf() > 0.12:
		return {}
	var offender: Dictionary = players[opponent]
	var severity := rng.randf()
	return {"type": "foul", "team": int(carrier.team), "offender_index": opponent, "card": "red" if severity < 0.015 else ("yellow" if severity < 0.24 else "none"), "position": carrier.position}

static func is_penalty_area(attacking_team: int, position: Vector2) -> bool:
	var in_y := position.y >= 13.8 and position.y <= 54.2
	if not in_y:
		return false
	return position.x >= 88.5 if attacking_team == 0 else position.x <= 16.5

static func penalty_spot(attacking_team: int) -> Vector2:
	return Vector2(94.0 if attacking_team == 0 else 11.0, CENTER.y)

static func resolve_penalty(players: Array, team: int, shooter_shirt: int, rng: RandomNumberGenerator) -> Dictionary:
	var shooter_index := team * 11 + shooter_shirt
	var keeper_index := (1 - team) * 11
	if shooter_index < 0 or shooter_index >= players.size() or keeper_index < 0 or keeper_index >= players.size():
		return {"goal": false, "event": "miss"}
	var shooter: Dictionary = players[shooter_index]
	var keeper: Dictionary = players[keeper_index]
	var shooting := Endurance.effective_rating(shooter, "shooting")
	var composure := Endurance.effective_rating(shooter, "composure")
	var keeping := Endurance.effective_rating(keeper, "keeping")
	var goal_chance := clampf(0.73 + (shooting - 70.0) * 0.002 + (composure - 70.0) * 0.003 - (keeping - 70.0) * 0.002, 0.55, 0.90)
	if rng.randf() < goal_chance:
		return {"goal": true, "event": "goal"}
	var save_chance := clampf(0.68 + (keeping - 65.0) * 0.002, 0.5, 0.85)
	return {"goal": false, "event": "save" if rng.randf() < save_chance else "miss"}
