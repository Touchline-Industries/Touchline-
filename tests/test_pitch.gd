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
