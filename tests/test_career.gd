extends RefCounted
## Career rules: fixtures, progression, saves and old-save upgrade.
const Career := preload("res://scripts/career.gd")
const TEST_SLOT := 97
var runner

func _new_career() -> Career:
	var c := Career.new()
	c.start(TEST_SLOT, "Test Manager", Career.league_files()[0], 0)
	return c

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

func test_new_career_starts_as_kit_staff() -> void:
	var c := _new_career()
	runner.check(c.role() == "Kit Staff", "starts as %s" % c.role())
	runner.check(c.data.table.size() == c.clubs.size(), "table size differs from club count")
	runner.check(c.data.youth.players.size() == 18, "academy should start with 18 players")
	_cleanup()

func test_daily_work_gives_reputation_once_per_day() -> void:
	var c := _new_career()
	c.work()
	c.work()
	runner.check(int(c.data.rep) == 3, "rep after two work() calls on one day is %d" % c.data.rep)
	c.advance()
	c.work()
	runner.check(int(c.data.rep) == 6, "rep after work on day 2 is %d" % c.data.rep)
	_cleanup()

func test_application_leads_to_phone_call_two_days_later() -> void:
	var c := _new_career()
	runner.check(not c.can_apply(), "can apply for Youth Coach with 0 rep")
	c.data.rep = 15
	runner.check(c.can_apply(), "cannot apply with 15 rep")
	c.apply()
	c.advance()
	runner.check(not c.data.call, "call came after one day")
	c.advance()
	runner.check(c.data.call, "no call after two days")
	c.accept_job()
	runner.check(c.role() == "Youth Coach", "role after accepting is %s" % c.role())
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
