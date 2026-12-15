extends RefCounted
## Out-of-play decisions and legally staged restarts.
const FIELD := Vector2(105.0, 68.0)
const CENTER := Vector2(52.5, 34.0)
const EXCLUSION_RADIUS := 9.15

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
		var distance := Vector2(candidate.get("position", CENTER)).distance_to(spot)
		if distance < nearest_distance:
			nearest_distance = distance
			taker_index = i
	for i in updated.size():
		var player: Dictionary = updated[i]
		if i == taker_index:
			player["position"] = spot
			player["velocity"] = Vector2.ZERO
			updated[i] = player
			continue
		if int(player.get("team", -1)) == team:
			continue
		var p: Vector2 = player.get("position", CENTER)
		if p.distance_to(spot) < EXCLUSION_RADIUS:
			var away := (p - spot).normalized()
			if away.length_squared() < 0.01:
				away = Vector2(1.0 if team == 0 else -1.0, 0.0)
			player["position"] = (spot + away * EXCLUSION_RADIUS).clamp(Vector2(0.5, 0.5), FIELD - Vector2(0.5, 0.5))
			player["velocity"] = Vector2.ZERO
			updated[i] = player
	return updated

static func restart_ball(restart: Dictionary) -> Dictionary:
	return {"position": restart.get("position", CENTER), "velocity": Vector2.ZERO, "height": 0.0, "in_play": false, "restart": str(restart.get("type", "kickoff"))}

static func restart_is_legal(players: Array, restart: Dictionary) -> bool:
	var team := int(restart.get("team", 0))
	var spot: Vector2 = restart.get("position", CENTER)
	for player in players:
		if int(player.get("team", -1)) != team and Vector2(player.get("position", CENTER)).distance_to(spot) < EXCLUSION_RADIUS - 0.01:
			return false
	return true

static func resolve_foul(players: Array, carrier_index: int, rng: RandomNumberGenerator) -> Dictionary:
	if carrier_index < 0 or carrier_index >= players.size():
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
