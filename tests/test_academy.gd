extends RefCounted
## Youth academy rules.
const Academy := preload("res://scripts/academy.gd")
var runner

func test_create_gives_18_unique_players() -> void:
	var y := Academy.create()
	runner.check(y.players.size() == 18, "size %d" % y.players.size())
	var names: Array = y.players.map(func(p): return p.name)
	for n in names:
		runner.check(names.count(n) == 1, "duplicate name %s" % n)

func test_scouting_costs_budget_and_allows_two_at_once() -> void:
	var y := Academy.create()
	y.budget = 5000
	runner.check(Academy.scout(y, 1, 0), "first scouting refused")
	runner.check(y.budget == 4550, "local scouting should cost 450, budget %d" % y.budget)
	runner.check(Academy.scout(y, 1, 0), "second scouting refused")
	runner.check(not Academy.scout(y, 1, 0), "third scouting allowed")

func test_scouting_report_arrives_after_region_days() -> void:
	var y := Academy.create()
	Academy.scout(y, 1, 1)
	Academy.daily(y, 6)
	runner.check(y.found.is_empty(), "national report early")
	Academy.daily(y, 7)
	runner.check(y.found.size() == 3, "found %d prospects" % y.found.size())

func test_trial_respects_cap_and_budget() -> void:
	var y := Academy.create()
	y.found = [Academy.prospect("ST")]
	y.budget = 100
	runner.check(not Academy.trial(y, 1, 0), "trial allowed without budget")
	y.budget = 1000
	while y.players.size() < Academy.CAP:
		y.players.append(Academy.prospect("CB"))
	runner.check(not Academy.trial(y, 1, 0), "trial allowed past the cap")

func test_new_season_ages_players_and_refills_squad() -> void:
	var y := Academy.create()
	Academy.new_season(y)
	runner.check(y.players.size() >= 16, "squad below 16 after rollover")
	for p in y.players:
		runner.check(p.age < 19, "%s is %d" % [p.name, p.age])
	runner.check(y.round == 0, "round not reset")

func test_upgrade_renames_duplicates() -> void:
	var y := Academy.create()
	y.players[1].name = y.players[0].name
	Academy.upgrade(y)
	runner.check(y.players[0].name != y.players[1].name, "duplicate names kept")
