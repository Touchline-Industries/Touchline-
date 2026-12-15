extends SceneTree
## Standalone deterministic match-statistics benchmark.
## Run: godot --headless --script res://tests/run_match_benchmark.gd
## This is deliberately separate from the fast unit-test suite.
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
const MATCH_TICKS_PER_HALF := 27000
const MATCH_COUNT := 10

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var aggregate := {
		"matches": 0, "goals": 0, "shots": 0, "tackles": 0, "challenges": 0,
		"passes": 0, "completed_passes": 0, "interceptions": 0,
		"fouls": 0, "cards": 0, "home_possession_seconds": 0.0,
		"away_possession_seconds": 0.0, "attacking_third_seconds": 0.0,
		"box_possession_seconds": 0.0, "final_third_entries": 0,
		"home_goals": 0, "away_goals": 0
	}
	for seed_value in range(1, MATCH_COUNT + 1):
		var sim := MatchSim.new(MatchSetup.build([], seed_value), seed_value)
		sim.queue_command({"type": "set_phase", "phase": "first_half"})
		var match_stats := {
			"shots": 0, "tackles": 0, "passes": 0, "completed_passes": 0, "interceptions": 0,
			"home_possession_seconds": 0.0, "away_possession_seconds": 0.0,
			"attacking_third_seconds": 0.0, "box_possession_seconds": 0.0, "final_third_entries": 0,
			"previous_event": "", "previous_pass_team": -1, "previous_ball_x": -1.0, "previous_controlled_team": -1
		}
		for _tick in MATCH_TICKS_PER_HALF:
			var state: Dictionary = sim.step()
			_record_tick(state, match_stats)
		sim.queue_command({"type": "set_phase", "phase": "half_time"})
		sim.step()
		sim.step() # Applies halftime recovery and enters the second half.
		for _tick in MATCH_TICKS_PER_HALF:
			var state: Dictionary = sim.step()
			_record_tick(state, match_stats)
		var result: Dictionary = sim.result()
		var final_state: Dictionary = sim.snapshot()
		var home_goals := int(result.home_goals)
		var away_goals := int(result.away_goals)
		var goals := home_goals + away_goals
		var fouls := int(final_state.fouls.get(0, 0)) + int(final_state.fouls.get(1, 0))
		var cards: int = final_state.cards.size()
		var challenges: int = int(final_state.get("challenges", 0))
		var row := {
			"seed": seed_value, "score": "%d-%d" % [home_goals, away_goals],
			"goals": goals, "shots": match_stats.shots,
			"tackles": match_stats.tackles, "challenges": challenges, "passes": match_stats.passes,
			"completed_passes": match_stats.completed_passes, "interceptions": match_stats.interceptions,
			"attacking_third_seconds": snappedf(match_stats.attacking_third_seconds, 0.1),
			"box_possession_seconds": snappedf(match_stats.box_possession_seconds, 0.1),
			"final_third_entries": match_stats.final_third_entries,
			"fouls": fouls, "cards": cards,
			"home_possession_pct": _percentage(match_stats.home_possession_seconds, match_stats.home_possession_seconds + match_stats.away_possession_seconds),
			"away_possession_pct": _percentage(match_stats.away_possession_seconds, match_stats.home_possession_seconds + match_stats.away_possession_seconds)
		}
		print("MATCH " + JSON.stringify(row))
		aggregate.matches += 1
		aggregate.goals += goals
		aggregate.shots += match_stats.shots
		aggregate.tackles += match_stats.tackles
		aggregate.challenges += challenges
		aggregate["passes"] = int(aggregate.get("passes", 0)) + int(match_stats.passes)
		aggregate["completed_passes"] = int(aggregate.get("completed_passes", 0)) + int(match_stats.completed_passes)
		aggregate["interceptions"] = int(aggregate.get("interceptions", 0)) + int(match_stats.interceptions)
		aggregate.fouls += fouls
		aggregate.cards += cards
		aggregate.home_goals += home_goals
		aggregate.away_goals += away_goals
		aggregate.home_possession_seconds += match_stats.home_possession_seconds
		aggregate.away_possession_seconds += match_stats.away_possession_seconds
		aggregate.attacking_third_seconds += match_stats.attacking_third_seconds
		aggregate.box_possession_seconds += match_stats.box_possession_seconds
		aggregate.final_third_entries += match_stats.final_third_entries
	var matches := float(aggregate.matches)
	var summary := {
		"matches": aggregate.matches,
		"average_goals_per_match": float(aggregate.goals) / matches,
		"average_shots_per_match": float(aggregate.shots) / matches,
		"average_tackles_per_match": float(aggregate.tackles) / matches,
		"average_challenges_per_match": float(aggregate.challenges) / matches,
		"average_passes_per_match": float(aggregate.get("passes", 0)) / matches,
		"average_completed_passes_per_match": float(aggregate.get("completed_passes", 0)) / matches,
		"average_interceptions_per_match": float(aggregate.get("interceptions", 0)) / matches,
		"average_attacking_third_seconds_per_match": float(aggregate.attacking_third_seconds) / matches,
		"average_box_possession_seconds_per_match": float(aggregate.box_possession_seconds) / matches,
		"average_final_third_entries_per_match": float(aggregate.final_third_entries) / matches,
		"average_fouls_per_match": float(aggregate.fouls) / matches,
		"average_cards_per_match": float(aggregate.cards) / matches,
		"home_goals": aggregate.home_goals, "away_goals": aggregate.away_goals,
		"home_possession_pct": _percentage(aggregate.home_possession_seconds, aggregate.home_possession_seconds + aggregate.away_possession_seconds),
		"away_possession_pct": _percentage(aggregate.away_possession_seconds, aggregate.home_possession_seconds + aggregate.away_possession_seconds)
	}
	print("BENCHMARK_SUMMARY " + JSON.stringify(summary))
	quit(0)

func _record_tick(state: Dictionary, stats: Dictionary) -> void:
	var event := str(state.get("last_event", ""))
	# Some restart states preserve last_event for multiple ticks. Count the
	# transition into an event once, not once per snapshot that displays it.
	if event != str(stats.previous_event):
		if event in ["goal", "save", "miss"]:
			stats.shots += 1
		elif event == "tackle":
			stats.tackles += 1
	stats.previous_event = event
	# A pass is still controlled possession while the ball is travelling.
	var possession_team := int(state.get("possession_team", -1))
	var ball: Dictionary = state.get("ball", {})
	var current_pass_team := int(ball.get("pass", {}).get("team", -1)) if ball.has("pass") else -1
	if current_pass_team >= 0 and int(stats.previous_pass_team) < 0:
		stats.passes += 1
	if current_pass_team < 0 and int(stats.previous_pass_team) >= 0:
		if possession_team == int(stats.previous_pass_team):
			stats.completed_passes += 1
		elif possession_team >= 0:
			stats.interceptions += 1
	stats.previous_pass_team = current_pass_team
	if current_pass_team >= 0:
		possession_team = current_pass_team
	if possession_team == 0:
		stats.home_possession_seconds += 0.1
	elif possession_team == 1:
		stats.away_possession_seconds += 0.1
	var ball_position: Vector2 = ball.get("position", Vector2(52.5, 34.0))
	if possession_team >= 0:
		var attacking_distance := ball_position.x if possession_team == 0 else 105.0 - ball_position.x
		if attacking_distance >= 70.0:
			stats.attacking_third_seconds += 0.1
			if int(stats.previous_controlled_team) == possession_team and float(stats.previous_ball_x) >= 0.0:
				var previous_distance := float(stats.previous_ball_x) if possession_team == 0 else 105.0 - float(stats.previous_ball_x)
				if previous_distance < 70.0:
					stats.final_third_entries += 1
		if attacking_distance >= 88.0 and ball_position.y >= 13.84 and ball_position.y <= 54.16:
			stats.box_possession_seconds += 0.1
	stats.previous_ball_x = ball_position.x
	stats.previous_controlled_team = possession_team

func _percentage(part: float, whole: float) -> float:
	return snappedf(part / whole * 100.0, 0.1) if whole > 0.0 else 0.0
