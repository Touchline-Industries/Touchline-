extends RefCounted
const Calibration := preload("res://scripts/match/calibration.gd")
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
const Possession := preload("res://scripts/match/possession.gd")
const Movement := preload("res://scripts/match/movement.gd")
const PlayerProfile := preload("res://scripts/match/player_profile.gd")
var runner

func test_attributes_influence_shot_and_tackle_decisions() -> void:
	var elite := {"shooting": 90, "defending": 90, "stamina": 90, "stamina_current": 100}
	var weak := {"shooting": 35, "defending": 35, "stamina": 90, "stamina_current": 100}
	runner.check(Calibration.shot_decision_chance(elite) > Calibration.shot_decision_chance(weak), "shooting should influence shot selection")
	runner.check(Calibration.tackle_chance(elite) > Calibration.tackle_chance(weak), "defending should influence tackle outcomes")

func test_fatigue_reduces_attribute_driven_decision_quality() -> void:
	var player := {"shooting": 80, "defending": 80, "stamina": 80, "stamina_current": 100}
	var fresh_shot := Calibration.shot_decision_chance(player)
	var tired := player.duplicate(true)
	tired.stamina_current = 20.0
	runner.check(Calibration.shot_decision_chance(tired) < fresh_shot, "fatigue should reduce effective shooting influence")
	runner.check(Calibration.tackle_chance(tired) < Calibration.tackle_chance(player), "fatigue should reduce effective defending influence")

func test_profiler_reports_tick_cost_without_changing_determinism() -> void:
	var setup := MatchSetup.build([], 7027)
	var sim := MatchSim.new(setup, 7027)
	var profile := Calibration.profile_steps(sim, 25)
	runner.check(int(profile.ticks) == 25, "profiler should report requested tick count")
	runner.check(is_equal_approx(float(profile.simulated_seconds), 2.5), "profiler should report simulated time")
	runner.check(float(profile.wall_time_ms) >= 0.0, "profiler should report non-negative wall time")
	runner.check(int(sim.snapshot().tick) == 25, "profiler should advance exactly the requested number of ticks")

func test_profiler_handles_zero_ticks() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 7028), 7028)
	var profile := Calibration.profile_steps(sim, 0)
	runner.check(int(profile.ticks) == 0 and float(profile.average_ms_per_tick) == 0.0, "zero-tick profile should be safe")
	runner.check(int(sim.snapshot().tick) == 0, "zero-tick profile must not advance simulation")

func test_tactical_passing_style_changes_available_passes() -> void:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var position := Vector2(10.0, 10.0) if team == 0 else Vector2(85.0, 10.0 + float(shirt) * 3.0)
			players.append({"team": team, "shirt": shirt + 1, "position": position, "velocity": Vector2.ZERO, "pace": 55, "passing": 70, "is_goalkeeper": shirt == 0})
	players[9].position = Vector2(20.0, 30.0)
	players[10].position = Vector2(54.0, 30.0)
	var conservative := Possession.select_pass(players, 9, [{"tactics": {"passing": 1}}, {}])
	var direct := Possession.select_pass(players, 9, [{"tactics": {"passing": 3}}, {}])
	runner.check(conservative.get("receiver_index", -1) != 10, "conservative style must not select a 34m pass")
	runner.check(direct.get("receiver_index", -1) == 10, "direct style should allow the 34m forward pass")

func test_tempo_changes_possession_decision_interval() -> void:
	runner.check(Calibration.pass_delay_seconds(3) < Calibration.pass_delay_seconds(1), "higher tempo should shorten the pass decision interval")
	runner.check(Calibration.pass_delay_seconds(1) >= 9.0, "patient build-up should allow players to retain possession longer")
	runner.check(Calibration.pass_delay_seconds(2) >= 8.0, "balanced build-up should not force an early release")
	runner.check(Calibration.pass_delay_seconds(3) >= 7.0, "high tempo should still allow a short period of controlled possession")
	runner.check(Calibration.pass_range(3) > Calibration.pass_range(1), "direct style should increase maximum pass range")

func test_shot_and_tackle_hazards_are_bounded_per_point_one_second_tick() -> void:
	var player := {"shooting": 75, "defending": 75, "stamina": 90, "stamina_current": 100}
	var shot_hazard := Calibration.shot_decision_chance(player)
	var tackle_hazard := Calibration.tackle_chance(player)
	runner.check(shot_hazard >= 0.0025 and shot_hazard <= 0.0045, "shot chance must be a low per-tick hazard")
	runner.check(tackle_hazard >= 0.001 and tackle_hazard <= 0.008, "tackle chance must be a low per-tick hazard")

func test_shot_conversion_is_context_and_quality_sensitive() -> void:
	var average_shooter := {"shooting": 65, "composure": 65, "stamina": 90, "stamina_current": 100}
	var elite_shooter := {"shooting": 90, "composure": 90, "stamina": 90, "stamina_current": 100}
	var average_keeper := {"keeping": 65, "stamina": 90, "stamina_current": 100}
	var elite_keeper := {"keeping": 90, "stamina": 90, "stamina_current": 100}
	var average_chance := Calibration.shot_goal_chance(average_shooter, average_keeper, 0.8, 0.7, 0.8)
	var elite_chance := Calibration.shot_goal_chance(elite_shooter, average_keeper, 0.8, 0.7, 0.8)
	var elite_keeper_chance := Calibration.shot_goal_chance(average_shooter, elite_keeper, 0.8, 0.7, 0.8)
	runner.check(average_chance >= 0.004 and average_chance <= 0.18, "ordinary shot conversion should remain within a plausible gameplay range")
	runner.check(elite_chance > average_chance, "better shooters should convert more often")
	runner.check(elite_keeper_chance < average_chance, "better goalkeepers should reduce conversion")

func test_pass_decision_records_pressure_or_tempo_trigger() -> void:
	var players := _pass_test_players(false)
	var tempo_result := Possession.advance(players, {"position": Vector2(20.0, 30.0)}, 0, 9, 8.0, 0.1, [{}, {}])
	var tempo_pass: Dictionary = tempo_result.ball.get("pass", {})
	runner.check(str(tempo_pass.get("decision_reason", "")) == "tempo", "elapsed possession should identify a tempo-triggered pass")

	players = _pass_test_players(true)
	var pressure_result := Possession.advance(players, {"position": Vector2(20.0, 30.0)}, 0, 9, 3.0, 0.1, [{}, {}])
	var pressure_pass: Dictionary = pressure_result.ball.get("pass", {})
	runner.check(str(pressure_pass.get("decision_reason", "")) == "pressure", "nearby defender should identify a pressure-triggered pass")

func _pass_test_players(near_pressure: bool) -> Array:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var position := Vector2(10.0, 8.0 + float(shirt) * 4.0) if team == 0 else Vector2(85.0, 8.0 + float(shirt) * 4.0)
			players.append({"team": team, "shirt": shirt + 1, "position": position, "velocity": Vector2.ZERO, "pace": 65, "passing": 70, "is_goalkeeper": shirt == 0})
	players[9].position = Vector2(20.0, 30.0)
	players[10].position = Vector2(27.0, 30.0)
	if near_pressure:
		# Keep the carrier under immediate pressure while leaving a genuinely
		# safe outlet away from the defender's challenge and passing lane.
		players[10].position = Vector2(20.0, 42.0)
		players[12].position = Vector2(21.2, 30.0)
	return players

func test_shot_selection_prefers_close_central_chances() -> void:
	var shooter := {"shooting": 75, "composure": 75, "decisions": 75, "stamina": 90, "stamina_current": 100}
	var close_central := Calibration.shot_decision_chance(shooter, 8.0, 0.95, 8.0, 0)
	var distant_wide := Calibration.shot_decision_chance(shooter, 24.0, 0.35, 8.0, 0)
	runner.check(close_central > distant_wide, "players should favour close central chances over distant shots from tight angles")

func test_shot_selection_accounts_for_pressure_and_passing_outlets() -> void:
	var shooter := {"shooting": 75, "composure": 75, "decisions": 75, "stamina": 90, "stamina_current": 100}
	var free_shot := Calibration.shot_decision_chance(shooter, 15.0, 0.8, 9.0, 0)
	var pressured_shot := Calibration.shot_decision_chance(shooter, 15.0, 0.8, 1.0, 0)
	var with_outlets := Calibration.shot_decision_chance(shooter, 15.0, 0.8, 9.0, 3)
	runner.check(pressured_shot > free_shot, "immediate pressure should sometimes accelerate a shot decision")
	runner.check(free_shot > with_outlets, "a player should be less likely to shoot when several viable teammates offer passes")

func test_selected_pass_leads_receiver_making_forward_run() -> void:
	var players := _pass_test_players(false)
	players[10].velocity = Vector2(4.0, 0.0)
	var selected := Possession.select_pass(players, 9, [{}, {}])
	runner.check(not selected.is_empty(), "the carrier should find the forward-running teammate as a passing option")
	runner.check(float(selected.target.x) > float(players[10].position.x) + 0.5, "the pass target should lead the receiver into forward space")

func test_player_profile_exposes_all_attributes_used_by_match_ai() -> void:
	var supplied := {
		"vision": 81, "decisions": 82, "teamwork": 83, "first_touch": 84,
		"off_the_ball": 85, "work_rate": 86, "aggression": 87, "marking": 88,
		"positioning": 89, "dribbling": 90, "agility": 91, "balance": 92
	}
	var profile := PlayerProfile.build("Attribute Test", 0, 9, supplied)
	for attribute in supplied:
		runner.check(int(profile.get(attribute, -1)) == int(supplied[attribute]), "player profile must preserve the supplied %s attribute" % attribute)
	var defaults := PlayerProfile.build("Default Test", 0, 9, {})
	for attribute in supplied:
		runner.check(int(defaults.get(attribute, -1)) == 50, "missing %s should receive a defined neutral default" % attribute)

func test_shared_player_speed_matches_movement_speed_and_fatigue() -> void:
	var fresh := {"pace": 80, "stamina": 90, "stamina_current": 100}
	var tired := fresh.duplicate(true)
	tired.stamina_current = 20.0
	var fresh_speed := Calibration.player_speed(fresh)
	var tired_speed := Calibration.player_speed(tired)
	runner.check(fresh_speed > tired_speed, "fatigue must reduce the shared running speed used for pass prediction")
	runner.check(is_equal_approx(Calibration.player_speed(fresh, true), lerpf(2.4, 5.0, 80.0 / 99.0) * 1.0), "carrier speed must use the same pace and fatigue model as movement")
	var players := [
		{"team": 0, "shirt": 1, "position": Vector2(20.0, 30.0), "velocity": Vector2.ZERO, "pace": 80, "stamina_current": 100},
		{"team": 0, "shirt": 2, "position": Vector2(25.0, 30.0), "velocity": Vector2.ZERO, "pace": 80, "stamina_current": 100},
		{"team": 1, "shirt": 1, "position": Vector2(70.0, 50.0), "velocity": Vector2.ZERO, "pace": 80, "stamina_current": 100}
	]
	var moved: Dictionary = Movement.advance(players, {"position": Vector2(20.0, 30.0)}, -1, -1, 0.1)
	var expected_speed := minf(16.0 * 0.1, Calibration.player_speed(players[0]))
	runner.check(is_equal_approx(Vector2(moved.players[0].velocity).length(), expected_speed), "movement velocity must use the shared player speed cap")

func test_pass_flight_advances_once_and_preserves_interception_state() -> void:
	var players := _pass_test_players(false)
	var start := Vector2(20.0, 30.0)
	var target := Vector2(30.0, 30.0)
	var ball := {"position": start, "velocity": Vector2(14.5, 0.0), "pass": {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": start, "target": target, "elapsed": 0.0, "duration": 1.0
	}}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(Vector2(result.ball.position).is_equal_approx(start.lerp(target, 0.1)), "pass flight should advance by exactly one simulation tick")
	runner.check(result.ball.has("pass"), "an unobstructed pass should remain in flight before its arrival time")
	runner.check(int(result.possession_team) == -1, "possession should remain unassigned while the ball is travelling")

func test_defender_intercepts_pass_crossing_their_position() -> void:
	var players := _pass_test_players(false)
	players[12].position = Vector2(25.0, 30.0)
	var start := Vector2(20.0, 30.0)
	var target := Vector2(30.0, 30.0)
	var ball := {"position": start, "pass": {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": start, "target": target, "elapsed": 0.4, "duration": 1.0
	}}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(not result.ball.has("pass"), "a defender on the ball's swept path should end the pass")
	runner.check(int(result.possession_team) == 1 and int(result.possession_player) == 1, "the intercepting defender should gain possession")
	runner.check(Vector2(result.ball.position).is_equal_approx(Vector2(players[12].position)), "the ball should be controlled at the interception point")

func test_receiver_controls_pass_at_arrival() -> void:
	var players := _pass_test_players(false)
	players[10].position = Vector2(30.0, 30.0)
	var start := Vector2(20.0, 30.0)
	var target := Vector2(30.0, 30.0)
	var ball := {"position": start, "pass": {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": start, "target": target, "elapsed": 0.9, "duration": 1.0
	}}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(not result.ball.has("pass"), "the pass marker should clear once the ball arrives")
	runner.check(int(result.possession_team) == 0 and int(result.possession_player) == 10, "the intended receiver should take possession on a controlled arrival")

func test_missed_pass_becomes_a_loose_ball() -> void:
	var players := _pass_test_players(false)
	players[10].position = Vector2(45.0, 45.0)
	var start := Vector2(20.0, 30.0)
	var target := Vector2(30.0, 30.0)
	var ball := {"position": start, "pass": {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": start, "target": target, "elapsed": 0.9, "duration": 1.0
	}}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(not result.ball.has("pass"), "an uncontrolled arrival should end the pass flight")
	runner.check(int(result.possession_team) == -1 and int(result.possession_player) == -1, "a missed pass must not award possession automatically")
	runner.check(Vector2(result.ball.position).is_equal_approx(target), "a missed pass should leave the ball at its actual landing point")

func test_interception_uses_synchronized_defender_and_ball_motion() -> void:
	var players := _pass_test_players(false)
	players[12].previous_position = Vector2(23.0, 25.0)
	players[12].position = Vector2(23.0, 35.0)
	var start := Vector2(20.0, 30.0)
	var target := Vector2(30.0, 30.0)
	var ball := {"position": start, "pass": {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": start, "target": target, "elapsed": 0.4, "duration": 1.0
	}}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(not result.ball.has("pass"), "a defender crossing the ball's path during the same tick should intercept it")
	runner.check(int(result.possession_team) == 1 and int(result.possession_player) == 1, "the moving defender should receive possession after the interception")

func test_pressing_defender_at_release_point_does_not_auto_intercept_pass() -> void:
	var players := _pass_test_players(false)
	players[10].position = Vector2(30.0, 30.0)
	# The nearest defender is close enough to trigger a pressured pass, but
	# this release-point contact belongs to the tackle system, not interception.
	players[12].position = Vector2(21.2, 30.0)
	var start := Vector2(20.0, 30.0)
	var target := Vector2(30.0, 30.0)
	var ball := {"position": start, "pass": {
		"team": 0, "passer_index": 9, "receiver_index": 10, "receiver_shirt": 11,
		"start": start, "target": target, "elapsed": 0.0, "duration": 1.0
	}}
	var result: Dictionary = Possession.advance(players, ball, -1, -1, 0.0, 0.1)
	runner.check(result.ball.has("pass"), "a defender 1.2m from the passer should not intercept the first centimetres of the pass")
	runner.check(int(result.possession_team) == -1, "the ball should remain in flight after leaving the pressured carrier")
