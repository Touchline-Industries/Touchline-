extends RefCounted
## Determinism and state-contract tests for the new match engine.
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
const EngineMatchView := preload("res://scripts/match/engine_match_view.gd")
const Movement := preload("res://scripts/match/movement.gd")
const MatchLaws := preload("res://scripts/match/match_laws.gd")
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
	for _i in 5:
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
	players[10].position = Vector2(36.0, 10.0)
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

func test_sustained_possession_uses_a_genuinely_viable_pass() -> void:
	var players := _passing_test_players()
	players[9].position = Vector2(28.0, 10.0)
	players[10].position = Vector2(42.0, 10.0)
	for index in range(11, 22):
		players[index].position = Vector2(85.0 + float(index % 3), 55.0)
	var ball := {"position": Vector2(28.0, 10.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = Possession.advance(players, ball, 0, 9, 8.2, 0.1)
	runner.check(result.ball.has("pass"), "sustained possession should trigger a pass when a teammate is reachable and the lane is clear")
	if result.ball.has("pass"):
		runner.check(int(result.ball.pass.receiver_index) == 10, "the viable nearby teammate should receive the pass")

func test_carrier_keeps_dribbling_when_no_viable_pass_exists() -> void:
	var players := _passing_test_players()
	players[9].position = Vector2(28.0, 10.0)
	for index in range(0, 11):
		if index != 9:
			players[index].position = Vector2(0.5, 67.5)
	for index in range(11, 22):
		players[index].position = Vector2(85.0 + float(index % 3), 55.0)
	var ball := {"position": Vector2(28.0, 10.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = Possession.advance(players, ball, 0, 9, 5.4, 0.1)
	runner.check(not result.ball.has("pass"), "the carrier should retain possession rather than force a pass when no teammate is reachable")
	runner.check(int(result.possession_team) == 0 and int(result.possession_player) == 9, "the carrier should keep the ball and continue dribbling")

func test_nearby_player_recovers_a_loose_ball() -> void:
	var players := _passing_test_players()
	var ball := {"position": Vector2(28.0, 10.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(int(result.possession_team) == 0, "nearest player should recover a loose ball inside control radius")
	runner.check(int(result.possession_player) == 9, "the closest teammate should become the carrier")


const TeamBrain := preload("res://scripts/match/team_brain.gd")

func _team_brain_players() -> Array:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var x := 12.0 + shirt * 7.0 if team == 0 else 93.0 - shirt * 7.0
			var y := 8.0 + (shirt % 5) * 12.0
			players.append({
				"team": team, "shirt": shirt + 1, "position": Vector2(x, y),
				"home_position": Vector2(x, y), "velocity": Vector2.ZERO,
				"pace": 65, "role": "Balanced", "is_goalkeeper": shirt == 0
			})
	return players

func test_team_brain_targets_stay_inside_field_and_keep_goalkeepers_home() -> void:
	var players := _team_brain_players()
	var brain: Dictionary = TeamBrain.calculate(players, {"position": Vector2(54.0, 30.0)}, 0, [])
	runner.check(brain.targets.size() == 22, "team brain should return one target per player")
	var all_inside := true
	for target in brain.targets:
		var point: Vector2 = target
		if point.x < 0.5 or point.x > 104.5 or point.y < 0.5 or point.y > 67.5:
			all_inside = false
	runner.check(all_inside, "all tactical targets must stay inside the field")
	runner.check(Vector2(brain.targets[0]).x >= 4.0 and Vector2(brain.targets[0]).x <= 12.0, "home goalkeeper should retain a goal-side home target")

func test_support_runs_create_forward_passing_options() -> void:
	var players := _team_brain_players()
	var ball_position := Vector2(42.0, 34.0)
	var brain: Dictionary = TeamBrain.calculate(players, {"position": ball_position}, 0, [])
	var advanced_support := 0
	for index in range(1, 11):
		if Vector2(brain.targets[index]).x > ball_position.x + 3.0:
			advanced_support += 1
	runner.check(advanced_support >= 2, "several teammates should offer forward support runs")

func test_pressing_selects_only_nearest_defenders() -> void:
	var players := _team_brain_players()
	var ball_position := Vector2(50.0, 34.0)
	var brain: Dictionary = TeamBrain.calculate(players, {"position": ball_position}, 0, [])
	var selected: Array = brain.pressers[1]
	runner.check(selected.size() == 4, "default press instruction should select four coordinated pressers")
	var nearest_distance := INF
	for index in range(11, 22):
		if not bool(players[index].is_goalkeeper):
			nearest_distance = minf(nearest_distance, Vector2(players[index].position).distance_to(ball_position))
	var selected_nearest := true
	for index in selected:
		if Vector2(players[int(index)].position).distance_to(ball_position) > nearest_distance + 25.0:
			selected_nearest = false
	runner.check(selected_nearest, "pressers should be selected from the nearest outfield defenders")

func test_marking_assigns_goal_side_targets_to_non_pressing_defenders() -> void:
	var players := _team_brain_players()
	var brain: Dictionary = TeamBrain.calculate(players, {"position": Vector2(50.0, 34.0)}, 0, [])
	var assignments: Dictionary = TeamBrain._assign_marks(players, 1, brain.pressers[1], Vector2(50.0, 34.0))
	var valid := true
	for defender_index in assignments:
		var opponent_index := int(assignments[defender_index])
		var target: Vector2 = brain.targets[int(defender_index)]
		var opponent: Vector2 = players[opponent_index].position
		if target.distance_to(opponent) > Vector2(players[int(defender_index)].position).distance_to(opponent) + 5.0:
			valid = false
	runner.check(not assignments.is_empty(), "non-pressing defenders should receive marking assignments")
	runner.check(valid, "marking targets should close space to assigned opponents")

func test_offside_detection_works_in_both_attack_directions() -> void:
	var players := _team_brain_players()
	players[9].position = Vector2(96.0, 30.0)
	players[10].position = Vector2(92.0, 38.0)
	players[11 + 9].position = Vector2(80.0, 20.0)
	players[11 + 10].position = Vector2(84.0, 44.0)
	var home_attack: Dictionary = TeamBrain.detect_offside(players, Vector2(70.0, 34.0))
	runner.check(home_attack.players.has(9) or home_attack.players.has(10), "home attacker beyond ball and second-last defender should be offside")
	players[9].position = Vector2(9.0, 30.0)
	players[10].position = Vector2(13.0, 38.0)
	players[11 + 9].position = Vector2(6.0, 20.0)
	players[11 + 10].position = Vector2(7.0, 44.0)
	var away_attack: Dictionary = TeamBrain.detect_offside(players, Vector2(35.0, 34.0))
	var away_flagged := false
	for index in away_attack.players:
		if int(index) >= 11:
			away_flagged = true
	runner.check(away_flagged, "away attacker beyond ball and second-last defender should be offside")

func test_team_brain_and_simulation_are_deterministic() -> void:
	var setup := MatchSetup.build([], 8801)
	var first := MatchSim.new(setup, 8801)
	var second := MatchSim.new(setup, 8801)
	first.queue_command({"type": "set_phase", "phase": "first_half"})
	second.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 250:
		first.step()
		second.step()
	runner.check(first.snapshot() == second.snapshot(), "team intelligence must preserve seeded simulation determinism")
	runner.check(first.snapshot().has("offside_lines"), "simulation snapshots should expose offside-line data")


func test_active_carrier_keeps_an_attacking_run_target() -> void:
	var players := _team_brain_players()
	var carrier_index := 9
	players[carrier_index].position = Vector2(45.0, 34.0)
	players[carrier_index].home_position = Vector2(45.0, 34.0)
	var brain: Dictionary = TeamBrain.calculate(players, {"position": Vector2(45.75, 34.0)}, 0, [])
	runner.check(Vector2(brain.targets[carrier_index]).x > 50.0, "the ball carrier should continue moving toward the attacking goal")


func test_goalkeeper_carrier_is_not_pinned_to_goal_by_keeper_positioning() -> void:
	var players := _team_brain_players()
	var keeper_index := 0
	var keeper_position: Vector2 = players[keeper_index].position
	var ball_position := keeper_position + Vector2(0.75, 0.0)
	var brain: Dictionary = TeamBrain.calculate(players, {"position": ball_position}, 0, [], -1, 0)
	var keeper_target: Vector2 = brain.targets[keeper_index]
	runner.check(keeper_target.x <= keeper_position.x + 3.0, "a goalkeeper in possession must remain goal-side and distribute rather than attack")

func test_team_brain_uses_authoritative_possession_player() -> void:
	var players := _team_brain_players()
	players[9].position = Vector2(45.0, 34.0)
	players[0].position = Vector2(45.0, 34.0)
	var brain: Dictionary = TeamBrain.calculate(players, {"position": Vector2(45.75, 34.0)}, 0, [], -1, 9)
	var carrier_target: Vector2 = brain.targets[9]
	runner.check(carrier_target.x > 48.0, "the exact possession player must receive the carrier target even when another teammate is equally close to the ball")

func test_live_tactics_commands_update_the_team_sheet() -> void:
	var setup := MatchSetup.build([], 501)
	var sim := MatchSim.new(setup, 501)
	runner.check(sim.queue_command({"type": "set_tactics", "team": 0, "tactics": {"tempo": 3, "passing": 3, "press": 2}}), "valid live tactical command should be accepted")
	runner.check(not sim.queue_command({"type": "set_tactics", "team": 2, "tactics": {}}), "tactical commands must reject invalid team indexes")
	runner.check(int(sim.snapshot().teams[0].get("tactic", {}).get("tempo", 0)) == 0, "queued tactics must not mutate the current state")
	var updated := sim.step()
	runner.check(int(updated.teams[0].get("tactic", {}).get("tempo", 0)) == 3, "tactical command should apply on the next tick")
	runner.check(int(updated.teams[0].get("tactic", {}).get("passing", 0)) == 3, "passing instruction should be stored in simulation state")

func test_initial_kickoff_starts_at_the_center_spot() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 9001), 9001)
	var state: Dictionary = sim.snapshot()
	runner.check(Vector2(state.ball.position).distance_to(Vector2(52.5, 34.0)) < 0.001, "kickoff ball should start at the center spot")
	runner.check(Vector2(state.players[9].position).distance_to(Vector2(52.5, 34.0)) < 0.001, "opening kickoff taker should start at the center spot")
	runner.check(Vector2(state.players[9].home_position).distance_to(Vector2(52.5, 34.0)) > 1.0, "kickoff positioning should preserve the player's tactical home position")

func test_headless_steps_match_snapshot_steps_for_same_seed() -> void:
	var setup := MatchSetup.build([], 9002)
	var visible_sim := MatchSim.new(setup, 9002)
	var headless_sim := MatchSim.new(setup, 9002)
	visible_sim.queue_command({"type": "set_phase", "phase": "first_half"})
	headless_sim.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 300:
		visible_sim.step()
		var no_snapshot: Dictionary = headless_sim.step(false)
		runner.check(no_snapshot.is_empty(), "headless step should avoid allocating a snapshot")
	runner.check(visible_sim.snapshot() == headless_sim.snapshot(), "headless stepping must preserve deterministic match state")

func test_substitution_replaces_player_and_tracks_five_sub_limit() -> void:
	var bench: Array = []
	for i in 6:
		bench.append({"name": "Bench %d" % (i + 1), "attributes": {"pace": 90 - i, "passing": 75, "shooting": 70, "defending": 65, "stamina": 90, "composure": 80}})
	var setup := MatchSetup.build([{"bench": bench}, {}], 9030)
	var sim := MatchSim.new(setup, 9030)
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	sim.step()
	var original: Dictionary = sim.snapshot().players[0]
	runner.check(sim.snapshot().bench[0].size() == 6, "six substitute profiles should be prepared")
	for substitution in 5:
		var command := {"type": "substitute", "team": 0, "off_shirt": substitution + 1, "bench_index": 0}
		runner.check(sim.queue_command(command), "each of the first five substitutions should be accepted")
		sim.step()
	var state: Dictionary = sim.snapshot()
	runner.check(int(state.substitutions[0]) == 5, "team should have five substitutions recorded")
	runner.check(sim.result().substitution_log.size() == 5, "final result should preserve the substitution log")
	runner.check(str(sim.result().substitution_log[4].incoming_name) == "Bench 5", "substitution log should record the incoming player identity")
	runner.check(state.bench[0].size() == 1, "used substitutes should be removed from the bench")
	runner.check(str(state.players[4].name) == "Bench 5", "replacement should occupy the outgoing player's match slot")
	runner.check(int(state.players[0].shirt) == int(original.shirt), "replacement should inherit the outgoing shirt/slot index")
	runner.check(not sim.queue_command({"type": "substitute", "team": 0, "off_shirt": 6, "bench_index": 0}), "sixth substitution should be rejected")

func test_pass_is_not_intercepted_at_the_kick_point() -> void:
	var players := _passing_test_players()
	players[11]["position"] = Vector2(10.0, 10.0)
	var flight := {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": Vector2(10.0, 10.0), "target": Vector2(30.0, 10.0),
		"elapsed": 0.0, "duration": 1.0, "arrival_time": 0.0, "lane_clearance": 0.0
	}
	var ball := {"position": Vector2(10.0, 10.0), "velocity": Vector2(19.0, 0.0), "in_play": true, "pass": flight}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(int(result.possession_team) == -1 and result.ball.has("pass"), "a defender at the kick point must not intercept the pass on release")


func test_repeated_identical_events_receive_distinct_sequence_numbers() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 9917), 9917)
	var before := int(sim.snapshot().event_sequence)
	sim._record_event("goal")
	var first := sim.snapshot()
	sim._record_event("goal")
	var second := sim.snapshot()
	runner.check(int(first.event_sequence) == before + 1, "first event should advance the event sequence")
	runner.check(int(second.event_sequence) == before + 2, "repeated identical events must still advance the sequence")
	runner.check(str(second.last_event) == "goal", "event label should remain available alongside its sequence")
	runner.check(second.events_this_tick.size() == 2, "event history must retain both repeated events")
	sim._record_event("corner")
	var same_tick_events: Array = sim.snapshot().events_this_tick
	runner.check(same_tick_events.size() == 3 and str(same_tick_events[2].type) == "corner", "multiple event types in one tick must remain individually observable")

func test_pass_execution_quality_rewards_skill_and_penalises_difficulty() -> void:
	var skilled_passer := {"passing": 92, "vision": 90, "technique": 88, "stamina_current": 95}
	var weak_passer := {"passing": 38, "vision": 42, "technique": 35, "stamina_current": 55}
	var secure_receiver := {"first_touch": 88}
	var weak_receiver := {"first_touch": 35}
	var easy_pass := {"start": Vector2(20.0, 30.0), "target": Vector2(30.0, 30.0), "carrier_pressure": 8.0}
	var difficult_pass := {"start": Vector2(20.0, 30.0), "target": Vector2(50.0, 30.0), "carrier_pressure": 0.8}
	var skilled_quality := Possession.pass_execution_quality(skilled_passer, secure_receiver, easy_pass)
	var weak_quality := Possession.pass_execution_quality(weak_passer, weak_receiver, easy_pass)
	var difficult_quality := Possession.pass_execution_quality(skilled_passer, secure_receiver, difficult_pass)
	runner.check(skilled_quality > weak_quality, "passing, vision, technique and first touch must improve execution quality")
	runner.check(skilled_quality > difficult_quality, "long passes under close pressure must be harder to execute")
	runner.check(skilled_quality <= 0.975 and weak_quality >= 0.58, "pass execution quality must remain inside calibrated bounds")

func test_pass_execution_is_seeded_and_can_misplace_the_target() -> void:
	var players := _passing_test_players()
	players[9].position = Vector2(28.0, 10.0)
	players[10].position = Vector2(42.0, 10.0)
	for index in range(11, 22):
		players[index].position = Vector2(85.0 + float(index % 3), 55.0)
	var setup_ball := {"position": Vector2(28.0, 10.0), "velocity": Vector2.ZERO, "in_play": true}
	var first_rng := RandomNumberGenerator.new()
	var second_rng := RandomNumberGenerator.new()
	first_rng.seed = 441
	second_rng.seed = 441
	var first := Possession.advance(players, setup_ball, 0, 9, 8.2, 0.1, [], first_rng)
	var second := Possession.advance(players, setup_ball, 0, 9, 8.2, 0.1, [], second_rng)
	runner.check(first.ball == second.ball, "identical RNG seeds must produce identical pass execution")
	if first.ball.has("pass"):
		runner.check(first.ball.pass.has("execution_quality") and first.ball.pass.has("execution_outcome"), "pass flight must expose technical execution diagnostics")

func test_match_view_uses_a_slower_five_minute_default_playback() -> void:
	runner.check(is_equal_approx(EngineMatchView.BASE_SIMULATION_TICKS_PER_REAL_SECOND, 180.0), "54,000 simulation ticks should run over about five wall-clock minutes at default speed")

func test_small_tactical_target_changes_are_smoothed() -> void:
	var players: Array = [{
		"team": 0, "shirt": 1, "position": Vector2(20.0, 20.0),
		"velocity": Vector2.ZERO, "pace": 65, "stamina_current": 100
	}]
	var ball := {"position": Vector2(50.0, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	for tick in 80:
		var target := Vector2(25.0 + (0.8 if tick % 2 == 0 else -0.8), 20.0)
		var moved: Dictionary = Movement.advance(players, ball, -1, -1, 0.1, [target])
		players = moved.players
	var settled_target: Vector2 = players[0].movement_target
	runner.check(absf(settled_target.x - 25.0) < 0.25, "small alternating tactical target changes should converge instead of flipping every tick")

func test_overlapping_teammates_receive_separation_motion() -> void:
	var players: Array = [
		{"team": 0, "shirt": 1, "position": Vector2(30.0, 30.0), "velocity": Vector2.ZERO, "pace": 65, "stamina_current": 100},
		{"team": 0, "shirt": 2, "position": Vector2(30.0, 30.0), "velocity": Vector2.ZERO, "pace": 65, "stamina_current": 100}
	]
	var ball := {"position": Vector2(50.0, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var moved: Dictionary = Movement.advance(players, ball, -1, -1, 0.1, [Vector2(30.0, 30.0), Vector2(30.0, 30.0)])
	var result_players: Array = moved.players
	runner.check(Vector2(result_players[0].position).distance_to(Vector2(result_players[1].position)) > 0.001, "teammates at the same point should be separated deterministically")

func test_controlled_ball_records_last_touch_team() -> void:
	var players: Array = [{
		"team": 0, "shirt": 1, "position": Vector2(80.0, 30.0),
		"velocity": Vector2.ZERO, "pace": 65, "stamina_current": 100
	}]
	var ball := {"position": Vector2(80.75, 30.0), "velocity": Vector2.ZERO, "in_play": true}
	var moved: Dictionary = Movement.advance(players, ball, 0, 0, 0.1, [Vector2(80.0, 30.0)])
	runner.check(int(moved.ball.get("last_touch_team", -1)) == 0, "the team controlling the ball must be recorded as last touch")

func test_goal_line_restart_uses_last_touch_attribution() -> void:
	var defender_touch := MatchLaws.detect_restart({"position": Vector2(-0.5, 34.0), "last_touch_team": 0}, 0)
	var attacker_touch := MatchLaws.detect_restart({"position": Vector2(-0.5, 34.0), "last_touch_team": 1}, 1)
	runner.check(str(defender_touch.get("type", "")) == "corner" and int(defender_touch.get("team", -1)) == 1, "defender last touch behind own goal should award a corner to opponents")
	runner.check(str(attacker_touch.get("type", "")) == "goal_kick" and int(attacker_touch.get("team", -1)) == 0, "attacker last touch behind opponents' goal should award a goal kick to defenders")

func test_offside_attacker_involvement_interrupts_pass() -> void:
	var players: Array = [
		{"team": 0, "shirt": 1, "position": Vector2(10.0, 10.0)},
		{"team": 0, "shirt": 2, "position": Vector2(20.0, 10.0)},
		{"team": 0, "shirt": 3, "position": Vector2(15.0, 10.0)},
		{"team": 1, "shirt": 1, "position": Vector2(40.0, 40.0)}
	]
	var flight := {
		"team": 0, "passer_index": 0, "receiver_index": 1, "receiver_shirt": 2,
		"start": Vector2(10.0, 10.0), "target": Vector2(20.0, 10.0),
		"elapsed": 0.0, "duration": 1.0, "offside_players": [2]
	}
	var ball := {"position": Vector2(10.0, 10.0), "velocity": Vector2.ZERO, "in_play": true, "pass": flight}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.5)
	runner.check(result.has("offside"), "an attacker flagged at the moment of the pass must be penalised when they become involved")
	if result.has("offside"):
		runner.check(int(result.offside.team) == 0, "offside record should identify the attacking team")
		runner.check(not result.ball.has("pass"), "offside should terminate the pass flight")

func test_unknown_last_touch_does_not_default_to_home_team() -> void:
	var restart := MatchLaws.detect_restart({"position": Vector2(-0.5, 34.0)}, -1)
	runner.check(restart.is_empty(), "unknown last-touch attribution must not invent a restart team")
