extends RefCounted
const Finishing := preload("res://scripts/match/finishing.gd")
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
var runner

func _players() -> Array:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			players.append({"team": team, "shirt": shirt + 1, "position": Vector2(82.0 if team == 0 else 20.0, 34.0 + float(shirt - 5) * 2.0), "shooting": 80, "defending": 65, "keeping": 70, "is_goalkeeper": shirt == 0})
	return players

func test_no_shot_from_outside_range() -> void:
	var players := _players()
	players[9].position = Vector2(40.0, 34.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var result := Finishing.advance(players, {"position": players[9].position}, 0, 9, 4.0, rng)
	runner.check(str(result.event) == "", "no shot should be attempted outside credible range")

func test_shot_outcome_and_keeper_influence() -> void:
	var players := _players()
	players[9].position = Vector2(88.0, 34.0)
	players[11].position = Vector2(101.0, 34.0)
	var found := false
	for seed_value in range(1, 100):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var result := Finishing.advance(players, {"position": players[9].position}, 0, 9, 2.0, rng)
		if str(result.event) in ["goal", "save", "miss"]:
			found = true
			if result.event == "goal":
				runner.check(int(result.goals[0]) == 1, "goals must update the attacking team's score")
			else:
				runner.check(bool(result.ball.in_play), "saves and misses must leave a live rebound")
			break
	runner.check(found, "an eligible attacker should eventually take a shot across seeded trials")

func test_saved_or_missed_shot_has_rebound_cooldown() -> void:
	var players := _players()
	players[9].position = Vector2(88.0, 34.0)
	players[11].position = Vector2(101.0, 34.0)
	var found := false
	for seed_value in range(1, 100):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var first := Finishing.advance(players, {"position": players[9].position}, 0, 9, 2.0, rng)
		if str(first.event) not in ["save", "miss"]:
			continue
		found = true
		var second := Finishing.advance(players, first.ball, 0, 9, 8.0, rng)
		runner.check(str(second.event) == "", "a rebound cooldown must prevent an immediate repeat shot")
		runner.check(float(second.ball.get("shot_cooldown", 0.0)) > 0.0, "the rebound cooldown must persist across simulation ticks")
		break
	runner.check(found, "a saved or missed shot should be available across deterministic seeds")

func test_close_defender_can_tackle_and_win_possession() -> void:
	var players := _players()
	players[9].position = Vector2(50.0, 34.0)
	players[20].position = Vector2(50.5, 34.0)
	var found := false
	for seed_value in range(1, 100):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var result := Finishing.advance(players, {"position": Vector2(50.0, 34.0)}, 0, 9, 2.0, rng)
		if result.event == "tackle":
			found = true
			runner.check(int(result.possession_team) == 1, "a clean tackle should transfer possession to the defending team")
			runner.check(int(result.possession_player) == 9, "the tackling player should become the carrier")
			runner.check(Vector2(result.ball.position).distance_to(Vector2(players[20].position)) < 0.001, "the ball should be at the tackler's feet")
			break
	runner.check(found, "a close defender should win a tackle across seeded trials")

func test_finishing_is_seed_deterministic() -> void:
	var players := _players()
	players[9].position = Vector2(88.0, 34.0)
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 12345
	b.seed = 12345
	runner.check(Finishing.advance(players, {"position": players[9].position}, 0, 9, 2.0, a) == Finishing.advance(players, {"position": players[9].position}, 0, 9, 2.0, b), "equal seeds must produce equal shot outcomes")

func test_simulation_exposes_score_and_events() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 402), 402)
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 1800:
		sim.step()
	var state: Dictionary = sim.snapshot()
	runner.check(state.has("goals") and state.has("last_event") and state.has("goal_scorers"), "snapshot must expose goals, latest event and scorer records")
	runner.check(sim.result().has("home_goals") and sim.result().has("away_goals") and sim.result().has("goal_scorers"), "result must expose both scores and scorer records")
