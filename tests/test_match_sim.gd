extends RefCounted
## Determinism and state-contract tests for the new match engine.
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
var runner

func test_setup_always_creates_two_elevens() -> void:
	var setup := MatchSetup.build([], 123)
	runner.check(setup.players.size() == 22, "a match setup must contain 22 players")
	runner.check(setup.players[0].is_goalkeeper, "the first player in each team sheet is the goalkeeper")
	runner.check(int(setup.players[11].team) == 1, "the second eleven must belong to the away team")

func test_simulation_uses_fixed_point_one_second_ticks() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 9), 9)
	var state := sim.step()
	runner.check(int(state.tick) == 1, "one step must advance one tick")
	runner.check(is_equal_approx(float(state.elapsed_seconds), 0.1), "one tick must equal exactly 0.1 simulation seconds")
	sim.step()
	runner.check(is_equal_approx(float(sim.snapshot().elapsed_seconds), 0.2), "two ticks must equal 0.2 simulation seconds")

func test_same_seed_and_commands_produce_identical_snapshots() -> void:
	var setup := MatchSetup.build([], 2026)
	var first := MatchSim.new(setup, 2026)
	var second := MatchSim.new(setup, 2026)
	first.queue_command({"type": "set_phase", "phase": "first_half"})
	second.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 25:
		first.step()
		second.step()
	runner.check(first.snapshot() == second.snapshot(), "same seed and command sequence must produce identical state")

func test_commands_are_validated_and_applied_on_next_tick() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 4), 4)
	runner.check(not sim.queue_command({"type": "teleport_ball"}), "unknown commands must be rejected")
	runner.check(not sim.queue_command({"type": "set_phase", "phase": "extra_time"}), "unknown phases must be rejected")
	runner.check(sim.queue_command({"type": "set_phase", "phase": "half_time"}), "valid phase command should be accepted")
	runner.check(sim.snapshot().phase == "kickoff", "queued commands must not mutate the current snapshot")
	runner.check(sim.step().phase == "half_time", "queued command should apply on the next tick")

func test_full_time_stops_advancing() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 5), 5)
	sim.queue_command({"type": "set_phase", "phase": "full_time"})
	var final_state := sim.step()
	var later_state := sim.step()
	runner.check(final_state.tick == later_state.tick, "full-time simulation must not advance further")
	runner.check(bool(sim.result().completed), "full-time result should be marked completed")

func test_players_move_during_active_play() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 11), 11)
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	var before: Dictionary = sim.snapshot()
	for _i in 20:
		sim.step()
	var after: Dictionary = sim.snapshot()
	var moved := false
	for i in after.players.size():
		if Vector2(before.players[i].position).distance_to(Vector2(after.players[i].position)) > 0.01:
			moved = true
			break
	runner.check(moved, "players should move during active play")

func test_ball_stays_attached_to_possession_carrier() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 12), 12)
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 30:
		sim.step()
	var state: Dictionary = sim.snapshot()
	var carrier_index := int(state.possession_team) * 11 + int(state.possession_player)
	var carrier: Dictionary = state.players[carrier_index]
	var expected: Vector2 = carrier.position + Vector2(0.75, 0.0)
	runner.check(Vector2(state.ball.position).distance_to(expected) < 0.001, "ball should remain at the carrier's dribbling offset")

func test_movement_respects_field_boundaries_and_speed() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 13), 13)
	sim.queue_command({"type": "set_phase", "phase": "second_half"})
	for _i in 1000:
		sim.step()
	var state: Dictionary = sim.snapshot()
	var all_inside := true
	var all_speed_limited := true
	for player in state.players:
		var position: Vector2 = player.position
		var velocity: Vector2 = player.velocity
		if position.x < 0.5 or position.x > 104.5 or position.y < 0.5 or position.y > 67.5:
			all_inside = false
		if velocity.length() > 7.01:
			all_speed_limited = false
	runner.check(all_inside, "players must remain inside the playable field")
	runner.check(all_speed_limited, "player velocity must respect the pace-based speed cap")

func test_same_seed_active_movement_is_reproducible() -> void:
	var setup := MatchSetup.build([], 77)
	var first := MatchSim.new(setup, 77)
	var second := MatchSim.new(setup, 77)
	first.queue_command({"type": "set_phase", "phase": "first_half"})
	second.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 150:
		first.step()
		second.step()
	runner.check(first.snapshot() == second.snapshot(), "active movement must remain deterministic for equal seeds")

const Possession := preload("res://scripts/match/possession.gd")

func _passing_test_players() -> Array:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var position := Vector2(10.0 + shirt * 2.0, 10.0) if team == 0 else Vector2(75.0 + shirt * 0.5, 55.0)
			players.append({
				"team": team, "shirt": shirt + 1, "position": position,
				"velocity": Vector2.ZERO, "pace": 70, "passing": 80,
				"defending": 65, "is_goalkeeper": shirt == 0
			})
	return players

func test_pass_selection_prefers_a_teammate_and_records_arrival_data() -> void:
	var players := _passing_test_players()
	var choice: Dictionary = Possession.select_pass(players, 9)
	runner.check(not choice.is_empty(), "a viable teammate should be selected for a pass")
	runner.check(int(players[choice.receiver_index].team) == int(players[9].team), "pass receiver must be a teammate")
	runner.check(float(choice.duration) > 0.0, "pass must have a positive flight duration")
	runner.check(float(choice.lane_clearance) > 0.0, "pass should report defensive lane clearance")

func test_pass_flight_moves_the_ball_and_can_be_intercepted() -> void:
	var players := _passing_test_players()
	var flight := {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": Vector2(10.0, 10.0), "target": Vector2(30.0, 10.0),
		"elapsed": 0.0, "duration": 1.0, "arrival_time": 0.0, "lane_clearance": 0.0
	}
	players[11]["position"] = Vector2(20.0, 10.0)
	var ball := {"position": Vector2(10.0, 10.0), "velocity": Vector2.ZERO, "in_play": true, "pass": flight}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.5)
	runner.check(int(result.possession_team) == 1, "defender on the passing lane should intercept the ball")
	runner.check(not result.ball.has("pass"), "intercepted pass must leave flight state")
	runner.check(Vector2(result.ball.position).distance_to(Vector2(20.0, 10.0)) < 0.001, "interception should put the ball at the defender")

func test_pass_reaches_receiver_when_inside_control_radius() -> void:
	var players := _passing_test_players()
	players[10]["position"] = Vector2(30.0, 10.0)
	var flight := {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": Vector2(10.0, 10.0), "target": Vector2(30.0, 10.0),
		"elapsed": 0.9, "duration": 1.0, "arrival_time": 0.0, "lane_clearance": 0.0
	}
	var ball := {"position": Vector2(28.0, 10.0), "velocity": Vector2(19.0, 0.0), "in_play": true, "pass": flight}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(int(result.possession_team) == 0, "receiver inside control radius should take possession")
	runner.check(int(result.possession_player) == 10, "the intended receiver should control the completed pass")

func test_pass_does_not_give_distant_receiver_possession() -> void:
	var players := _passing_test_players()
	players[10]["position"] = Vector2(50.0, 10.0)
	var flight := {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": Vector2(10.0, 10.0), "target": Vector2(30.0, 10.0),
		"elapsed": 0.9, "duration": 1.0, "arrival_time": 0.0, "lane_clearance": 0.0
	}
	var ball := {"position": Vector2(28.0, 10.0), "velocity": Vector2(19.0, 0.0), "in_play": true, "pass": flight}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(int(result.possession_team) == -1, "distant receiver must not receive a completed pass")
	runner.check(not result.ball.has("pass"), "missed pass should become a loose ball")

func test_same_seed_pass_sequences_are_reproducible() -> void:
	var setup := MatchSetup.build([], 909)
	var first := MatchSim.new(setup, 909)
	var second := MatchSim.new(setup, 909)
	first.queue_command({"type": "set_phase", "phase": "first_half"})
	second.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 800:
		first.step()
		second.step()
	runner.check(first.snapshot() == second.snapshot(), "possession and pass sequences must remain deterministic")

func test_active_match_automatically_attempts_a_pass() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 5150), 5150)
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	var observed_pass := false
	for _i in 1200:
		var state: Dictionary = sim.step()
		if state.ball.has("pass"):
			observed_pass = true
			break
	runner.check(observed_pass, "a player should attempt a pass after sustained possession when a teammate is available")

func test_nearby_player_recovers_a_loose_ball() -> void:
	var players := _passing_test_players()
	var ball := {"position": Vector2(28.0, 10.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(int(result.possession_team) == 0, "nearest player should recover a loose ball inside control radius")
	runner.check(int(result.possession_player) == 9, "the closest teammate should become the carrier")
