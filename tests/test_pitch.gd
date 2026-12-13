extends RefCounted
## Match pitch ball-control regression tests.
const Pitch := preload("res://scripts/pitch.gd")
var runner

func test_arriving_at_predicted_pass_point_does_not_give_distant_receiver_possession() -> void:
	var pitch := Pitch.new()
	pitch.ball = Vector2(50, 34)
	runner.check(not pitch._receiver_has_control(Vector2(60, 34)), "distant receiver incorrectly controls the ball at the pass endpoint")

func test_receiver_controls_ball_only_inside_control_radius() -> void:
	var pitch := Pitch.new()
	pitch.ball = Vector2(50, 34)
	runner.check(pitch._receiver_has_control(Vector2(51.5, 34)), "nearby receiver should control the ball")
	runner.check(not pitch._receiver_has_control(Vector2(52, 34)), "receiver outside the 1.8m control radius should not control the ball")

func test_corner_restart_awards_attacking_team_and_moves_ball_to_corner() -> void:
	var pitch := Pitch.new()
	for i in 22:
		pitch.men.append({"t": i / 11, "pos": Vector2(float(i % 11) * 4.0, 34.0)})
	pitch._begin_restart("CORNER", 0, Vector2(105, 0))
	runner.check(pitch.restart_kind == "CORNER", "corner restart kind should be retained")
	runner.check(pitch.restart_team == 0, "attacking team should take the corner")
	runner.check(pitch.restart_spot == Vector2(105, 0), "corner should be placed at the correct flag")
	runner.check(pitch.owner_id == -1, "restart should not instantly grant possession")

func test_goal_kick_restart_uses_defending_goalkeeper() -> void:
	var pitch := Pitch.new()
	for i in 22:
		pitch.men.append({"t": i / 11, "pos": Vector2.ZERO})
	pitch._begin_restart("GOAL KICK", 1, Vector2(100, 34))
	runner.check(pitch.restart_team == 1, "defending team should take the goal kick")
	runner.check(pitch.restart_taker == 11, "goal kick should be assigned to the defending goalkeeper")
	runner.check(pitch.restart_spot == Vector2(100, 34), "goal kick should use the selected goal-area spot")

func test_goal_kick_opponents_are_kept_out_of_penalty_area() -> void:
	var pitch := Pitch.new()
	for i in 22:
		pitch.men.append({"t": i / 11, "pos": Vector2(0, 34), "vel": Vector2.ZERO})
	pitch._begin_restart("GOAL KICK", 0, Vector2(5, 34))
	var safe := pitch._goal_kick_safe_position(1, Vector2(4, 34))
	runner.check(safe.x >= 17.0, "opponents must be moved outside the left penalty area")
	pitch.restart_team = 1
	safe = pitch._goal_kick_safe_position(0, Vector2(101, 34))
	runner.check(safe.x <= 88.0, "opponents must be moved outside the right penalty area")

func test_goal_kick_waits_for_legal_opponents_then_kicks_to_own_player() -> void:
	var pitch := Pitch.new()
	for i in 22:
		pitch.men.append({"t": i / 11, "pos": Vector2(2, 34), "vel": Vector2.ZERO})
	pitch._begin_restart("GOAL KICK", 0, Vector2(5, 34))
	pitch.ball = pitch.restart_spot
	pitch._move_ball(1.1, 0)
	runner.check(pitch.restart_kind == "GOAL KICK", "restart must remain protected while opponents are inside the penalty area")
	runner.check(pitch.owner_id == -1 and pitch.target_id == -1, "neither team may control a dead ball")
	for i in range(11, 22):
		pitch.men[i].pos = pitch._goal_kick_safe_position(1, pitch.men[i].pos)
	pitch._move_ball(1.1, 0)
	runner.check(pitch.restart_kind == "", "goal kick should become live once opponents are legal and the setup delay passes")
	runner.check(pitch.owner_id == -1 and pitch.target_id >= 0, "goalkeeper should kick the ball to a teammate")
	runner.check(pitch.target_id >= 0 and pitch.target_id < 11, "goal-kick receiver must belong to the restarting team")

func test_one_thousand_goal_kicks_never_give_dead_ball_to_opponents() -> void:
	for seed in 1000:
		var pitch := Pitch.new()
		var restarting_team := seed % 2
		for i in 22:
			var x := float((seed * 17 + i * 11) % 106)
			pitch.men.append({"t": i / 11, "pos": Vector2(x, float((seed + i * 7) % 68)), "vel": Vector2.ZERO})
		var spot := Vector2(5, 34) if restarting_team == 0 else Vector2(100, 34)
		pitch._begin_restart("GOAL KICK", restarting_team, spot)
		pitch.ball = spot
		# The ball remains dead and uncontested during the setup delay.
		pitch._move_ball(0.5, 0)
		runner.check(pitch.restart_kind == "GOAL KICK", "seed %d: restart must remain dead during setup" % seed)
		runner.check(pitch.owner_id == -1 and pitch.target_id == -1, "seed %d: no player may control the dead ball" % seed)
		# Once opponents are legal, the keeper can take the kick after the minimum delay.
		for i in range(22):
			if pitch.men[i].t != restarting_team:
				pitch.men[i].pos = pitch._goal_kick_safe_position(pitch.men[i].t, pitch.men[i].pos)
		pitch._move_ball(0.6, 0)
		runner.check(pitch.restart_kind == "", "seed %d: legal goal kick should leave the dead-ball state" % seed)
		runner.check(pitch.target_id >= 0 and int(pitch.men[pitch.target_id].t) == restarting_team, "seed %d: opponent must never receive the goal kick" % seed)
