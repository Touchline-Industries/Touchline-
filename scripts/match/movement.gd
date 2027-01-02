extends RefCounted
## Deterministic player locomotion, tactical target following and close ball control.
const FIELD := Vector2(105.0, 68.0)
const CENTER := Vector2(52.5, 34.0)
const Calibration := preload("res://scripts/match/calibration.gd")
const TARGET_NOISE_DEADBAND := 0.35
const MAX_TARGET_STEP := 0.65
const MAX_LARGE_TARGET_STEP := 1.10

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
		player["previous_position"] = current
		var velocity: Vector2 = player.get("velocity", Vector2.ZERO)
		var team := int(player.get("team", 0))
		var direction := 1.0 if team == 0 else -1.0
		var target: Vector2 = tactical_targets[i] if i < tactical_targets.size() and tactical_targets[i] is Vector2 else _support_target(player, ball_position, direction, i == carrier_index)
		# Tactical assignments are recalculated every simulation tick. Bound
		# their movement so a changing press/mark/support decision cannot
		# teleport a player's desired destination from one side to another.
		if player.has("movement_target") and player["movement_target"] is Vector2:
			var previous_target: Vector2 = player["movement_target"]
			var target_change := previous_target.distance_to(target)
			if target_change < TARGET_NOISE_DEADBAND:
				target = previous_target
			else:
				var max_step := MAX_LARGE_TARGET_STEP if target_change > 7.0 else MAX_TARGET_STEP
				target = previous_target.move_toward(target, max_step)
		player["movement_target"] = target
		# During a pass flight, the intended receiver must attack the predicted
		# arrival point. This explicit ball-flight instruction overrides formation
		# smoothing for the intended receiver only.
		if ball_state.has("pass"):
			var pass_state: Dictionary = ball_state["pass"]
			if i == int(pass_state.get("receiver_index", -1)):
				target = Vector2(pass_state.get("target", ball_position))
				# Persist the pass-run destination too, so the next tick does not
				# restart from a stale formation target when the pass is still live.
				player["movement_target"] = target
		var max_speed := Calibration.player_speed(player, i == carrier_index)
		var acceleration := 12.0 if i == carrier_index else 16.0
		if ball_state.has("pass") and i == int(ball_state["pass"].get("receiver_index", -1)):
			acceleration = 24.0
		var to_target := target - current
		var distance_to_target := to_target.length()
		var braking_acceleration := acceleration * 1.35
		var stopping_speed := sqrt(2.0 * braking_acceleration * maxf(0.0, distance_to_target - 0.10))
		var desired_speed := minf(max_speed, stopping_speed)
		var desired_velocity := to_target.normalized() * desired_speed if distance_to_target > 0.10 else Vector2.ZERO
		# Separation reads only tick-start positions, so results do not depend
		# on which teammate happened to be processed first.
		var separation := Vector2.ZERO
		for other_index in players.size():
			if other_index == i:
				continue
			var other: Dictionary = players[other_index]
			if int(other.get("team", -1)) != team:
				continue
			var offset: Vector2 = current - Vector2(other.get("position", current))
			var separation_distance := offset.length()
			if separation_distance <= 0.001:
				offset = Vector2.UP if i < other_index else Vector2.DOWN
				separation_distance = 0.001
			if separation_distance < 0.75:
				separation += offset.normalized() * ((0.75 - separation_distance) / 0.75)
		if separation.length_squared() > 0.0001:
			desired_velocity = (desired_velocity + separation.normalized() * minf(0.45, separation.length() * 0.45)).limit_length(max_speed)
		var braking := desired_velocity.length() < velocity.length() or velocity.dot(desired_velocity) < 0.0
		velocity = velocity.move_toward(desired_velocity, (braking_acceleration if braking else acceleration) * delta)
		# Treat the final approach as an arrival zone. Without this, a player
		# can cross a tiny target-noise boundary at low speed and alternate
		# between braking toward two nearly identical destinations.
		var arrived := distance_to_target <= 0.25 and separation.length_squared() <= 0.0001 and velocity.length() <= braking_acceleration * delta * 1.5
		if arrived:
			velocity = Vector2.ZERO
		var updated_position := target if arrived else current + velocity * delta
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
		ball_state["last_touch_team"] = possession_team
		ball_state["in_play"] = true
	elif not ball_state.has("pass"):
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
