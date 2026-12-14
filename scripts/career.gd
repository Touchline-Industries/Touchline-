extends RefCounted
## Career state, save slots and a simplified weekly match simulation.
const ROLES := [["Kit Staff", 0], ["Youth Coach", 15], ["Scout", 35], ["Manager", 60]]
const TASKS := {"Kit Staff": "Prepare the match kit", "Youth Coach": "Run youth training", "Scout": "File a scouting report", "Manager": "Lead first-team training"}
const MENTALITY := ["Defensive", "Balanced", "Attacking"]

const Academy := preload("res://scripts/academy.gd")
const Tactics := preload("res://scripts/tactics.gd")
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

func _youth_round() -> void:
	var y: Dictionary = data.youth
	if int(y.round) >= 14:
		return
	for game in fixtures(int(y.round), 8):
		var score := []
		if 0 in game:
			var other: int = game[1] if game[0] == 0 else game[0]
			# Another coach picks the U18s unless that is your job.
			var own: Array = y.xi.duplicate()
			if not int(data.role) in [1, 2]:
				var best: Array = y.players.filter(Academy.available)
				best.sort_custom(func(p, q): return p.ability > q.ability)
				for i in 11:
					y.xi[i] = best[i].name if i < best.size() else ""
			var result := Academy.play(y, int(data.day), 48.0 + (other * 3) % 8 - (Tactics.edge(y) if int(data.role) in [1, 2] else 0.0), youth_team(other), game[0] == 0)
			y.xi = own
			mail("U18 full time: %s %d-%d %s" % [youth_team(0), result[0], result[1], youth_team(other)])
			score = result if game[0] == 0 else [result[1], result[0]]
			if int(data.role) in [1, 2]:
				var names := [youth_team(game[0]), youth_team(game[1])]
				var ours: int = game.find(0)
				var events := []
				for line in y.reports[0]:
					if "' Goal: " in line:
						events.append([int(line.get_slice("'", 0)), ours, "GOAL! %s scores for %s." % [line.get_slice("Goal: ", 1), names[ours]]])
				var used := events.map(func(e): return e[0])
				for n in range(int(result[1])):
					var m := randi_range(3, 89)
					while m in used or m == 45:
						m = randi_range(3, 89)
					used.append(m)
					events.append([m, 1 - ours, "GOAL! %s find the net." % names[1 - ours]])
				var sheets := [Tactics.default_sheet(), Tactics.default_sheet()]
				sheets[ours] = Tactics.sheet(y)
				y.familiar = mini(10, int(y.familiar) + 1)
				data.live = {"teams": sheets, "home": names[0], "away": names[1], "events": events, "possession": 50 + randi_range(-8, 8)}
		else:
			score = [_goals((game[0] * 3) % 8 - (game[1] * 3) % 8 + 2), _goals((game[1] * 3) % 8 - (game[0] * 3) % 8)]
		for side in 2:
			var row: Dictionary = y.table[game[side]]
			var diff: int = score[side] - score[1 - side]
			row.p += 1
			row.gd += diff
			row.pts += 3 if diff > 0 else (1 if diff == 0 else 0)
	y.round = int(y.round) + 1

func _new_season() -> void:
	data.season = int(data.season) + 1
	data.round = 0
	for row in data.table:
		row.merge({"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0}, true)
	Academy.new_season(data.youth)
	mail("Season %d begins. Academy players are a year older." % data.season)

func _play(h: int, a: int) -> void:
	var diff := float(clubs[h].club_rating) - float(clubs[a].club_rating)
	var bonus := 0.0
	var mine := int(data.club)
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
	var hg := _goals(diff + 3 + bonus * 5)
	var ag := _goals(-diff + bonus * 5)
	for side in [[h, hg, ag], [a, ag, hg]]:
		var row: Dictionary = data.table[side[0]]
		var key := "w" if side[1] > side[2] else ("d" if side[1] == side[2] else "l")
		row.p += 1
		row[key] += 1
		row.gf += side[1]
		row.ga += side[2]
		row.pts += 3 if key == "w" else (1 if key == "d" else 0)
	if mine in [h, a]:
		mail("Full time: %s %d-%d %s" % [clubs[h].name, hg, ag, clubs[a].name])
		var other: int = a if mine == h else h
		Events.after_match(self, hg > ag if mine == h else ag > hg, int(clubs[other].club_rating) >= int(clubs[mine].club_rating) + 3)
		if role() in ["Kit Staff", "Manager"]:
			var events := []
			var used := []
			for side in 2:
				var club: Dictionary = clubs[[h, a][side]]
				var scorers: Array = club.players.filter(func(p): return p.position in ["ST", "LW", "RW", "CAM"])
				if role() == "Manager" and [h, a][side] == mine:
					scorers = club.players.filter(func(p): return p.name in data.xi and p.position != "GK")
				for n in [hg, ag][side]:
					var m := randi_range(3, 89)
					while m in used or m == 45:
						m = randi_range(3, 89)
					used.append(m)
					events.append([m, side, "GOAL! %s scores for %s." % [scorers.pick_random().name if scorers else "A player", club.name]])
			var sheets := [Tactics.default_sheet(), Tactics.default_sheet()]
			if role() == "Manager":
				sheets[0 if mine == h else 1] = Tactics.sheet(data)
			data.live = {"teams": sheets, "home": clubs[h].name, "away": clubs[a].name, "events": events, "possession": clampi(50 + int(diff * 2), 30, 70)}

func standings() -> Array:
	var order := range(clubs.size())
	order.sort_custom(func(a, b):
		var x: Dictionary = data.table[a]
		var y: Dictionary = data.table[b]
		if x.pts != y.pts:
			return x.pts > y.pts
		return x.gf - x.ga > y.gf - y.ga)
	return order
