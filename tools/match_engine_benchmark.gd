extends SceneTree
## Repeatable full-match benchmark. Run with:
## godot --headless --script res://tools/match_engine_benchmark.gd
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
## The simulation clock is 90 in-game minutes; this is not 90 minutes of wall time.
## Real-football event rates are descriptive context only, never targets.
const MATCH_SECONDS := 90.0 * 60.0
const STEP_SECONDS := 0.1
const SEEDS := [
	1103, 2207, 3301, 4409, 5519, 6619, 7723, 8831, 9941, 11003,
	12107, 13217, 14327, 15437, 16547, 17657, 18767, 19877, 20987, 22097,
	23207, 24317, 25427, 26537, 27647, 28757, 29867, 30977, 32087, 33197
]
const METRICS := [
	"goals", "score_total", "goal_scorers", "team_0_goals", "team_1_goals", "shots", "shots_on_target", "shots_off_target", "shots_blocked", "keeper_catches", "keeper_parries_wide", "keeper_rebounds", "passes_attempted", "passes_completed",
	"passes_lost_to_opponent", "passes_uncontrolled", "passes_pressure_triggered", "passes_tempo_triggered", "pass_distance_total", "pass_pressure_distance_total", "pass_pressure_under_1m", "pass_pressure_under_1_5m", "pass_pressure_under_2_25m", "tackles", "clean_tackle_recoveries", "loose_ball_tackles", "attacker_retained_tackles", "missed_tackles", "fouls", "corners",
	"penalties_awarded", "penalty_attempts", "penalty_goals",
	"possession_seconds", "shot_distance_total", "shot_goal_chance_total", "shot_angle_quality_total", "shot_distance_quality_total"
]

func _init() -> void:
	var matches: Array = []
	for seed_value in SEEDS:
		matches.append(_run_match(int(seed_value)))
	for match_row in matches:
		if int(match_row.goals) != int(match_row.score_total) or int(match_row.score_total) != int(match_row.goal_scorers):
			push_error("Goal accounting mismatch for seed %d: events=%d score=%d scorers=%d" % [int(match_row.seed), int(match_row.goals), int(match_row.score_total), int(match_row.goal_scorers)])
			quit(1)
			return
		var classified_shots := int(match_row.shots_on_target) + int(match_row.shots_off_target) + int(match_row.shots_blocked)
		if classified_shots != int(match_row.shots):
			push_error("Shot outcome accounting mismatch for seed %d: attempts=%d classified=%d" % [int(match_row.seed), int(match_row.shots), classified_shots])
			quit(1)
			return
	var aggregate := {}
	for metric in METRICS:
		var total := 0.0
		for match_row in matches:
			total += float(match_row.get(metric, 0.0))
		aggregate[metric] = total / float(matches.size())
	var report := {
			"schema_version": 1,
			"benchmark": "touchline_gameplay_realism_regression",
		"benchmark_contract": {
			"purpose": "Detect gameplay pathologies and regressions across deterministic full-match seeds.",
			"real_world_statistics": "Descriptive context only. No real-match per-90 totals, rates, or distributions are pass/fail thresholds or tuning targets.",
			"primary_checks": ["goal event/score/scorer consistency", "shot outcome classification", "believable decision paths inspected through event diagnostics"],
			"interpretation": "Raw counts are diagnostics for Touchline's own simulation clock and gameplay. Do not compare them directly with 90-minute professional-match totals."
		},
			"simulation_version": ProjectSettings.get_setting("application/config/version", "unknown"),
			"match_count": matches.size(),
			"simulation_clock_minutes": 90,
			"wall_clock_duration_seconds": "Not a fixed gameplay duration; depends on the CI runner.",
			"seeds": SEEDS,
			"methodology": {
			"tick_seconds": STEP_SECONDS,
			"ticks_per_match": int(MATCH_SECONDS / STEP_SECONDS),
			"counts_are_both_teams_combined": true,
			"pass_attempts": "Counted when a pass flight begins.",
			"pass_completions": "Counted when a pass flight ends with the original team in possession.",
			"passes_lost_to_opponent": "Pass flights ending with the opponent in possession; not equivalent to official interceptions.",
			"passes_uncontrolled": "Pass flights ending without either team immediately controlling the ball.",
			"pass_decision_reasons": "Pressure-triggered versus normal tempo-triggered pass decisions; diagnostic only.",
			"shots": "Counted from every discrete shot event emitted during each simulation tick; outcome categories come from shot diagnostics.",
			"real_world_comparison": "None. StatsBomb data is a descriptive reference only and is not used to set gameplay targets or pass/fail thresholds.",
			"goal_validation": "Sequenced goal events, score total and scorer records must agree for every match.",
			"possession": "Tick-based team possession; loose-ball and pass-flight ticks are unassigned."
		},
		"mean_per_match": aggregate,
		"mean_per_pass": {
			"distance_m": aggregate.pass_distance_total / maxf(1.0, aggregate.passes_attempted),
			"mean_nearest_defender_distance_m": aggregate.pass_pressure_distance_total / maxf(1.0, aggregate.passes_attempted),
			"nearest_defender_under_1m_pct": 100.0 * aggregate.pass_pressure_under_1m / maxf(1.0, aggregate.passes_attempted),
			"nearest_defender_under_1_5m_pct": 100.0 * aggregate.pass_pressure_under_1_5m / maxf(1.0, aggregate.passes_attempted),
			"nearest_defender_under_2_25m_pct": 100.0 * aggregate.pass_pressure_under_2_25m / maxf(1.0, aggregate.passes_attempted),
			"pressure_triggered_pct": 100.0 * aggregate.passes_pressure_triggered / maxf(1.0, aggregate.passes_attempted),
			"tempo_triggered_pct": 100.0 * aggregate.passes_tempo_triggered / maxf(1.0, aggregate.passes_attempted)
		},
		"mean_per_shot": {
			"distance_from_goal_m": aggregate.shot_distance_total / maxf(1.0, aggregate.shots),
			"goal_probability": aggregate.shot_goal_chance_total / maxf(1.0, aggregate.shots),
			"angle_quality": aggregate.shot_angle_quality_total / maxf(1.0, aggregate.shots),
			"distance_quality": aggregate.shot_distance_quality_total / maxf(1.0, aggregate.shots)
		},
		"matches": matches
	}
	var output_path := "res://artifacts/touchline_match_benchmark.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write benchmark report: " + output_path)
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("BENCHMARK_JSON=" + JSON.stringify(report))
	print("BENCHMARK_FILE=" + ProjectSettings.globalize_path(output_path))
	quit(0)

func _run_match(seed_value: int) -> Dictionary:
	var setup := MatchSetup.build([], seed_value)
	var simulation := MatchSim.new(setup, seed_value)
	var row := {
		"seed": seed_value,
		"goals": 0,
		"shots": 0,
		"shots_on_target": 0,
		"shots_off_target": 0,
		"shots_blocked": 0,
		"keeper_catches": 0,
		"keeper_parries_wide": 0,
		"keeper_rebounds": 0,
		"passes_attempted": 0,
		"passes_completed": 0,
		"passes_lost_to_opponent": 0,
		"passes_uncontrolled": 0,
		"passes_pressure_triggered": 0,
		"passes_tempo_triggered": 0,
		"pass_distance_total": 0.0,
		"pass_pressure_distance_total": 0.0,
		"pass_pressure_under_1m": 0,
		"pass_pressure_under_1_5m": 0,
		"pass_pressure_under_2_25m": 0,
		"tackles": 0,
		"clean_tackle_recoveries": 0,
		"loose_ball_tackles": 0,
		"attacker_retained_tackles": 0,
		"missed_tackles": 0,
		"fouls": 0,
		"corners": 0,
		"penalties_awarded": 0,
		"penalty_attempts": 0,
		"penalty_goals": 0,
		"pending_penalty": false,
		"score_total": 0,
		"goal_scorers": 0,
		"possession_seconds": 0.0,
		"team_0_goals": 0,
		"team_1_goals": 0,
		"shot_distance_total": 0.0,
		"shot_goal_chance_total": 0.0,
		"shot_angle_quality_total": 0.0,
		"shot_distance_quality_total": 0.0
	}
	simulation.queue_command({"type": "set_phase", "phase": "first_half"})
	var previous: Dictionary = simulation.snapshot()
	var first_half_ticks := int(45.0 * 60.0 / STEP_SECONDS)
	for tick in first_half_ticks:
		simulation.step()
		var current: Dictionary = simulation.snapshot()
		_accumulate_tick(row, previous, current)
		previous = current
	simulation.queue_command({"type": "set_phase", "phase": "half_time"})
	simulation.step()
	simulation.step() # Applies halftime recovery and switches to second half.
	previous = simulation.snapshot()
	var second_half_ticks := first_half_ticks
	for tick in second_half_ticks:
		simulation.step()
		var current: Dictionary = simulation.snapshot()
		_accumulate_tick(row, previous, current)
		previous = current
	var result: Dictionary = simulation.result()
	row["team_0_goals"] = int(result.get("home_goals", 0))
	row["team_1_goals"] = int(result.get("away_goals", 0))
	row["score_total"] = row["team_0_goals"] + row["team_1_goals"]
	row["goal_scorers"] = result.get("goal_scorers", []).size()
	return row

func _accumulate_tick(row: Dictionary, previous: Dictionary, current: Dictionary) -> void:
	var current_team := int(current.get("possession_team", -1))
	if current_team >= 0:
		row["possession_seconds"] = float(row.possession_seconds) + STEP_SECONDS
	var previous_ball: Dictionary = previous.get("ball", {})
	var current_ball: Dictionary = current.get("ball", {})
	var was_pass := previous_ball.has("pass")
	var is_pass := current_ball.has("pass")
	if not was_pass and is_pass:
		row["passes_attempted"] = int(row.passes_attempted) + 1
		var pass_data: Dictionary = current_ball.get("pass", {})
		var pass_start: Vector2 = pass_data.get("start", current_ball.get("position", Vector2.ZERO))
		var pass_target: Vector2 = pass_data.get("target", pass_start)
		row["pass_distance_total"] = float(row.pass_distance_total) + pass_start.distance_to(pass_target)
		var pressure_distance := float(pass_data.get("decision_pressure_distance", 99.0))
		row["pass_pressure_distance_total"] = float(row.pass_pressure_distance_total) + pressure_distance
		if pressure_distance < 1.0:
			row["pass_pressure_under_1m"] = int(row.pass_pressure_under_1m) + 1
		if pressure_distance < 1.5:
			row["pass_pressure_under_1_5m"] = int(row.pass_pressure_under_1_5m) + 1
		if pressure_distance <= 2.25:
			row["pass_pressure_under_2_25m"] = int(row.pass_pressure_under_2_25m) + 1
		if str(pass_data.get("decision_reason", "")) == "pressure":
			row["passes_pressure_triggered"] = int(row.passes_pressure_triggered) + 1
		else:
			row["passes_tempo_triggered"] = int(row.passes_tempo_triggered) + 1
	if was_pass and not is_pass:
		if current_team >= 0:
			var pass_team := int(previous_ball.pass.get("team", -1))
			if current_team == pass_team:
				row["passes_completed"] = int(row.passes_completed) + 1
			else:
				row["passes_lost_to_opponent"] = int(row.passes_lost_to_opponent) + 1
		else:
			row["passes_uncontrolled"] = int(row.passes_uncontrolled) + 1
	var current_events: Array = current.get("events_this_tick", [])
	for event_record_variant in current_events:
		var event_record: Dictionary = event_record_variant
		var event := str(event_record.get("type", ""))
		if event == "penalty":
			row["penalties_awarded"] = int(row.penalties_awarded) + 1
			row["pending_penalty"] = true
		if event in ["goal", "save", "miss"]:
			row["shots"] = int(row.shots) + 1
			var shot_outcome := str(event_record.get("shot_outcome", event))
			if shot_outcome == "blocked":
				row["shots_blocked"] = int(row.shots_blocked) + 1
			elif shot_outcome == "miss" or not bool(event_record.get("on_target", event == "goal" or event == "save")):
				row["shots_off_target"] = int(row.shots_off_target) + 1
			else:
				row["shots_on_target"] = int(row.shots_on_target) + 1
			match shot_outcome:
				"save_caught":
					row["keeper_catches"] = int(row.keeper_catches) + 1
				"save_parried_wide":
					row["keeper_parries_wide"] = int(row.keeper_parries_wide) + 1
				"save_rebound":
					row["keeper_rebounds"] = int(row.keeper_rebounds) + 1
			row["shot_distance_total"] = float(row.shot_distance_total) + float(event_record.get("shot_distance", 0.0))
			row["shot_goal_chance_total"] = float(row.shot_goal_chance_total) + float(event_record.get("shot_goal_chance", 0.0))
			row["shot_angle_quality_total"] = float(row.shot_angle_quality_total) + float(event_record.get("shot_angle_quality", 0.0))
			row["shot_distance_quality_total"] = float(row.shot_distance_quality_total) + float(event_record.get("shot_distance_quality", 0.0))
			if bool(row.pending_penalty):
				row["penalty_attempts"] = int(row.penalty_attempts) + 1
				if event == "goal":
					row["penalty_goals"] = int(row.penalty_goals) + 1
				row["pending_penalty"] = false
		if event == "goal":
			row["goals"] = int(row.goals) + 1
		if event == "tackle":
			row["tackles"] = int(row.tackles) + 1
			match str(event_record.get("tackle_outcome", "")):
				"clean_recovery":
					row["clean_tackle_recoveries"] = int(row.clean_tackle_recoveries) + 1
				"loose_ball":
					row["loose_ball_tackles"] = int(row.loose_ball_tackles) + 1
				"attacker_retains":
					row["attacker_retained_tackles"] = int(row.attacker_retained_tackles) + 1
				"missed":
					row["missed_tackles"] = int(row.missed_tackles) + 1
		if event == "corner":
			row["corners"] = int(row.corners) + 1
	var previous_fouls: Dictionary = previous.get("fouls", {})
	var current_fouls: Dictionary = current.get("fouls", {})
	for team in [0, 1]:
		var difference := int(current_fouls.get(team, 0)) - int(previous_fouls.get(team, 0))
		if difference > 0:
			row["fouls"] = int(row.fouls) + difference
