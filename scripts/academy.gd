extends RefCounted
## Youth academy. All youth players are fictional.
const FIRST := ["Adam", "Luca", "Omar", "Noah", "Mateo", "Yusuf", "Leo", "Kai", "Ilyas", "Ruben", "Amir", "Theo"]
const LAST := ["Haddad", "Novak", "Silva", "Keller", "Mensah", "Rossi", "Tanaka", "Demir", "Larsen", "Moreau", "Costa", "Walsh"]
const POSITIONS := ["GK", "CB", "CB", "LB", "RB", "CM", "CM", "CAM", "LW", "RW", "ST"]
const FOCUS := ["Recovery", "Technical", "Physical"]
# name, cost, days
const REGIONS := [["Local", 450, 4], ["National", 750, 6], ["International", 1150, 8]]
const CAP := 24
const PLANS := ["Team only", "Extra work", "Extra rest"]
const FORMATIONS := {"4-3-3": ["GK", "LB", "CB", "CB", "RB", "CM", "CM", "CM", "LW", "ST", "RW"], "4-4-2": ["GK", "LB", "CB", "CB", "RB", "LW", "CM", "CM", "RW", "ST", "ST"], "3-5-2": ["GK", "CB", "CB", "CB", "LW", "CM", "CAM", "CM", "RW", "ST", "ST"]}
const STYLES := ["Possession", "Balanced", "Direct"]

# Adds any missing fields, so older saves keep working.
static func upgrade(y: Dictionary) -> void:
	y.merge({"formation": "4-3-3", "mentality": 1, "style": 1, "reports": []})
	var seen := []
	for p in y.players + y.found + y.trials:
		p.merge({"plan": 0, "injury": 0, "contract": randi_range(2, 3), "loan": 0, "start": false, "apps": 0, "history": []})
		while p.name in seen:
			p.name += " Jr"
		seen.append(p.name)
	if not y.has("xi"):
		y.xi = ["", "", "", "", "", "", "", "", "", "", ""]
	sync(y)

static func sync(y: Dictionary) -> void:
	for p in y.players:
		p.start = p.name in y.xi

static func note(p: Dictionary, day: int, text: String) -> void:
	p.history.push_front("Day %d: %s" % [day, text])
	p.history.resize(mini(p.history.size(), 12))

static func available(p: Dictionary) -> bool:
	return p.injury <= 0 and p.loan <= 0

static func eleven(y: Dictionary) -> Array:
	return y.players.filter(func(p): return p.start and available(p))


static func prospect(position: String, bonus := 0) -> Dictionary:
	var ability := randi_range(38, 55) + bonus
	return {"name": FIRST.pick_random() + " " + LAST.pick_random(), "pos": position, "age": randi_range(15, 17), "ability": ability, "potential": ability + randi_range(8, 35), "fitness": 95, "goals": 0}

static func create() -> Dictionary:
	var players := []
	for i in 18:
		players.append(prospect(POSITIONS[i % 11]))
	var table := []
	for i in 8:
		table.append({"p": 0, "pts": 0, "gd": 0})
	var y := {"players": players, "budget": 5000, "focus": 1, "scouting": [], "found": [], "trials": [], "table": table, "round": 0}
	upgrade(y)
	return y

static func scout(y: Dictionary, day: int, region: int) -> bool:
	var r: Array = REGIONS[region]
	if y.scouting.size() >= 2 or y.budget < r[1]:
		return false
	y.budget -= r[1]
	y.scouting.append({"due": day + r[2], "region": region})
	return true

static func trial(y: Dictionary, day: int, index: int) -> bool:
	if y.budget < 350 or y.players.size() + y.trials.size() >= CAP:
		return false
	y.budget -= 350
	var p: Dictionary = y.found.pop_at(index)
	p.due = day + 3
	y.trials.append(p)
	return true

# Penalties: playing out of position, low fitness, empty places.
static func strength(y: Dictionary) -> float:
	var total := 0.0
	for i in 11:
		for p in eleven(y):
			if p.name == y.xi[i]:
				total += p.ability * (0.7 + 0.003 * p.fitness) - (0 if p.pos == FORMATIONS[y.formation][i] else 6)
	return total / 11.0

static func _goals(expected: float) -> int:
	var goals := 0
	for i in 8:
		if randf() < clampf(expected, 0.2, 3.8) / 8.0:
			goals += 1
	return goals

# Plays your U18 match and stores a report.
static func play(y: Dictionary, day: int, rival: float, opponent: String, home: bool) -> Array:
	sync(y)
	var side := eleven(y)
	var diff := (strength(y) - rival) * 0.07
	var push := (int(y.mentality) - 1) * 0.35
	var direct := int(y.style) - 1
	var mine := _goals(1.35 + diff + push + direct * 0.1)
	var theirs := _goals(1.35 - diff + push * 0.7 + direct * 0.1)
	var possession := clampi(50 + int(diff * 12) - direct * 9 + randi_range(-4, 4), 25, 75)
	var lines := ["%s: %d-%d %s" % ["Home" if home else "Away", mine, theirs, opponent], "Possession %d%%  |  Shots %d-%d" % [possession, mine * 2 + randi_range(3, 9), theirs * 2 + randi_range(3, 9)]]
	var scorers := {}
	var minutes := []
	for i in mine:
		minutes.append(randi_range(1, 90))
	minutes.sort()
	for minute in minutes:
		var forwards := side.filter(func(p): return p.pos in ["ST", "LW", "RW", "CAM"])
		var pool: Array = forwards if forwards and randf() < 0.75 else side
		if pool:
			var p: Dictionary = pool.pick_random()
			p.goals += 1
			scorers[p.name] = scorers.get(p.name, 0) + 1
			lines.append("%d' Goal: %s" % [minute, p.name])
	for p in side:
		p.apps += 1
		var rating := clampf(6.4 + (mine - theirs) * 0.2 + scorers.get(p.name, 0) * 0.8 + randf_range(-0.5, 0.5), 4.0, 10.0)
		lines.append("%s (%s)  %.1f" % [p.name, p.pos, rating])
		p.fitness = maxi(40, int(p.fitness) - 10)
		if randf() < (0.12 if p.fitness < 65 else 0.025) + (0.02 if p.plan == 1 else 0.0):
			p.injury = randi_range(7, 35)
			note(p, day, "Injured for %d days" % p.injury)
			lines.append("Injury: %s, %d days" % [p.name, p.injury])
	y.reports.push_front(lines)
	y.reports.resize(mini(y.reports.size(), 10))
	return [mine, theirs]


# Applies academy development/reporting from a completed MatchSim score.
# The seeded report keeps scorer, rating, fitness and injury updates reproducible.
static func record_engine_match(y: Dictionary, day: int, mine: int, theirs: int, opponent: String, home: bool, seed_value: int, goal_scorers: Array = [], substitutions: Array = []) -> Array:
	sync(y)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var side := eleven(y)
	var possession := clampi(50 + (mine - theirs) * 3 + rng.randi_range(-4, 4), 25, 75)
	var lines := ["%s: %d-%d %s" % ["Home" if home else "Away", mine, theirs, opponent], "Engine match | Possession %d%%" % possession]
	var scorers: Dictionary = {}
	var recorded_goals := 0
	for scorer in goal_scorers:
		var scorer_name := str(scorer.get("name", ""))
		var found: Dictionary = {}
		for player in y.players:
			if str(player.get("name", "")) == scorer_name:
				found = player
				break
		if not found.is_empty():
			found.goals += 1
			scorers[scorer_name] = int(scorers.get(scorer_name, 0)) + 1
			recorded_goals += 1
			lines.append("%d' Goal: %s" % [int(scorer.get("minute", 0)), scorer_name])
	for _i in maxi(0, mine - recorded_goals):
		var forwards := side.filter(func(p): return p.pos in ["ST", "LW", "RW", "CAM"])
		var pool: Array = forwards if forwards and rng.randf() < 0.75 else side
		if pool:
			var p: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
			p.goals += 1
			scorers[p.name] = int(scorers.get(p.name, 0)) + 1
			lines.append("%d' Goal: %s" % [rng.randi_range(1, 90), p.name])
	for p in side:
		p.apps += 1
		var rating := clampf(6.4 + (mine - theirs) * 0.2 + int(scorers.get(p.name, 0)) * 0.8 + rng.randf_range(-0.5, 0.5), 4.0, 10.0)
		lines.append("%s (%s)  %.1f" % [p.name, p.pos, rating])
		p.fitness = maxi(40, int(p.fitness) - 10)
		if rng.randf() < (0.12 if p.fitness < 65 else 0.025) + (0.02 if p.plan == 1 else 0.0):
			p.injury = rng.randi_range(7, 35)
			note(p, day, "Injured for %d days" % p.injury)
			lines.append("Injury: %s, %d days" % [p.name, p.injury])
	var subbed_in: Dictionary = {}
	for substitution in substitutions:
		var incoming_name := str(substitution.get("incoming_name", ""))
		if incoming_name.is_empty() or subbed_in.has(incoming_name):
			continue
		for player in y.players:
			if str(player.get("name", "")) != incoming_name:
				continue
			player.apps += 1
			player.fitness = maxi(40, int(player.fitness) - 5)
			var sub_rating := clampf(6.2 + int(scorers.get(incoming_name, 0)) * 0.8 + rng.randf_range(-0.4, 0.4), 4.0, 10.0)
			lines.append("Substitute: %s on for %s (%.1f)" % [incoming_name, str(substitution.get("outgoing_name", "Player")), sub_rating])
			subbed_in[incoming_name] = true
			break
	y.reports.push_front(lines)
	y.reports.resize(mini(y.reports.size(), 10))
	return lines

# Runs once per new day. Returns inbox messages.
static func daily(y: Dictionary, day: int) -> Array:
	var messages := []
	for p in y.players:
		var focus := int(y.focus)
		var rest := day % 7 in [0, 6]
		var change: int = 8 if rest or focus == 0 else [-1, -3][focus - 1]
		change += [0, -2, 4][int(p.plan)]
		p.fitness = clampi(int(p.fitness) + change, 40, 100)
		if p.injury > 0:
			p.injury -= 1
			continue
		var growth: float = [0.0, 0.04, 0.07][focus] + [0.0, 0.03, -0.01][int(p.plan)] + (0.04 if p.loan > 0 else 0.0)
		if p.fitness > 60 and p.ability < p.potential and randf() < growth:
			p.ability += 1
		if p.loan > 0:
			p.loan -= 1
			if p.loan == 0:
				note(p, day, "Returned from loan, ability %d" % p.ability)
				messages.append("%s is back from loan." % p.name)
	for s in y.scouting.duplicate():
		if day >= s.due:
			y.scouting.erase(s)
			for i in 3:
				y.found.push_front(prospect(POSITIONS.pick_random(), int(s.region) * 3))
			y.found.resize(mini(y.found.size(), 8))
			upgrade(y)
			messages.append("%s scouting report: 3 new prospects." % REGIONS[int(s.region)][0])
	for p in y.trials.duplicate():
		if day >= p.due:
			y.trials.erase(p)
			p.erase("due")
			y.players.append(p)
			note(p, day, "Joined after a trial")
			messages.append("%s passed the trial and joined the academy." % p.name)
	return messages

static func new_season(y: Dictionary) -> void:
	for p in y.players:
		p.age += 1
		p.goals = 0
		p.apps = 0
		p.loan = 0
		p.contract -= 1
	y.players = y.players.filter(func(p): return p.age < 19 and p.contract > 0)
	while y.players.size() < 16:
		y.players.append(prospect(POSITIONS.pick_random()))
	for row in y.table:
		row.merge({"p": 0, "pts": 0, "gd": 0}, true)
	y.round = 0
	y.budget += 4000
	upgrade(y)
