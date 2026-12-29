extends RefCounted
## Headless tests for Temporary Exhibition Match Mode and shared UI theme helpers.
const Exhibition := preload("res://scripts/exhibition.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
const Career := preload("res://scripts/career.gd")
var runner

func test_exhibition_loads_real_database_and_all_featured_clubs() -> void:
	var ex := Exhibition.new()
	ex.load_database()
	runner.check(ex.clubs().size() >= 400, "should load real EA FC 26 clubs across leagues")
	runner.check(ex.leagues().size() >= 20, "should load at least 20 leagues")
	var missing := ex.missing_featured_clubs()
	runner.check(missing.is_empty(), "all 12 featured major clubs must exist in the database, missing: %s" % str(missing))
	runner.check(ex.featured_clubs().size() == 12, "featured_clubs should return 12 clubs")

func test_exhibition_filter_and_squad_summary_use_real_players() -> void:
	var ex := Exhibition.new()
	var liverpool := ex.filter_clubs("", "Liverpool")
	runner.check(not liverpool.is_empty(), "search should find Liverpool")
	var summary := Exhibition.squad_summary(liverpool[0])
	runner.check(int(summary.count) >= 11, "club should have a playable squad")
	runner.check(int(summary.top_players.size()) == 5, "squad summary should include top 5 players")
	runner.check(int(summary.counts.GK) >= 1, "club squad summary should include goalkeepers")

func test_exhibition_build_live_match_is_deterministic_and_isolated() -> void:
	var ex := Exhibition.new()
	var featured := ex.featured_clubs()
	var home: Dictionary = featured[0]
	var away: Dictionary = featured[1]
	var live_a := Exhibition.build_live_match(home, away, 4242, {"home_formation": "4-4-2", "away_formation": "3-5-2"})
	var live_b := Exhibition.build_live_match(home, away, 4242, {"home_formation": "4-4-2", "away_formation": "3-5-2"})
	runner.check(bool(live_a.get("exhibition", false)), "live match must be marked as exhibition")
	runner.check(int(live_a.seed) == 4242, "exhibition seed must be preserved")
	runner.check(live_a.teams[0].names.size() == 11 and live_a.teams[1].names.size() == 11, "both sides must have 11 starters")
	runner.check(live_a == live_b, "identical inputs and seed must produce identical live match setup")
	# Verify no career save file is created by building/running an exhibition match.
	var save_path := Career.path(98)
	var existed_before := FileAccess.file_exists(save_path)
	var sim := MatchSim.new({"teams": live_a.teams}, int(live_a.seed))
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	for _i in 600:
		sim.step(false)
	var stats := Exhibition.finalize_stats(Exhibition.empty_stats(live_a), sim.snapshot(), sim.result())
	runner.check(int(stats.seed) == 4242, "finalized dashboard stats must preserve seed")
	runner.check(int(stats.home_goals) == int(sim.result().home_goals) and int(stats.away_goals) == int(sim.result().away_goals), "dashboard goals must match MatchSim result")
	runner.check(FileAccess.file_exists(save_path) == existed_before, "exhibition match must not touch career save files")

func test_ui_theme_helpers_are_deterministic_and_safe() -> void:
	runner.check(UITheme.club_initials("Liverpool", "LIV") == "LIV", "badge_text should drive initials")
	runner.check(UITheme.club_initials("Real Madrid", "") == "MAD", "longest word fallback should be deterministic")
	runner.check(UITheme.club_color("Arsenal") == UITheme.club_color("Arsenal"), "club color hash must be deterministic")
	runner.check(UITheme.build_theme() != null, "build_theme must construct a valid Godot Theme without optional font files")
