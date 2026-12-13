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
