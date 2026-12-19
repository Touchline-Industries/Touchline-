extends RefCounted
const Movement := preload("res://scripts/match/movement.gd")
var runner

func test_intended_pass_receiver_moves_toward_arrival_point() -> void:
	var players: Array = [
		{"team": 0, "shirt": 1, "position": Vector2(8.0, 10.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100},
		{"team": 0, "shirt": 2, "position": Vector2(20.0, 10.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100},
		{"team": 1, "shirt": 1, "position": Vector2(50.0, 30.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100}
	]
	var target := Vector2(30.0, 10.0)
	var ball := {
		"position": Vector2(8.0, 10.0),
		"velocity": Vector2.ZERO,
		"in_play": true,
		"pass": {"team": 0, "receiver_index": 1, "target": target}
	}
	var before_distance := Vector2(players[1].position).distance_to(target)
	var result: Dictionary = Movement.advance(players, ball, -1, -1, 0.1)
	var after_distance := Vector2(result.players[1].position).distance_to(target)
	runner.check(after_distance < before_distance, "intended receiver must move toward the pass target")
	runner.check(Vector2(result.players[0].position).distance_to(Vector2(players[0].position)) < 0.5, "pass movement should not pull unrelated teammates toward the receiver target")
