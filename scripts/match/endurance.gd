extends RefCounted
## Deterministic stamina drain and recovery. Ratings affect movement and skill outputs.
static func advance(players: Array, delta: float, active: bool = true) -> Array:
	var updated: Array = players.duplicate(true)
	if not active:
		return updated
	for i in updated.size():
		var player: Dictionary = updated[i]
		var stamina := clampf(float(player.get("stamina_current", player.get("stamina", 65))), 0.0, 100.0)
		var exertion := 1.0
		if Vector2(player.get("velocity", Vector2.ZERO)).length() > 4.0:
			exertion = 1.8
		if bool(player.get("is_goalkeeper", false)):
			exertion *= 0.35
		stamina = maxf(0.0, stamina - delta * 0.012 * exertion)
		player["stamina_current"] = stamina
		player["fatigue"] = 1.0 - stamina / 100.0
		updated[i] = player
	return updated

static func halftime_recovery(players: Array) -> Array:
	var updated: Array = players.duplicate(true)
	for i in updated.size():
		var player: Dictionary = updated[i]
		var stamina := float(player.get("stamina_current", player.get("stamina", 65)))
		player["stamina_current"] = minf(100.0, stamina + 18.0)
		player["fatigue"] = 1.0 - float(player["stamina_current"]) / 100.0
		updated[i] = player
	return updated

static func effective_rating(player: Dictionary, attribute: String) -> float:
	var base := float(player.get(attribute, 50))
	var stamina := clampf(float(player.get("stamina_current", player.get("stamina", 65))), 0.0, 100.0)
	return base * (0.65 + stamina * 0.0035)
