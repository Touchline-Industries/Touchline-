extends RefCounted
## Deterministic player locomotion, tactical target following and close ball control.
const FIELD := Vector2(105.0, 68.0)
const CENTER := Vector2(52.5, 34.0)

static func advance(players: Array, ball: Dictionary, possession_team: int, possession_player: int, delta: float, tactical_targets: Array = []) -> Dictionary:
	var next_players: Array = players.duplicate(true)
	var ball_state: Dictionary = ball.duplicate(true)
	var carrier_index := possession_team * 11 + possession_player
	if carrier_index < 0 or carrier_index >= next_players.size():
		carrier_index = -1
	var ball_position: Vector2 = ball_state.get("position", CENTER)
	for i in next_players.size():
		var player: Dictionary = next_players[i]
		var current: Vector2 = player.get("position", CENTER)
		var velocity: Vector2 = player.get("velocity", Vector2.ZERO)
		var team := int(player.get("team", 0))
		var direction := 1.0 if team == 0 else -1.0
		var target: Vector2 = tactical_targets[i] if i < tactical_targets.size() and tactical_targets[i] is Vector2 else _support_target(player, ball_position, direction, i == carrier_index)
		var pace := float(player.get("pace", 50))
		var stamina := clampf(float(player.get("stamina_current", player.get("stamina", 65))), 0.0, 100.0)
		var fatigue_factor := 0.65 + stamina * 0.0035
		var max_speed := lerpf(3.2, 7.0, pace / 99.0) * fatigue_factor
		if i == carrier_index:
			max_speed = lerpf(2.4, 5.0, pace / 99.0) * fatigue_factor
		var desired_direction := (target - current).normalized()
		# Prevent same-team players from stacking on one coordinate while
		# preserving natural opponent contact around the ball.
		var separation := Vector2.ZERO
		if i != carrier_index:
			for other_index in next_players.size():
				if other_index == i or int(next_players[other_index].get("team", -1)) != team:
					continue
				var other_position: Vector2 = next_players[other_index].get("position", CENTER)
				var offset := current - other_position
				var separation_distance := offset.length()
				if separation_distance <= 0.01:
					separation += Vector2(-1.0, 0.0) if i < other_index else Vector2(1.0, 0.0)
				elif separation_distance < 2.4:
					separation += offset.normalized() * ((2.4 - separation_distance) / 2.4)
		if separation.length_squared() > 0.001:
			desired_direction = (desired_direction + separation * 0.85).normalized()
		var desired_velocity := desired_direction * max_speed
		var acceleration := 12.0 if i == carrier_index else 16.0
		velocity = velocity.move_toward(desired_velocity, acceleration * delta)
		var updated_position := current + velocity * delta
		updated_position.x = clampf(updated_position.x, 0.5, FIELD.x - 0.5)
		updated_position.y = clampf(updated_position.y, 0.5, FIELD.y - 0.5)
		player["position"] = updated_position
		player["velocity"] = velocity
		next_players[i] = player
	if carrier_index >= 0:
		var carrier: Dictionary = next_players[carrier_index]
		var carrier_position: Vector2 = carrier.position
		var direction := 1.0 if possession_team == 0 else -1.0
		ball_state["position"] = carrier_position + Vector2(direction * 0.75, 0.0)
		ball_state["velocity"] = Vector2(carrier.velocity) * 0.85
		ball_state["in_play"] = true
	else:
		ball_state = _advance_free_ball(ball_state, delta)
	return {"players": next_players, "ball": ball_state}

static func _support_target(player: Dictionary, ball_position: Vector2, direction: float, is_carrier: bool) -> Vector2:
	var home: Vector2 = player.get("home_position", player.get("position", CENTER))
	if is_carrier:
		return (Vector2(player.get("position", CENTER)) + Vector2(direction * 12.0, 0.0)).clamp(Vector2.ONE, FIELD - Vector2.ONE)
	var team := int(player.get("team", 0))
	var shift := (ball_position.x - CENTER.x) * 0.22 * direction
	var ball_side := (ball_position.y - CENTER.y) * 0.12
	var target := home + Vector2(shift, ball_side)
	if bool(player.get("is_goalkeeper", false)):
		target.x = 4.0 if team == 0 else FIELD.x - 4.0
		target.y = lerpf(CENTER.y, ball_position.y, 0.12)
	return target.clamp(Vector2.ONE, FIELD - Vector2.ONE)

static func _advance_free_ball(ball: Dictionary, delta: float) -> Dictionary:
	var updated := ball.duplicate(true)
	var position: Vector2 = updated.get("position", CENTER)
	var velocity: Vector2 = updated.get("velocity", Vector2.ZERO)
	position += velocity * delta
	velocity = velocity.move_toward(Vector2.ZERO, 1.8 * delta)
	updated["position"] = position
	updated["velocity"] = velocity
	if position.x < 0.0 or position.x > FIELD.x or position.y < 0.0 or position.y > FIELD.y:
		updated["in_play"] = false
	return updated
