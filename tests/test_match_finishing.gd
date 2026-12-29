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
	for seed_value in range(1, 1001):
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

func test_close_defender_can_tackle_and_create_loose_ball() -> void:
	var players := _players()
	players[9].position = Vector2(50.0, 34.0)
	players[20].position = Vector2(50.5, 34.0)
	var found := false
	for seed_value in range(1, 3001):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var result := Finishing.advance(players, {"position": Vector2(50.0, 34.0)}, 0, 9, 2.0, rng)
		if result.event == "tackle":
			found = true
			runner.check(int(result.possession_team) == -1, "tackle should produce a loose ball")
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

func test_euclidean_shot_range_rejects_corner_flag_and_wide_byline() -> void:
	var players := _players()
	# Near right goal line in X (1m away), but 32m from goal center in Euclidean distance.
	players[9].position = Vector2(104.0, 2.0)
	var fired := false
	for seed_value in range(1, 501):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var result := Finishing.advance(players, {"position": players[9].position}, 0, 9, 4.0, rng)
		if str(result.event) in ["goal", "save", "miss"]:
			fired = true
			break
	runner.check(not fired, "attacker at the corner flag must be outside Euclidean shot range")

func test_goal_aperture_angle_quality_favours_central_close_positions() -> void:
	var close_central := Finishing.shot_angle_quality(Vector2(99.0, 34.0), 105.0)
	var penalty_spot := Finishing.shot_angle_quality(Vector2(94.0, 34.0), 105.0)
	var tight_wide := Finishing.shot_angle_quality(Vector2(102.0, 18.0), 105.0)
	var corner_flag := Finishing.shot_angle_quality(Vector2(104.0, 2.0), 105.0)
	runner.check(close_central > penalty_spot, "six-yard box central shot should have wider goal angle than penalty spot")
	runner.check(penalty_spot > tight_wide, "central penalty spot should have wider goal angle than tight wide angle")
	runner.check(tight_wide > corner_flag and corner_flag <= 0.05, "corner flag should have near-zero goal aperture")

func test_keeper_save_reach_reflects_position_relative_to_shot_line() -> void:
	var keeper := {"positioning": 75, "stamina": 100, "stamina_current": 100}
	var centered := Finishing.keeper_save_reach(Vector2(102.0, 34.0), Vector2(90.0, 34.0), Vector2(105.0, 34.5), keeper)
	var stranded := Finishing.keeper_save_reach(Vector2(102.0, 10.0), Vector2(90.0, 34.0), Vector2(105.0, 34.5), keeper)
	runner.check(centered > stranded, "keeper on the shot line must have much greater reach than a stranded keeper")
	runner.check(stranded <= 0.25, "keeper far outside the goal frame must not retain inflated reach")

func test_shot_blocker_deflects_shots_in_the_corridor() -> void:
	var players := _players()
	players[9].position = Vector2(88.0, 34.0)
	players[11].position = Vector2(102.0, 34.0)
	# Place a defender directly across the central shot line in front of the shooter.
	players[12].position = Vector2(93.0, 34.0)
	var blocked_count := 0
	for seed_value in range(1, 5001):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var result := Finishing.advance(players, {"position": players[9].position}, 0, 9, 2.0, rng)
		if bool(result.event_data.get("blocked", false)):
			blocked_count += 1
			runner.check(str(result.event) == "miss", "blocked shot should emit a miss event for consistent shot counting")
			runner.check(int(result.ball.get("last_touch_team", -1)) == 1, "blocked shot must attribute last touch to the defending team")
			runner.check(int(result.goals[0]) == 0, "blocked shot must never award a goal")
			break
	runner.check(blocked_count > 0, "defender standing directly on the shot corridor should block shots")

func test_saved_shots_cover_catch_parry_wide_and_rebound_outcomes() -> void:
	var players := _players()
	players[9].position = Vector2(89.0, 34.0)
	players[11].position = Vector2(102.5, 34.0)
	players[11].keeping = 90
	players[11].composure = 85
	players[11].first_touch = 80
	players[11].positioning = 90
	var saw_caught := false
	var saw_parried_wide := false
	var saw_rebound := false
	for seed_value in range(1, 40001):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var ball := {"position": players[9].position, "last_touch_team": 0, "in_play": true}
		var result := Finishing.advance(players, ball, 0, 9, 2.0, rng)
		if str(result.event) != "save":
			continue
		var outcome := str(result.event_data.get("save_outcome", ""))
		if outcome == "caught":
			saw_caught = true
			runner.check(int(result.possession_team) == 1 and int(result.possession_player) == 0, "caught save must award possession to the goalkeeper")
			runner.check(not result.ball.has("last_touch_team"), "caught save must clear stale last_touch_team")
			runner.check(bool(result.ball.in_play), "caught save must keep ball in play")
		elif outcome == "parried_wide":
			saw_parried_wide = true
			runner.check(int(result.ball.get("last_touch_team", -1)) == 1, "parried wide save must set defending team as last touch for corner resolution")
			runner.check(Vector2(result.ball.position).x > 105.0, "parried wide save must cross the goal line")
		elif outcome == "rebound":
			saw_rebound = true
			runner.check(int(result.possession_team) == -1, "rebound save must leave the ball loose")
			runner.check(Vector2(result.ball.velocity).length() > 1.0, "rebound save must push the ball away with nonzero velocity")
			runner.check(int(result.ball.get("last_touch_team", -1)) == 1, "rebound save must set defending team as last touch")
		if saw_caught and saw_parried_wide and saw_rebound:
			break
	runner.check(saw_caught, "goalkeeper should cleanly catch some saved shots")
	runner.check(saw_parried_wide, "goalkeeper should parry some saved shots wide for corners")
	runner.check(saw_rebound, "goalkeeper should produce controlled rebounds away from goal")

func test_shot_diagnostics_and_goal_accounting_stay_consistent() -> void:
	var sim := MatchSim.new(MatchSetup.build([], 2027), 2027)
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	var goal_events := 0
	var pending_penalty := false
	for _i in 3000:
		var state: Dictionary = sim.step()
		for ev in state.get("events_this_tick", []):
			var ev_type := str(ev.get("type", ""))
			if ev_type == "penalty":
				pending_penalty = true
			elif ev_type == "goal":
				goal_events += 1
				pending_penalty = false
			elif ev_type in ["save", "miss"]:
				if not pending_penalty:
					runner.check(ev.has("shot_distance") and ev.has("shot_angle_quality") and ev.has("shot_outcome") and ev.has("shot_target_y"), "open-play shot events must record complete shot diagnostics")
				pending_penalty = false
	var result: Dictionary = sim.result()
	var score_total := int(result.home_goals) + int(result.away_goals)
	runner.check(goal_events == score_total, "goal event count must match final score total")
	runner.check(score_total == result.goal_scorers.size(), "goal scorer records must match final score total")

func test_on_target_non_goal_always_resolves_as_goalkeeper_save() -> void:
	var players := _players()
	players[9].position = Vector2(89.0, 34.0)
	players[9].shooting = 60
	players[9].composure = 50
	players[11].position = Vector2(102.0, 34.0)
	# Weak keeper rating previously caused frequent on-target non-goal fallthrough into miss/goal kick.
	players[11].keeping = 15
	players[11].positioning = 40
	var on_target_non_goals := 0
	var off_target_misses := 0
	for seed_value in range(1, 30001):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var ball := {"position": players[9].position, "in_play": true}
		var result := Finishing.advance(players, ball, 0, 9, 2.0, rng)
		var ev := str(result.event)
		if ev not in ["goal", "save", "miss"]:
			continue
		if bool(result.event_data.get("blocked", false)):
			continue
		var on_target := bool(result.event_data.get("on_target", false))
		if on_target and ev != "goal":
			on_target_non_goals += 1
			runner.check(ev == "save", "on-target non-goal must resolve as a goalkeeper save, never a miss")
			var save_outcome := str(result.event_data.get("save_outcome", ""))
			runner.check(save_outcome in ["caught", "parried_wide", "rebound"], "on-target non-goal must record a catch, parry_wide, or rebound outcome")
			if save_outcome != "caught":
				runner.check(int(result.ball.get("last_touch_team", -1)) == 1, "non-caught on-target save must attribute last touch to the defending team")
		elif not on_target:
			off_target_misses += 1
			runner.check(ev == "miss", "off-target shot must resolve as a miss")
			runner.check(str(result.event_data.get("shot_outcome", "")) == "miss", "off-target shot must record shot_outcome=miss")
			runner.check(int(result.ball.get("last_touch_team", -1)) == 0, "off-target shot must attribute last touch to the attacking team")
		if on_target_non_goals >= 20 and off_target_misses >= 5:
			break
	runner.check(on_target_non_goals >= 10, "seeded trials should produce multiple on-target non-goal shots")
	runner.check(off_target_misses >= 1, "seeded trials should produce at least one genuinely off-target miss")

func test_on_target_goal_chance_is_conditional_and_team_symmetric() -> void:
	var shooter := {"shooting": 70, "composure": 70, "stamina": 100, "stamina_current": 100}
	var keeper := {"keeping": 70, "positioning": 70, "stamina": 100, "stamina_current": 100}
	var home_pos := Vector2(92.0, 31.0)
	var away_pos := Vector2(105.0 - 92.0, 31.0)
	var home_angle := Finishing.shot_angle_quality(home_pos, 105.0)
	var away_angle := Finishing.shot_angle_quality(away_pos, 0.0)
	runner.check(is_equal_approx(home_angle, away_angle), "shot angle quality must be symmetric for both teams")
	var home_reach := Finishing.keeper_save_reach(Vector2(102.0, 33.5), home_pos, Vector2(105.0, 33.0), keeper)
	var away_reach := Finishing.keeper_save_reach(Vector2(3.0, 33.5), away_pos, Vector2(0.0, 33.0), keeper)
	runner.check(is_equal_approx(home_reach, away_reach), "keeper save reach must be symmetric for both teams")
	var home_prob := Finishing.on_target_goal_chance(shooter, keeper, home_angle, 0.65, home_reach)
	var away_prob := Finishing.on_target_goal_chance(shooter, keeper, away_angle, 0.65, away_reach)
	runner.check(is_equal_approx(home_prob, away_prob), "conditional on-target goal probability must be symmetric for both teams")
	var stranded_reach := Finishing.keeper_save_reach(Vector2(102.0, 12.0), home_pos, Vector2(105.0, 33.0), keeper)
	var stranded_prob := Finishing.on_target_goal_chance(shooter, keeper, home_angle, 0.65, stranded_reach)
	runner.check(stranded_prob > home_prob, "conditional on-target probability must rise when the goalkeeper is stranded out of position")

func test_dead_ball_cannot_trigger_shot_or_duplicate_goal() -> void:
	var players := _players()
	players[9].position = Vector2(98.0, 34.0)
	players[11].position = Vector2(103.0, 34.0)
	var scored := false
	for seed_value in range(1, 1001):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var dead_ball := {"position": players[9].position, "in_play": false}
		var result := Finishing.advance(players, dead_ball, 0, 9, 3.0, rng)
		if str(result.event) in ["goal", "save", "miss"] or int(result.goals[0]) != 0:
			scored = true
			break
	runner.check(not scored, "an out-of-play ball must never trigger a shot or duplicate goal")

func test_on_target_goal_chance_responds_to_shooter_and_keeper_attributes() -> void:
	var avg_shooter := {"shooting": 55, "composure": 55, "stamina": 100, "stamina_current": 100}
	var elite_shooter := {"shooting": 90, "composure": 90, "stamina": 100, "stamina_current": 100}
	var avg_keeper := {"keeping": 55, "stamina": 100, "stamina_current": 100}
	var elite_keeper := {"keeping": 90, "stamina": 100, "stamina_current": 100}
	var baseline := Finishing.on_target_goal_chance(avg_shooter, avg_keeper, 0.75, 0.70, 0.85)
	var better_shooter := Finishing.on_target_goal_chance(elite_shooter, avg_keeper, 0.75, 0.70, 0.85)
	var better_keeper := Finishing.on_target_goal_chance(avg_shooter, elite_keeper, 0.75, 0.70, 0.85)
	runner.check(better_shooter > baseline, "higher shooting and composure must raise on-target goal chance")
	runner.check(better_keeper < baseline, "higher keeping must lower on-target goal chance")
