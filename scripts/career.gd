extends RefCounted
## Career state, save slots and a simplified weekly match simulation.
const ROLES := [["Kit Staff", 0], ["Youth Coach", 15], ["Scout", 35], ["Manager", 60]]
const TASKS := {"Kit Staff": "Prepare the match kit", "Youth Coach": "Run youth training", "Scout": "File a scouting report", "Manager": "Lead first-team training"}
const MENTALITY := ["Defensive", "Balanced", "Attacking"]

const Academy := preload("res://scripts/academy.gd")
const Tactics := preload("res://scripts/tactics.gd")
const MatchSim := preload("res://scripts/match/match_sim.gd")
var Events = load("res://scripts/events.gd")
var data := {}
var slot := 1
var clubs: Array = []

static func path(n: int) -> String:
	return "user://save_%d.json" % n

static func league_files() -> Array:
	return Array(DirAccess.get_files_at("res://data")).filter(func(f): return f.ends_with(".json"))

static func load_clubs(file: String) -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file)).clubs

# A new career begins unemployed.
func start(n: int, manager: String) -> void:
	slot = n
	clubs = []
	data = {"name": manager, "league": "", "club": -1, "day": 1, "season": 1, "rep": 0, "role": -1, "worked": false, "mentality": 1, "round": 0, "table": [], "youth": Academy.create(), "xi": ["", "", "", "", "", "", "", "", "", "", ""], "formation": "4-3-3", "application": {}, "call": false, "live": {}, "jobs": [], "boost": 0.0, "insight": {}, "inbox": ["You are out of work. Open JOBS and apply. Smaller clubs and jobs are more likely to say yes."]}
	refresh_jobs()
	save()

func load_slot(n: int) -> bool:
	if not FileAccess.file_exists(path(n)):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path(n)))
	if not parsed is Dictionary:
		return false
	slot = n
	data = parsed
	clubs = load_clubs(data.league) if int(data.club) >= 0 else []
	if not data.get("application") is Dictionary:
		data.application = {}
	if data.get("jobs", []).is_empty():
		data.jobs = []
		refresh_jobs()
	# Saves from 0.13 and 0.14 have no academy yet.
	if not data.has("youth"):
		data.youth = Academy.create()
		data.season = 1
	Academy.upgrade(data.youth)
	data.merge({"boost": 0.0, "insight": {}})
	_sheets()
	data.merge({"xi": ["", "", "", "", "", "", "", "", "", "", ""], "formation": "4-3-3", "application": {}, "jobs": [], "call": false, "live": {}})
	for p in data.get("promoted", []):
		_add_senior(p)
	return true

# Both team sheets, for saves and careers that do not have them yet.
func _sheets() -> void:
	Tactics.ensure(data)
	if data.has("youth"):
		Tactics.ensure(data.youth)

func save() -> void:
	_sheets()
	var file := FileAccess.open(path(slot), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func _add_senior(p: Dictionary) -> void:
	var squad: Array = clubs[int(data.club)].players
	squad.append(p)
	var values: Array = squad.map(func(x): return x.overall)
	values.sort()
	values.reverse()
	values = values.slice(0, 18)
	clubs[int(data.club)].club_rating = roundi(values.reduce(func(a, b): return a + b, 0.0) / values.size())

func promote_youth(p: Dictionary) -> bool:
	if p.age < 16 or p.ability < 55 or not Academy.available(p):
		return false
	data.youth.players.erase(p)
	if role() == "Youth Coach" or p.get("by_you", false):
		Events.breakout(self, p, 12, "%s reached the first team thanks to your work" % p.name)
	var senior := {"name": p.name, "position": p.pos, "age": p.age, "overall": p.ability}
	if not data.has("promoted"):
		data.promoted = []
	data.promoted.append(senior)
	_add_senior(senior)
	mail("%s has been promoted to the first team." % p.name)
	save()
	return true

func role() -> String:
	return ROLES[int(data.role)][0] if int(data.role) >= 0 else "Unemployed"

func mail(text: String) -> void:
	data.inbox.push_front("Day %d: %s" % [data.day, text])
	data.inbox.resize(mini(data.inbox.size(), 30))

# Starting the task uses up today's attempt, so quitting cannot reroll it.
func work() -> bool:
	if data.worked or int(data.club) < 0:
		return false
	data.worked = true
	save()
	return true

func reward(amount: int) -> void:
	data.rep = mini(100, int(data.rep) + amount)
	save()

# Vacancies change every week. Small clubs are always among them.
func refresh_jobs() -> void:
	var files := league_files()
	files.shuffle()
	var offers := []
	for f in files.slice(0, 3):
		var list := load_clubs(f)
		var ids := range(list.size())
		ids.sort_custom(func(a, b): return list[a].club_rating < list[b].club_rating)
		for pick in [[ids[0], 0], [ids[randi_range(1, 4)], 1], [ids[randi_range(5, ids.size() - 1)], randi_range(0, 3)]]:
			offers.append({"file": f, "club": pick[0], "name": list[pick[0]].name, "rating": list[pick[0]].club_rating, "role": pick[1]})
	# Promotion at your own club.
	if int(data.club) >= 0 and int(data.role) < 3:
		offers.push_front({"file": data.league, "club": data.club, "name": clubs[int(data.club)].name, "rating": clubs[int(data.club)].club_rating, "role": int(data.role) + 1})
	data.jobs = offers

func chance(job: Dictionary) -> int:
	var role_index := int(job.role)
	var value: float = [0.92, 0.7, 0.55, 0.4][role_index] - maxf(0, float(job.rating) - 62) * 0.028 + (int(data.rep) - ROLES[role_index][1]) * 0.006
	return roundi(clampf(value, 0.03, 0.95) * 100)

func apply(job: Dictionary) -> void:
	if data.application or data.call or int(data.rep) < ROLES[int(job.role)][1]:
		return
	data.application = job.duplicate()
	data.application.due = int(data.day) + 2
	data.application.chance = chance(job)
	mail("Application sent to %s. You will hear back in two days." % job.name)
	save()

func _answer() -> void:
	var job: Dictionary = data.application
	if randi() % 100 < int(job.chance):
		data.call = true
		mail("Your phone is ringing. %s want to talk." % job.name)
	else:
		mail("%s rejected your application." % job.name)
		data.application = {}

func decline_job() -> void:
	data.call = false
	data.application = {}
	save()

func accept_job() -> void:
	var job: Dictionary = data.application
	var moving: bool = int(data.club) < 0 or job.file != data.league or int(job.club) != int(data.club)
	data.call = false
	data.role = int(job.role)
	if moving:
		data.league = job.file
		data.club = int(job.club)
		clubs = load_clubs(job.file)
		data.table = []
		for i in clubs.size():
			data.table.append({"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0})
		data.round = 0
		data.youth = Academy.create()
		data.xi.fill("")
		data.promoted = []
	data.application = {}
	mail("You are now %s at %s." % [role(), clubs[int(data.club)].name])
	refresh_jobs()
	save()

# The challenge is due on the eve of every first-team match.
func needs_challenge() -> bool:
	return int(data.club) >= 0 and (int(data.day) + 1) % 7 == 0 and int(data.round) < season_rounds() and not data.worked

# True when tomorrow is your team's match and the XI is incomplete.
func needs_lineup() -> bool:
	if (int(data.day) + 1) % 7 != 0 or int(data.round) >= season_rounds() or int(data.role) <= 0:
		return false
	if role() == "Manager":
		return 11 - data.xi.count("") < mini(11, clubs[int(data.club)].players.size())
	Academy.sync(data.youth)
	return int(data.youth.round) < 14 and Academy.eleven(data.youth).size() < 11

func season_rounds() -> int:
	return (clubs.size() + clubs.size() % 2 - 1) * 2

# Circle method: every club meets every other club home and away.
func fixtures(r: int, count := 0) -> Array:
	var ids := range(count if count else clubs.size())
	if ids.size() % 2:
		ids.append(-1)
	var n := ids.size()
	var rest := ids.slice(1)
	var turn := r % (n - 1)
	var order := [ids[0]] + rest.slice(turn) + rest.slice(0, turn)
	var games := []
	for i in n / 2:
		var pair := [order[i], order[n - 1 - i]]
		if r >= n - 1:
			pair.reverse()
		if not -1 in pair:
			games.append(pair)
	return games

func _goals(diff: float) -> int:
	var goals := 0
	var expected := clampf(1.35 + diff * 0.07, 0.25, 3.5)
	for i in 8:
		if randf() < expected / 8.0:
			goals += 1
	return goals

func advance() -> void:
	if data.live is Dictionary and bool(data.live.get("engine_match", false)) and bool(data.live.get("pending_result", false)):
		_resolve_pending_live_match()
	data.day = int(data.day) + 1
	data.worked = false
	data.live = {}
	if data.application and not data.call and int(data.day) >= int(data.application.due):
		_answer()
	if int(data.day) % 7 == 1:
		refresh_jobs()
	if int(data.club) < 0:
		save()
		return
	for message in Academy.daily(data.youth, int(data.day)):
		mail(message)
	Events.discoveries(self)
	if int(data.day) % 7 == 3 and int(data.round) < season_rounds():
		Events.sacking(self)
	if int(data.day) % 7 == 4 and int(data.round) < season_rounds() and not data.insight and randf() < 0.2:
		Events.ask(self)
		mail("The manager wants your view. Open Central.")
	if int(data.day) % 7 == 0:
		if int(data.round) >= season_rounds():
			_new_season()
		else:
			for game in fixtures(int(data.round)):
				_play(game[0], game[1])
			data.round = int(data.round) + 1
			var goals := {}
			for p in data.youth.players:
				goals[p.name] = p.goals
			_youth_round()
			Events.after_youth_match(self, goals)
			if int(data.round) == season_rounds():
				mail("Season %d is over. Final position: %d." % [data.season, standings().find(int(data.club)) + 1])
	save()

# U18 league: your club plus the next seven clubs, home and away.
func youth_team(i: int) -> String:
	return clubs[(int(data.club) + i) % clubs.size()].name + " U18"

func _youth_attributes(ability: int, position: String, fitness: int) -> Dictionary:
	var rating := clampi(ability, 1, 99)
	return {
		"pace": clampi(rating + (5 if position in ["LW", "RW", "ST"] else 0), 1, 99),
		"passing": clampi(rating + (5 if position in ["CM", "CAM"] else 0), 1, 99),
		"shooting": clampi(rating + (6 if position in ["ST", "LW", "RW", "CAM"] else 0), 1, 99),
		"defending": clampi(rating + (6 if position in ["CB", "LB", "RB"] else 0), 1, 99),
		"stamina": clampi(fitness, 1, 99),
		"keeping": clampi(rating + 8, 1, 99) if position == "GK" else 15,
		"composure": rating,
		"is_goalkeeper": position == "GK"
	}

func _youth_engine_sheet(y: Dictionary) -> Dictionary:
	Tactics.ensure(y)
	var base: Dictionary = Tactics.sheet(y)
	var available: Array = y.players.filter(Academy.available)
	available.sort_custom(func(a, b): return int(a.get("ability", 50)) > int(b.get("ability", 50)))
	var selected: Array = []
	for wanted in base.get("names", []):
		var chosen: Dictionary = {}
		for player in available:
			if str(player.get("name", "")) == str(wanted) and not selected.has(player):
				chosen = player
				break
		if chosen.is_empty():
			for player in available:
				if not selected.has(player):
					chosen = player
					break
		selected.append(chosen)
	var names: Array = []
	var attributes: Array = []
	var learning: Array = []
	for player in selected:
		if player.is_empty():
			names.append("")
			attributes.append({})
			learning.append(60)
		else:
			var player_name := str(player.get("name", "Youth Player"))
			var position := str(player.get("pos", "CM"))
			names.append(player_name)
			attributes.append(_youth_attributes(int(player.get("ability", 50)), position, int(player.get("fitness", 90))))
			learning.append(Tactics.follow(player_name, int(y.familiar), Tactics.base_learning(y, player_name)))
	while names.size() < 11:
		names.append("")
		attributes.append({})
		learning.append(60)
	y.xi = names.duplicate()
	Academy.sync(y)
	var youth_tactic: Dictionary = base.get("tactic", {}).duplicate(true)
	youth_tactic["passing"] = clampi(int(y.style) + 1, 1, 3)
	youth_tactic["tempo"] = clampi(int(y.mentality) + 1, 1, 3)
	youth_tactic["press"] = clampi(int(y.mentality) + 1, 1, 3)
	var bench: Array = []
	for player in available:
		if selected.has(player) or bench.size() >= 9:
			continue
		var player_name := str(player.get("name", "Youth Substitute"))
		bench.append({
			"name": player_name,
			"attributes": _youth_attributes(int(player.get("ability", 50)), str(player.get("pos", "CM")), int(player.get("fitness", 90))),
			"role": "Balanced",
			"learn": Tactics.learning(player_name)
		})
	return {
		"slots": base.get("slots", Tactics.slots("4-3-3")).duplicate(true),
		"roles": base.get("roles", range(11).map(func(_i): return "Balanced")).duplicate(),
		"names": names,
		"learn": learning,
		"tactic": youth_tactic,
		"attributes": attributes,
		"bench": bench
	}

func _generated_youth_sheet(club_index: int) -> Dictionary:
	var names: Array = []
	var attributes: Array = []
	var positions: Array = Academy.POSITIONS
	var base_rating := 48 + (club_index * 3) % 8
	for i in 11:
		var position := str(positions[i % positions.size()])
		var rating := clampi(base_rating + ((i * 13 + club_index * 7) % 9) - 4, 35, 80)
		names.append("U18 %02d" % (i + 1))
		attributes.append(_youth_attributes(rating, position, 88))
	var bench: Array = []
	for i in 9:
		var position := str(positions[(i + 2) % positions.size()])
		var rating := clampi(base_rating + ((i * 11 + club_index * 5) % 9) - 4, 35, 80)
		bench.append({
			"name": "U18 Sub %02d" % (i + 1),
			"attributes": _youth_attributes(rating, position, 88),
			"role": "Balanced",
			"learn": 60
		})
	return {
		"slots": Tactics.slots("4-3-3"),
		"roles": range(11).map(func(_i): return "Balanced"),
		"names": names,
		"learn": range(11).map(func(_i): return 60),
		"tactic": {"width": 1, "line": 1, "press": 1 + club_index % 3, "tempo": 1 + club_index % 3, "passing": 1 + club_index % 3},
		"attributes": attributes,
		"bench": bench
	}

func _complete_live_youth_match(home_goals: int, away_goals: int, goal_scorers: Array = [], substitutions: Array = []) -> bool:
	var opponent := int(data.live.get("youth_opponent_index", -1))
	var user_side := int(data.live.get("user_team", 0))
	var y: Dictionary = data.youth
	if opponent < 1 or opponent >= y.table.size():
		return false
	var ours := home_goals if user_side == 0 else away_goals
	var theirs := away_goals if user_side == 0 else home_goals
	for side in [0, opponent]:
		var goals_for := ours if side == 0 else theirs
		var goals_against := theirs if side == 0 else ours
		var row: Dictionary = y.table[side]
		var difference := goals_for - goals_against
		row.p += 1
		row.gd += difference
		row.pts += 3 if difference > 0 else (1 if difference == 0 else 0)
	var youth_scorers: Array = goal_scorers.filter(func(scorer): return int(scorer.get("team", -1)) == user_side)
	var youth_substitutions: Array = substitutions.filter(func(substitution): return int(substitution.get("team", -1)) == user_side)
	Academy.record_engine_match(y, int(data.day), ours, theirs, youth_team(opponent), user_side == 0, int(data.live.get("seed", 1)), youth_scorers, youth_substitutions)
	data.live["pending_result"] = false
	data.live["result"] = {"home_goals": home_goals, "away_goals": away_goals}
	mail("U18 full time: %s %d-%d %s" % [youth_team(0), ours, theirs, youth_team(opponent)])
	save()
	return true

func _youth_round() -> void:
	var y: Dictionary = data.youth
	if int(y.round) >= 14:
		return
	Tactics.ensure(y)
	for game in fixtures(int(y.round), 8):
		var score: Array = []
		if 0 in game and int(data.role) in [1, 2]:
			var other: int = game[1] if game[0] == 0 else game[0]
			var ours: int = game.find(0)
			var user_sheet := _youth_engine_sheet(y)
			var opponent_sheet := _generated_youth_sheet(other)
			var sheets := [opponent_sheet, opponent_sheet]
			sheets[ours] = user_sheet
			var seed_value := int(data.season) * 100000 + int(y.round) * 1000 + other * 37 + int(data.day) * 73
			y.familiar = mini(10, int(y.familiar) + 1)
			data.live = {
				"engine_match": true,
				"youth_match": true,
				"pending_result": true,
				"teams": sheets,
				"home": youth_team(game[0]),
				"away": youth_team(game[1]),
				"user_team": ours,
				"youth_opponent_index": other,
				"seed": seed_value
			}
			continue
		if 0 in game:
			var other: int = game[1] if game[0] == 0 else game[0]
			var own: Array = y.xi.duplicate()
			var best: Array = y.players.filter(Academy.available)
			best.sort_custom(func(p, q): return p.ability > q.ability)
			for i in 11:
				y.xi[i] = best[i].name if i < best.size() else ""
			var result := Academy.play(y, int(data.day), 48.0 + (other * 3) % 8, youth_team(other), game[0] == 0)
			y.xi = own
			mail("U18 full time: %s %d-%d %s" % [youth_team(0), result[0], result[1], youth_team(other)])
			score = result if game[0] == 0 else [result[1], result[0]]
		else:
			score = [_goals((game[0] * 3) % 8 - (game[1] * 3) % 8 + 2), _goals((game[1] * 3) % 8 - (game[0] * 3) % 8)]
		for side in 2:
			var row: Dictionary = y.table[game[side]]
			var difference: int = score[side] - score[1 - side]
			row.p += 1
			row.gd += difference
			row.pts += 3 if difference > 0 else (1 if difference == 0 else 0)
	y.round = int(y.round) + 1

func _new_season() -> void:
	data.season = int(data.season) + 1
	data.round = 0
	for row in data.table:
		row.merge({"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0}, true)
	Academy.new_season(data.youth)
	mail("Season %d begins. Academy players are a year older." % data.season)

func _match_sheet(club: Dictionary, manager_sheet := false) -> Dictionary:
	var roster: Array = club.get("players", []).duplicate(true)
	var selected: Array = []
	var base: Dictionary = Tactics.sheet(data) if manager_sheet else {}
	if manager_sheet:
		for wanted in base.get("names", []):
			if str(wanted).is_empty():
				continue
			for player in roster:
				if str(player.get("name", "")) == str(wanted) and not selected.has(player):
					selected.append(player)
					break
	if not manager_sheet:
		roster.sort_custom(func(x, y):
			var rank := {"GK": 0, "CB": 1, "LB": 1, "RB": 1, "LWB": 1, "RWB": 1, "CDM": 2, "CM": 2, "LM": 3, "RM": 3, "CAM": 3, "LW": 3, "RW": 3, "ST": 4, "CF": 4}
			var rx := int(rank.get(str(x.get("position", "")), 5))
			var ry := int(rank.get(str(y.get("position", "")), 5))
			if rx != ry:
				return rx < ry
			return int(x.get("overall", 50)) > int(y.get("overall", 50)))
	for player in roster:
		if selected.size() >= 11:
			break
		if not selected.has(player):
			selected.append(player)
	selected = selected.slice(0, 11)
	var names: Array = []
	var attributes: Array = []
	for player in selected:
		names.append(str(player.get("name", "Player")))
		var detail: Dictionary = player.get("attributes", {})
		attributes.append({
			"pace": int(player.get("pace", detail.get("Sprint Speed", player.get("overall", 50)))),
			"passing": int(player.get("passing", detail.get("Short Passing", player.get("overall", 50)))),
			"shooting": int(player.get("shooting", detail.get("Finishing", player.get("overall", 50)))),
			"defending": int(player.get("defending", detail.get("Def Awareness", player.get("overall", 50)))),
			"stamina": int(player.get("stamina", detail.get("Stamina", player.get("physicality", 65)))),
			"keeping": int(detail.get("GK Reflexes", detail.get("GK Diving", 65 if str(player.get("position", "")) == "GK" else 15))),
			"composure": int(detail.get("Composure", player.get("overall", 50))),
			"is_goalkeeper": str(player.get("position", "")) == "GK"
		})
	while names.size() < 11:
		names.append("")
		attributes.append({})
	var bench: Array = []
	for player in roster:
		if selected.has(player) or bench.size() >= 9:
			continue
		var detail: Dictionary = player.get("attributes", {})
		var player_name := str(player.get("name", "Substitute"))
		var bench_attributes := {
			"pace": int(player.get("pace", detail.get("Sprint Speed", player.get("overall", 50)))),
			"passing": int(player.get("passing", detail.get("Short Passing", player.get("overall", 50)))),
			"shooting": int(player.get("shooting", detail.get("Finishing", player.get("overall", 50)))),
			"defending": int(player.get("defending", detail.get("Def Awareness", player.get("overall", 50)))),
			"stamina": int(player.get("stamina", detail.get("Stamina", player.get("physicality", 65)))),
			"keeping": int(detail.get("GK Reflexes", detail.get("GK Diving", 65 if str(player.get("position", "")) == "GK" else 15))),
			"composure": int(detail.get("Composure", player.get("overall", 50))),
			"is_goalkeeper": str(player.get("position", "")) == "GK"
		}
		bench.append({"name": player_name, "attributes": bench_attributes, "role": "Balanced", "learn": Tactics.learning(player_name)})
	while bench.size() < 5:
		var reserve_attributes: Dictionary = attributes[bench.size() % attributes.size()].duplicate(true) if not attributes.is_empty() else {"pace": 50, "passing": 50, "shooting": 50, "defending": 50, "stamina": 65, "keeping": 15, "composure": 50}
		for stat in ["pace", "passing", "shooting", "defending", "stamina", "composure"]:
			reserve_attributes[stat] = clampi(int(reserve_attributes.get(stat, 50)) - 2 + (bench.size() % 5), 1, 99)
		reserve_attributes["is_goalkeeper"] = false
		reserve_attributes["keeping"] = 15
		var reserve_name := "Reserve Player %d" % (bench.size() + 1)
		bench.append({"name": reserve_name, "attributes": reserve_attributes, "role": "Balanced", "learn": 60})
	var has_bench_keeper := false
	for reserve in bench:
		if bool(reserve.get("attributes", {}).get("is_goalkeeper", false)):
			has_bench_keeper = true
			break
	if not has_bench_keeper:
		var keeper_attributes: Dictionary = {"pace": 35, "passing": 45, "shooting": 20, "defending": 25, "stamina": 65, "keeping": 60, "composure": 55, "is_goalkeeper": true}
		for player_attributes in attributes:
			if bool(player_attributes.get("is_goalkeeper", false)):
				keeper_attributes = player_attributes.duplicate(true)
				break
		keeper_attributes["is_goalkeeper"] = true
		if bench.size() >= 9:
			bench.remove_at(bench.size() - 1)
		bench.append({"name": "Reserve Goalkeeper", "attributes": keeper_attributes, "role": "Balanced", "learn": 60})
	var slots: Array = base.get("slots", Tactics.slots("4-3-3")) if manager_sheet else Tactics.slots("4-3-3")
	var roles: Array = base.get("roles", []) if manager_sheet else []
	if roles.size() != 11:
		roles = range(11).map(func(_i): return "Balanced")
	var learning: Array = base.get("learn", []) if manager_sheet else []
	if learning.size() != 11:
		learning = names.map(func(n): return Tactics.learning(str(n)) if not str(n).is_empty() else 60)
	var tactic: Dictionary = base.get("tactic", {}).duplicate(true) if manager_sheet else {"width": 1, "line": 1, "press": 1, "tempo": 1, "passing": 1}
	if manager_sheet:
		var mentality_offset := clampi(int(data.mentality), 0, 2) - 1
		tactic["line"] = clampi(int(tactic.get("line", 1)) + mentality_offset, 1, 3)
		tactic["press"] = clampi(int(tactic.get("press", 1)) + mentality_offset, 1, 3)
	return {"slots": slots.duplicate(true), "roles": roles.duplicate(), "names": names, "learn": learning.duplicate(), "tactic": tactic, "attributes": attributes, "bench": bench}

func _record_fixture(home: int, away: int, home_goals: int, away_goals: int) -> void:
	for side in [[home, home_goals, away_goals], [away, away_goals, home_goals]]:
		var row: Dictionary = data.table[int(side[0])]
		var key := "w" if int(side[1]) > int(side[2]) else ("d" if int(side[1]) == int(side[2]) else "l")
		row.p += 1
		row[key] += 1
		row.gf += int(side[1])
		row.ga += int(side[2])
		row.pts += 3 if key == "w" else (1 if key == "d" else 0)

func complete_live_match(home_goals: int, away_goals: int, goal_scorers: Array = [], substitutions: Array = []) -> bool:
	if not data.live is Dictionary or not bool(data.live.get("engine_match", false)) or not bool(data.live.get("pending_result", false)):
		return false
	if bool(data.live.get("youth_match", false)):
		return _complete_live_youth_match(home_goals, away_goals, goal_scorers, substitutions)
	var home := int(data.live.get("home_index", -1))
	var away := int(data.live.get("away_index", -1))
	if home < 0 or away < 0 or home >= data.table.size() or away >= data.table.size():
		return false
	_record_fixture(home, away, home_goals, away_goals)
	data.live["pending_result"] = false
	data.live["result"] = {"home_goals": home_goals, "away_goals": away_goals}
	mail("Full time: %s %d-%d %s" % [clubs[home].name, home_goals, away_goals, clubs[away].name])
	var mine := int(data.club)
	var other := away if mine == home else home
	Events.after_match(self, home_goals > away_goals if mine == home else away_goals > home_goals, int(clubs[other].club_rating) >= int(clubs[mine].club_rating) + 3)
	save()
	return true

func _resolve_pending_live_match() -> void:
	var setup := {"teams": data.live.get("teams", [])}
	var sim := MatchSim.new(setup, int(data.live.get("seed", 1)))
	sim.queue_command({"type": "set_phase", "phase": "first_half"})
	sim.step(false)
	for tick in range(1, 27000):
		sim.step(false)
	sim.queue_command({"type": "set_phase", "phase": "half_time"})
	sim.step(false)
	sim.step(false)
	for tick in range(27000, 54000):
		sim.step(false)
	sim.queue_command({"type": "set_phase", "phase": "full_time"})
	sim.step(false)
	var result: Dictionary = sim.result()
	complete_live_match(int(result.home_goals), int(result.away_goals), result.get("goal_scorers", []), result.get("substitution_log", []))

func _play(h: int, a: int) -> void:
	var diff := float(clubs[h].club_rating) - float(clubs[a].club_rating)
	var bonus := 0.0
	var mine := int(data.club)
	var user_fixture := mine in [h, a] and role() in ["Kit Staff", "Manager"]
	if role() == "Manager" and mine in [h, a]:
		bonus = (int(data.mentality) - 1) * 0.3
	if role() == "Manager" and mine in [h, a]:
		var picked: Array = clubs[mine].players.filter(func(p): return p.name in data.xi)
		var total := 0.0
		for p in picked:
			total += p.overall
		var edge: float = total / 11.0 - float(clubs[mine].club_rating)
		edge += Tactics.edge(data)
		diff += edge if mine == h else -edge
		data.familiar = mini(10, int(data.familiar) + 1)
	if mine in [h, a]:
		diff += float(data.boost) * (1 if mine == h else -1)
	if user_fixture:
		var home_sheet := _match_sheet(clubs[h], role() == "Manager" and mine == h)
		var away_sheet := _match_sheet(clubs[a], role() == "Manager" and mine == a)
		var seed_value := int(data.season) * 100000 + int(data.round) * 1000 + h * 37 + a * 73
		data.live = {
			"engine_match": true,
			"pending_result": true,
			"teams": [home_sheet, away_sheet],
			"home": clubs[h].name,
			"away": clubs[a].name,
			"home_index": h,
			"away_index": a,
			"user_team": 0 if mine == h else 1,
			"seed": seed_value
		}
		mail("Matchday: %s vs %s. Open the match centre to watch the game." % [clubs[h].name, clubs[a].name])
		return
	var hg := _goals(diff + 3 + bonus * 5)
	var ag := _goals(-diff + bonus * 5)
	_record_fixture(h, a, hg, ag)
	if mine in [h, a]:
		mail("Full time: %s %d-%d %s" % [clubs[h].name, hg, ag, clubs[a].name])
		var other: int = a if mine == h else h
		Events.after_match(self, hg > ag if mine == h else ag > hg, int(clubs[other].club_rating) >= int(clubs[mine].club_rating) + 3)

func standings() -> Array:
	var order := range(clubs.size())
	order.sort_custom(func(a, b):
		var x: Dictionary = data.table[a]
		var y: Dictionary = data.table[b]
		if x.pts != y.pts:
			return x.pts > y.pts
		return x.gf - x.ga > y.gf - y.ga)
	return order
