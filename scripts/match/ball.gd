extends RefCounted
## Small deterministic ball model. No scene nodes or rendering dependencies.
static func create(position: Vector2 = Vector2(52.5, 34.0)) -> Dictionary:
	return {"position": position, "velocity": Vector2.ZERO, "height": 0.0, "in_play": true}

static func advance(ball: Dictionary, delta: float) -> Dictionary:
	var updated := ball.duplicate(true)
	var position: Vector2 = updated.get("position", Vector2.ZERO)
	var velocity: Vector2 = updated.get("velocity", Vector2.ZERO)
	updated["position"] = position + velocity * delta
	return updated
