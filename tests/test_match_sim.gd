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
