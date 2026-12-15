extends RefCounted
## Career rules for the unemployed-start career flow, fixtures, saves and upgrades.
const Career := preload("res://scripts/career.gd")
const TEST_SLOT := 97
var runner

func _new_career() -> Career:
	var c := Career.new()
	c.start(TEST_SLOT, "Test Manager")
	return c

func _hire_first_job(c: Career) -> Dictionary:
	var job: Dictionary = c.data.jobs[0].duplicate(true)
	c.data.application = job
	c.data.call = true
	c.accept_job()
	return job

func _cleanup() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.path(TEST_SLOT)))

func _check_round_robin(count: int) -> void:
	var c := Career.new()
	c.clubs = range(count)
	var rounds := c.season_rounds()
	var met := {}
	for r in rounds:
		var seen := []
		for game in c.fixtures(r):
			runner.check(not game[0] in seen and not game[1] in seen, "%d clubs: a club plays twice in round %d" % [count, r])
			seen.append_array(game)
			met[game] = met.get(game, 0) + 1
	for h in count:
		for a in count:
			if h != a:
				runner.check(met.get([h, a], 0) == 1, "%d clubs: %d v %d at home %d times, expected 1" % [count, h, a, met.get([h, a], 0)])

func test_fixtures_even_league_everyone_meets_home_and_away() -> void:
	_check_round_robin(20)

func test_fixtures_odd_league_everyone_meets_home_and_away() -> void:
	_check_round_robin(9)

func test_new_career_starts_unemployed() -> void:
	var c := _new_career()
	runner.check(c.role() == "Unemployed", "starts as %s" % c.role())
	runner.check(int(c.data.club) == -1, "new career should not start at a club")
	runner.check(c.clubs.is_empty(), "unemployed career should not load a league")
	runner.check(c.data.youth.players.size() == 18, "academy should start with 18 players")
	runner.check(not c.data.jobs.is_empty(), "job centre should offer vacancies")
	_cleanup()

func test_daily_work_is_once_per_day_after_hiring() -> void:
	var c := _new_career()
	_hire_first_job(c)
	runner.check(c.work(), "first daily task attempt refused")
	runner.check(not c.work(), "second daily task attempt allowed")
	c.advance()
	runner.check(c.work(), "daily task did not reset on the next day")
	_cleanup()

func test_application_leads_to_phone_call_two_days_later() -> void:
	var c := _new_career()
	var eligible: Array = c.data.jobs.filter(func(job): return int(job.role) == 0)
	runner.check(not eligible.is_empty(), "job centre did not offer an entry-level job")
	if eligible.is_empty():
		_cleanup()
		return
	var job: Dictionary = eligible[0].duplicate(true)
	c.apply(job)
	runner.check(not c.data.application.is_empty(), "application was not saved")
	c.data.application.chance = 100
	c.advance()
	runner.check(not c.data.call, "call came after one day")
	c.advance()
	runner.check(c.data.call, "no call after two days")
	c.accept_job()
	runner.check(c.role() == "Kit Staff", "role after accepting is %s" % c.role())
	runner.check(int(c.data.club) >= 0 and not c.clubs.is_empty(), "accepted job did not assign a club")
	_cleanup()

func test_save_and_load_round_trip() -> void:
	var c := _new_career()
	c.data.rep = 42
	c.mail("marker message")
	c.save()
	var loaded := Career.new()
	runner.check(loaded.load_slot(TEST_SLOT), "load_slot returned false")
	runner.check(int(loaded.data.rep) == 42, "rep not restored")
	runner.check(loaded.data.inbox[0].ends_with("marker message"), "inbox not restored")
	runner.check(loaded.role() == "Unemployed", "unemployed role not restored")
	_cleanup()

func test_save_without_academy_is_upgraded() -> void:
	var c := _new_career()
	c.data.erase("youth")
	c.data.erase("season")
	c.save()
	var loaded := Career.new()
	runner.check(loaded.load_slot(TEST_SLOT), "old save failed to load")
	runner.check(loaded.data.has("youth") and loaded.data.youth.players.size() == 18, "academy not added to old save")
	runner.check(int(loaded.data.season) == 1, "season not added to old save")
	_cleanup()

func test_full_season_rolls_over() -> void:
	var c := _new_career()
	_hire_first_job(c)
	# This test covers season progression, not the live first-team match path.
	c.data.role = -1
	var rounds := c.season_rounds()
	for i in (rounds + 1) * 7:
		c.advance()
	runner.check(int(c.data.season) == 2, "season is %d after a full season" % c.data.season)
	runner.check(int(c.data.round) == 0, "round not reset")
	_cleanup()

func test_standings_sorted_by_points_then_goal_difference() -> void:
	var c := Career.new()
	c.clubs = range(3)
	c.data = {"table": [{"pts": 3, "gf": 1, "ga": 1}, {"pts": 6, "gf": 1, "ga": 0}, {"pts": 3, "gf": 4, "ga": 1}]}
	runner.check(c.standings() == [1, 2, 0], "standings %s" % [c.standings()])

func test_first_team_fixture_uses_engine_and_defers_standings_until_full_time() -> void:
	var c := _new_career()
	_hire_first_job(c)
	var home := int(c.data.club)
	var away := (home + 1) % c.clubs.size()
	var before_played := int(c.data.table[home].p)
	c._play(home, away)
	runner.check(bool(c.data.live.get("engine_match", false)), "user first-team fixture should be marked for the replacement engine")
	runner.check(bool(c.data.live.get("pending_result", false)), "engine result should remain pending until the match is completed")
	runner.check(int(c.data.table[home].p) == before_played, "standings must not be updated using the old pre-generated score")
	runner.check(c.data.live.teams.size() == 2, "engine fixture should contain both team sheets")
	runner.check(c.data.live.teams[0].attributes.size() == 11, "home team sheet should map player attributes into engine profiles")
	runner.check(c.data.live.teams[0].bench.size() > 0, "first-team sheet should include substitute players")
	runner.check(c.data.live.teams[0].attributes[0].has("composure"), "player sheet should map composure for penalty and finishing decisions")
	var completed := c.complete_live_match(2, 1)
	runner.check(completed, "completed engine result should be accepted")
	runner.check(int(c.data.table[home].p) == before_played + 1, "completed engine result should update the league table")
	runner.check(int(c.data.table[home].w) > 0, "winning engine result should award a league win")
	runner.check(not c.complete_live_match(2, 1), "the same pending result must not be recorded twice")
	_cleanup()

func test_skipped_first_team_fixture_is_resolved_before_advancing() -> void:
	var c := _new_career()
	_hire_first_job(c)
	var home := int(c.data.club)
	var away := (home + 1) % c.clubs.size()
	c._play(home, away)
	runner.check(bool(c.data.live.get("pending_result", false)), "fixture should be pending before advancing")
	c.advance()
	runner.check(c.data.live.is_empty(), "advancing should clear the completed live fixture")
	runner.check(int(c.data.table[home].p) == 1, "skipped engine fixture should still be recorded in the table")
	_cleanup()

func test_youth_coach_fixture_uses_engine_and_updates_academy_table_on_completion() -> void:
	var c := _new_career()
	_hire_first_job(c)
	c.data.role = 1
	var y: Dictionary = c.data.youth
	for i in 11:
		y.xi[i] = y.players[i].name
	var before_played := int(y.table[0].p)
	var before_goal_difference := int(y.table[0].gd)
	c._youth_round()
	runner.check(bool(c.data.live.get("engine_match", false)), "youth coach fixture should use the replacement match engine")
	runner.check(bool(c.data.live.get("youth_match", false)), "youth fixture should be marked for Academy result handoff")
	runner.check(bool(c.data.live.get("pending_result", false)), "youth engine result should remain pending until full time")
	runner.check(c.data.live.teams.size() == 2, "youth engine match should include both sides")
	var user_side := int(c.data.live.user_team)
	runner.check(c.data.live.teams[user_side].attributes.size() == 11, "youth XI should map player attributes into the engine")
	runner.check(c.data.live.teams[user_side].bench.size() > 0, "youth match should include substitute players")
	runner.check(int(y.table[0].p) == before_played, "youth standings must wait for the engine result")
	var home_goals := 2 if user_side == 0 else 1
	var away_goals := 1 if user_side == 0 else 2
	var scorer_name := str(y.xi[0])
	var scorer_before := 0
	for player in y.players:
		if str(player.name) == scorer_name:
			scorer_before = int(player.goals)
	var scorer_event := [{"team": user_side, "shirt": 1, "name": scorer_name, "minute": 12}]
	var substitute_name := str(c.data.live.teams[user_side].bench[0].name)
	var substitute_event := [{"team": user_side, "outgoing_name": scorer_name, "incoming_name": substitute_name, "minute": 60}]
	var substitute_apps_before := 0
	for player in y.players:
		if str(player.name) == substitute_name:
			substitute_apps_before = int(player.apps)
	runner.check(c.complete_live_match(home_goals, away_goals, scorer_event, substitute_event), "completed youth engine result should be accepted")
	var scorer_after := scorer_before
	for player in y.players:
		if str(player.name) == scorer_name:
			scorer_after = int(player.goals)
	runner.check(scorer_after == scorer_before + 1, "Academy goals should credit the actual engine scorer")
	var substitute_apps_after := substitute_apps_before
	for player in y.players:
		if str(player.name) == substitute_name:
			substitute_apps_after = int(player.apps)
	runner.check(substitute_apps_after == substitute_apps_before + 1, "Academy should record appearances for substitute players")
	runner.check(int(y.table[0].p) == before_played + 1, "completed youth result should update the academy table")
	runner.check(int(y.table[0].gd) == before_goal_difference + 1, "academy goal difference should use the engine score")
	var appeared: Array = y.players.filter(func(p): return int(p.apps) > 0)
	runner.check(not appeared.is_empty(), "youth appearances should be recorded from the engine result")
	_cleanup()

func test_engine_sheet_generates_reserve_bench_for_small_roster() -> void:
	var c := _new_career()
	_hire_first_job(c)
	var small_squad: Array = c.clubs[0].players.slice(0, 11)
	var sheet: Dictionary = c._match_sheet({"players": small_squad})
	runner.check(sheet.bench.size() >= 5, "small club rosters should still have enough substitutes to use the five-sub rule")
	var reserve_keepers: Array = sheet.bench.filter(func(p): return bool(p.attributes.get("is_goalkeeper", false)))
	runner.check(not reserve_keepers.is_empty(), "generated reserve bench should include a goalkeeper")
	_cleanup()
