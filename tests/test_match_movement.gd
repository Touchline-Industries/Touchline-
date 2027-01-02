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


func test_pass_flight_ball_is_not_advanced_by_movement() -> void:
	var players: Array = [
		{"team": 0, "shirt": 1, "position": Vector2(8.0, 10.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100},
		{"team": 0, "shirt": 2, "position": Vector2(20.0, 10.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100},
		{"team": 1, "shirt": 1, "position": Vector2(50.0, 30.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100}
	]
	var start := Vector2(8.0, 10.0)
	var target := Vector2(30.0, 10.0)
	var ball := {
		"position": start,
		"velocity": Vector2(14.5, 0.0),
		"in_play": true,
		"pass": {"team": 0, "receiver_index": 1, "start": start, "target": target, "elapsed": 0.0, "duration": 1.5}
	}
	var result: Dictionary = Movement.advance(players, ball, -1, -1, 0.1)
	runner.check(Vector2(result.ball.position).is_equal_approx(start), "movement must leave pass-flight ball position unchanged for Possession.advance to update exactly once")
	runner.check(Vector2(result.ball.velocity).is_equal_approx(Vector2(ball.velocity)), "movement must not alter pass-flight velocity")

func test_pass_receiver_accelerates_without_exceeding_attribute_speed_cap() -> void:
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
	var result: Dictionary = Movement.advance(players, ball, -1, -1, 0.1)
	var receiver_speed := Vector2(result.players[1].velocity).length()
	var teammate_speed := Vector2(result.players[0].velocity).length()
	var pace_cap := lerpf(3.2, 7.0, 70.0 / 99.0) * 1.0
	runner.check(receiver_speed > teammate_speed, "the intended receiver should accelerate harder toward the pass landing point")
	runner.check(receiver_speed <= pace_cap + 0.001, "pass reception movement must still respect the player's pace-based speed cap")

func test_player_brakes_and_settles_at_tactical_target_without_jitter() -> void:
	var players: Array = [
		{"team": 0, "shirt": 1, "position": Vector2(20.0, 20.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100}
	]
	var target := Vector2(24.0, 20.0)
	var ball := {"position": Vector2(52.5, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	for _tick in 120:
		var result: Dictionary = Movement.advance(players, ball, -1, -1, 0.1, [target])
		players = result.players
	var final_distance := Vector2(players[0].position).distance_to(target)
	var final_speed := Vector2(players[0].velocity).length()
	runner.check(final_distance < 0.15, "player should settle close to a stable tactical target")
	runner.check(final_speed < 0.10, "player should brake to a stop instead of oscillating around the target")


func test_teammate_separation_is_independent_of_iteration_order() -> void:
	var first := {"team": 0, "shirt": 1, "position": Vector2(20.0, 20.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100}
	var second := {"team": 0, "shirt": 2, "position": Vector2(20.6, 20.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100}
	var ball := {"position": Vector2(52.5, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var forward: Dictionary = Movement.advance([first, second], ball, -1, -1, 0.1, [Vector2(24.0, 20.0), Vector2(16.6, 20.0)])
	var reversed: Dictionary = Movement.advance([second, first], ball, -1, -1, 0.1, [Vector2(16.6, 20.0), Vector2(24.0, 20.0)])
	var forward_first: Vector2 = forward.players[0].position
	var reversed_first: Vector2 = reversed.players[1].position
	var forward_second: Vector2 = forward.players[1].position
	var reversed_second: Vector2 = reversed.players[0].position
	runner.check(forward_first.distance_to(reversed_first) < 0.0001, "player movement must not depend on whether a teammate was updated earlier in the loop")
	runner.check(forward_second.distance_to(reversed_second) < 0.0001, "teammate separation must use the same tick-start positions for every player")

func test_large_tactical_target_changes_are_rate_limited() -> void:
	var players: Array = [
		{"team": 0, "shirt": 1, "position": Vector2(20.0, 20.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100, "movement_target": Vector2(20.0, 20.0)}
	]
	var ball := {"position": Vector2(52.5, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = Movement.advance(players, ball, -1, -1, 0.1, [Vector2(80.0, 50.0)])
	var target_change: float = Vector2(result.players[0].movement_target).distance_to(Vector2(20.0, 20.0))
	runner.check(target_change <= 1.1001, "a sudden tactical reassignment must not move the target by more than the configured large-change limit in one tick")


func test_small_alternating_target_noise_does_not_reverse_player_each_tick() -> void:
	var players: Array = [
		{"team": 0, "shirt": 1, "position": Vector2(20.0, 20.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100, "movement_target": Vector2(24.0, 20.0)}
	]
	var ball := {"position": Vector2(52.5, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var previous_velocity := Vector2.ZERO
	for tick in 40:
		var noisy_target := Vector2(24.0 + (0.2 if tick % 2 == 0 else -0.2), 20.0)
		var result: Dictionary = Movement.advance(players, ball, -1, -1, 0.1, [noisy_target])
		players = result.players
		var velocity: Vector2 = players[0].velocity
		if previous_velocity.length() > 0.05:
			runner.check(velocity.dot(previous_velocity) >= -0.0001, "small alternating target noise must not reverse the player's movement direction")
		previous_velocity = velocity

func test_nearby_teammates_can_both_settle_without_repulsion_jitter() -> void:
	var players: Array = [
		{"team": 0, "shirt": 1, "position": Vector2(20.0, 20.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100},
		{"team": 0, "shirt": 2, "position": Vector2(20.6, 20.0), "velocity": Vector2.ZERO, "pace": 70, "stamina_current": 100}
	]
	var ball := {"position": Vector2(52.5, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var targets := [Vector2(20.0, 20.0), Vector2(20.6, 20.0)]
	for _tick in 30:
		var result: Dictionary = Movement.advance(players, ball, -1, -1, 0.1, targets)
		players = result.players
	for i in players.size():
		runner.check(Vector2(players[i].velocity).length() < 0.01, "nearby teammates at their own targets must be allowed to remain stationary")
