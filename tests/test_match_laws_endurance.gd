extends RefCounted
const Laws := preload("res://scripts/match/match_laws.gd")
const Endurance := preload("res://scripts/match/endurance.gd")
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
const Possession := preload("res://scripts/match/possession.gd")
var runner

func _players() -> Array:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			players.append({"team": team, "shirt": shirt + 1, "position": Vector2(52.5 + float(shirt), 34.0), "velocity": Vector2.ZERO, "stamina": 70, "stamina_current": 70, "is_goalkeeper": shirt == 0})
	return players

func test_touchline_out_awards_throw_in_to_opponent() -> void:
	var restart := Laws.detect_restart({"position": Vector2(40.0, -0.2)}, 0)
	runner.check(str(restart.type) == "throw_in" and int(restart.team) == 1, "touchline out should award a throw-in to the other team")

func test_goal_line_out_distinguishes_corner_and_goal_kick() -> void:
	var corner := Laws.detect_restart({"position": Vector2(-0.2, 10.0)}, 0)
	var goal_kick := Laws.detect_restart({"position": Vector2(-0.2, 10.0)}, 1)
	runner.check(str(corner.type) == "corner", "defender's last touch over own goal line should award a corner")
	runner.check(str(goal_kick.type) == "goal_kick", "attacker's last touch over goal line should award a goal kick")

func test_restart_places_ball_and_enforces_exclusion_radius() -> void:
	var players := _players()
	var restart := {"type": "free_kick", "team": 0, "position": Vector2(52.5, 34.0)}
	var staged := Laws.stage_restart(players, restart)
	runner.check(not Laws.restart_is_legal(players, restart), "original positions should violate restart exclusion")
	runner.check(Laws.restart_is_legal(staged, restart), "opponents should be moved outside the exclusion radius")
	var ball := Laws.restart_ball(restart)
	runner.check(not bool(ball.in_play) and str(ball.restart) == "free_kick", "restart ball should be stationary and out of play")

func test_foul_resolution_is_seeded_and_cards_are_valid() -> void:
	var players := _players()
	players[9].position = Vector2(50.0, 34.0)
	players[20].position = Vector2(50.5, 34.0)
	var found := false
	for seed_value in range(1, 300):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var foul := Laws.resolve_foul(players, 9, rng, true)
		if not foul.is_empty():
			found = true
			runner.check(str(foul.card) in ["none", "yellow", "red"], "foul card outcome must be valid")
			runner.check(int(foul.team) == 0, "free kick should go to fouled player's team")
			break
	runner.check(found, "a close challenge should produce a foul across seeded trials")


func test_foul_resolution_requires_an_actual_tackle_challenge() -> void:
	var players := _players()
	players[9].position = Vector2(50.0, 34.0)
	players[20].position = Vector2(50.5, 34.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var foul := Laws.resolve_foul(players, 9, rng, false)
	runner.check(foul.is_empty(), "proximity alone must never create a foul without a tackle challenge")

func test_fatigue_reduces_effective_pace_and_halftime_recovers() -> void:
	var player := {"pace": 80, "stamina": 80, "stamina_current": 100, "velocity": Vector2(6.0, 0.0)}
	var fresh := Endurance.effective_rating(player, "pace")
	var tired_player := player.duplicate(true)
	tired_player.stamina_current = 20.0
	var tired := Endurance.effective_rating(tired_player, "pace")
	runner.check(tired < fresh, "low stamina should reduce effective attributes")
	var drained := Endurance.advance([player], 10.0, true)
	runner.check(float(drained[0].stamina_current) < 100.0, "active play should drain stamina")
	var recovered := Endurance.halftime_recovery([tired_player])
	runner.check(float(recovered[0].stamina_current) > 20.0, "halftime should restore stamina")

func test_half_time_command_recovers_players_and_starts_second_half() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 612), 612)
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 5:
		sim.step()
	sim.queue_command({"type": "set_phase", "phase": "half_time"})
	sim.step()
	var state: Dictionary = sim.step()
	runner.check(str(state.phase) == "second_half", "half-time should transition into the second half")
	runner.check(float(state.players[0].stamina_current) >= float(state.players[0].stamina), "halftime should recover player stamina")

func test_pass_selection_rejects_offside_receiver_at_kick_moment() -> void:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var x := 55.0 if team == 0 else 75.0
			if team == 0 and shirt == 0:
				x = 50.0
			if team == 0 and shirt == 1:
				x = 58.0
			if team == 0 and shirt == 2:
				x = 86.0
			if team == 1 and shirt == 1:
				x = 80.0
			var y := 44.0 if team == 0 and shirt == 1 else 34.0
			players.append({"team": team, "shirt": shirt + 1, "position": Vector2(x, y), "velocity": Vector2.ZERO, "pace": 70, "passing": 80, "vision": 80, "decisions": 80})
	var ball_position := Vector2(55.0, 34.0)
	runner.check(Possession.is_offside_at_pass(players, 0, 2, ball_position), "receiver beyond ball and second-last opponent should be offside")
	runner.check(not Possession.is_offside_at_pass(players, 0, 1, ball_position), "receiver behind the offside line should remain eligible")
	var pass_choice := Possession.select_pass(players, 0)
	runner.check(not pass_choice.is_empty() and int(pass_choice.receiver_index) != 2, "pass selection must not target an offside teammate")

func test_restart_stages_the_restart_taker_at_the_ball() -> void:
	var players := _players()
	var restart := {"type": "throw_in", "team": 0, "position": Vector2(40.0, 0.5)}
	var staged := Laws.stage_restart(players, restart)
	var taker := -1
	var nearest := INF
	for i in staged.size():
		if int(staged[i].team) == 0:
			var distance := Vector2(staged[i].position).distance_to(Vector2(40.0, 0.5))
			if distance < nearest:
				nearest = distance
				taker = i
	runner.check(taker >= 0 and nearest < 0.01, "the restart taker should be positioned exactly at the restart spot")
	runner.check(Vector2(staged[taker].velocity).length() < 0.001, "restart taker should be stationary before the restart")

func test_goal_kick_uses_goalkeeper_as_restart_taker() -> void:
	var players := _players()
	players[0].position = Vector2(4.0, 34.0)
	players[1].position = Vector2(5.0, 34.0)
	var staged := Laws.stage_restart(players, {"type": "goal_kick", "team": 0, "position": Vector2(5.5, 34.0)})
	runner.check(Vector2(staged[0].position).distance_to(Vector2(5.5, 34.0)) < 0.01, "goalkeeper should take a goal kick")
	runner.check(Vector2(staged[1].position).distance_to(Vector2(5.5, 34.0)) > 0.1, "outfield players should not replace the goalkeeper as goal-kick taker")

func test_penalty_area_and_spot_are_correct_for_both_attack_directions() -> void:
	runner.check(Laws.is_penalty_area(0, Vector2(94.0, 34.0)), "team zero attacks the right-side penalty area")
	runner.check(Laws.is_penalty_area(1, Vector2(11.0, 34.0)), "team one attacks the left-side penalty area")
	runner.check(not Laws.is_penalty_area(0, Vector2(80.0, 34.0)), "outside the box should not be a penalty area")
	runner.check(Laws.penalty_spot(0) == Vector2(94.0, 34.0), "team zero penalty spot should be eleven metres from the right goal")
	runner.check(Laws.penalty_spot(1) == Vector2(11.0, 34.0), "team one penalty spot should be eleven metres from the left goal")

func test_penalty_restart_positions_taker_keeper_and_other_players_legally() -> void:
	var players := _players()
	var restart := {"type": "penalty", "team": 0, "position": Laws.penalty_spot(0)}
	var staged := Laws.stage_restart(players, restart)
	var taker := -1
	var nearest := INF
	for i in staged.size():
		if int(staged[i].team) == 0 and not bool(staged[i].is_goalkeeper):
			var distance := Vector2(staged[i].position).distance_to(Vector2(restart.position))
			if distance < nearest:
				nearest = distance
				taker = i
	runner.check(taker >= 0 and nearest < 0.01, "penalty taker should stand on the spot")
	runner.check(Vector2(staged[11].position).distance_to(Vector2(101.0, 34.0)) < 0.01, "defending goalkeeper should be on the goal line")
	runner.check(Laws.restart_is_legal(staged, restart), "all other players should be outside the penalty area and arc")

func test_penalty_outcome_is_seeded_and_composure_matters() -> void:
	var players := _players()
	players[9].shooting = 70
	players[9].composure = 30
	players[9].stamina = 100
	players[9].stamina_current = 100
	players[11].keeping = 70
	players[11].stamina = 100
	players[11].stamina_current = 100
	var rng_a := RandomNumberGenerator.new()
	var rng_b := RandomNumberGenerator.new()
	rng_a.seed = 515
	rng_b.seed = 515
	var first := Laws.resolve_penalty(players, 0, 9, rng_a)
	var second := Laws.resolve_penalty(players, 0, 9, rng_b)
	runner.check(first == second, "same seed should produce the same penalty outcome")
	var low_composure_goals := 0
	var high_composure_goals := 0
	var elite_players := players.duplicate(true)
	elite_players[9].composure = 95
	for seed_value in range(1, 201):
		var low_rng := RandomNumberGenerator.new()
		var high_rng := RandomNumberGenerator.new()
		low_rng.seed = seed_value
		high_rng.seed = seed_value
		if bool(Laws.resolve_penalty(players, 0, 9, low_rng).goal):
			low_composure_goals += 1
		if bool(Laws.resolve_penalty(elite_players, 0, 9, high_rng).goal):
			high_composure_goals += 1
	runner.check(high_composure_goals > low_composure_goals, "higher composure should improve penalty conversion")

func test_fouls_in_penalty_area_are_much_rarer_than_outside() -> void:
	var inside_players := _players()
	inside_players[9].position = Vector2(90.0, 34.0)
	inside_players[20].position = Vector2(90.5, 34.0)
	var outside_players := _players()
	outside_players[9].position = Vector2(70.0, 34.0)
	outside_players[20].position = Vector2(70.5, 34.0)
	var inside_fouls := 0
	var outside_fouls := 0
	for seed_value in range(1, 1001):
		var inside_rng := RandomNumberGenerator.new()
		inside_rng.seed = seed_value
		if not Laws.resolve_foul(inside_players, 9, inside_rng, true).is_empty():
			inside_fouls += 1
		var outside_rng := RandomNumberGenerator.new()
		outside_rng.seed = seed_value
		if not Laws.resolve_foul(outside_players, 9, outside_rng, true).is_empty():
			outside_fouls += 1
	runner.check(outside_fouls > 300, "normal foul rate should remain active outside the penalty area")
	runner.check(inside_fouls >= 5 and inside_fouls <= 30, "penalty-area foul rate should be low but non-zero, not practically absent or excessive")


func test_shot_last_touch_attribution_drives_corner_and_goal_kick() -> void:
	var parried_wide := {"position": Vector2(105.5, 34.0), "last_touch_team": 1}
	var missed_by_attacker := {"position": Vector2(105.5, 34.0), "last_touch_team": 0}
	var corner := Laws.detect_restart(parried_wide, -1)
	var goal_kick := Laws.detect_restart(missed_by_attacker, -1)
	runner.check(str(corner.type) == "corner" and int(corner.team) == 0, "a keeper's parry over the right goal line should award the attacking team a corner")
	runner.check(str(goal_kick.type) == "goal_kick" and int(goal_kick.team) == 1, "an attacking team's missed shot over the right goal line should award a goal kick")
