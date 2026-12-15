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
		var foul := Laws.resolve_foul(players, 9, rng)
		if not foul.is_empty():
			found = true
			runner.check(str(foul.card) in ["none", "yellow", "red"], "foul card outcome must be valid")
			runner.check(int(foul.team) == 0, "free kick should go to fouled player's team")
			break
	runner.check(found, "a close challenge should produce a foul across seeded trials")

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
			var x := 55.0 if team == 0 else 60.0
			if team == 0 and shirt == 0:
				x = 50.0
			if team == 0 and shirt == 1:
				x = 58.0
			if team == 0 and shirt == 2:
				x = 66.0
			if team == 1 and shirt == 1:
				x = 70.0
			players.append({"team": team, "shirt": shirt + 1, "position": Vector2(x, 34.0), "velocity": Vector2.ZERO, "pace": 70, "passing": 80})
	var ball_position := Vector2(55.0, 34.0)
	runner.check(Possession.is_offside_at_pass(players, 0, 2, ball_position), "receiver beyond ball and second-last opponent should be offside")
	runner.check(not Possession.is_offside_at_pass(players, 0, 1, ball_position), "receiver behind the offside line should remain eligible")
	var pass_choice := Possession.select_pass(players, 0)
	runner.check(not pass_choice.is_empty() and int(pass_choice.receiver_index) != 2, "pass selection must not target an offside teammate")

func test_restart_stages_the_restart_taker_at_the_ball() -> void:
	var players := _restart_test_players()
	var restart := {"type": "throw_in", "team": 0, "position": Vector2(40.0, 0.5)}
	var staged := MatchLaws.stage_restart(players, restart)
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
	var players := _restart_test_players()
	players[0].position = Vector2(4.0, 34.0)
	players[1].position = Vector2(5.0, 34.0)
	var staged := MatchLaws.stage_restart(players, {"type": "goal_kick", "team": 0, "position": Vector2(5.5, 34.0)})
	runner.check(Vector2(staged[0].position).distance_to(Vector2(5.5, 34.0)) < 0.01, "goalkeeper should take a goal kick")
	runner.check(Vector2(staged[1].position).distance_to(Vector2(5.5, 34.0)) > 0.1, "outfield players should not replace the goalkeeper as goal-kick taker")
