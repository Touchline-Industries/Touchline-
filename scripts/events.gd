extends RefCounted
## What your work changes, and the few big moments that build reputation.
const Academy := preload("res://scripts/academy.gd")

static func gain(c, amount: int, why: String) -> void:
	c.data.rep = clampi(int(c.data.rep) + amount, 0, 100)
	c.mail("%s (%+d reputation)" % [why, amount])

# quality: 6 flawless, 4 passed, 0 failed.
static func task(c, quality: int) -> void:
	var y: Dictionary = c.data.youth
	var great := quality == 6
	if quality == 0:
		c.mail("The task went badly. Nothing came of it today.")
	else:
		match c.role():
			"Kit Staff":
				c.data.boost = minf(2.0, float(c.data.boost) + (1.0 if great else 0.5))
				c.mail("The kit was spot on. The squad is a little sharper for the next match.")
			"Youth Coach":
				var pool: Array = y.players.filter(func(p): return Academy.available(p) and p.ability < p.potential)
				pool.shuffle()
				for p in pool.slice(0, 2 if great else 1):
					p.ability = mini(int(p.potential), int(p.ability) + (2 if great else 1))
					Academy.note(p, int(c.data.day), "Improved in your session, ability %d" % p.ability)
					c.mail("%s improved in your session (ability %d)." % [p.name, p.ability])
			"Scout":
				var p := Academy.prospect(Academy.POSITIONS.pick_random(), 8 if great else 2)
				p.by_you = true
				p.found_at = p.ability
				y.found.push_front(p)
				y.found.resize(mini(y.found.size(), 8))
				Academy.upgrade(y)
				c.mail("You found %s (%s, ability %d). He is on the Scouting page." % [p.name, p.pos, p.ability])
			"Manager":
				c.data.boost = minf(4.0, float(c.data.boost) + (2.0 if great else 1.0))
				c.mail("Training clicked. The first team gets an edge in the next match.")
	c.save()

static func breakout(c, p: Dictionary, amount: int, why: String) -> void:
	if p.get("broke", false):
		return
	p.broke = true
	Academy.note(p, int(c.data.day), "Broke through")
	gain(c, amount, why)

# Players you discovered who have since come on a long way.
static func discoveries(c) -> void:
	for p in c.data.youth.players:
		if p.get("by_you", false) and p.ability >= p.found_at + 6:
			breakout(c, p, 10, "%s, the player you discovered, has broken out" % p.name)

static func after_youth_match(c, goals_before: Dictionary) -> void:
	if c.role() != "Youth Coach":
		return
	for p in c.data.youth.players:
		if p.goals - goals_before.get(p.name, 0) >= 3:
			breakout(c, p, 8, "%s scored a hat-trick and everyone is asking who coaches him" % p.name)
		elif p.ability >= 62 and p.apps >= 4:
			breakout(c, p, 8, "%s has become the talk of the academy under you" % p.name)

# Someone above you is sacked. You get the call if you are close enough.
static func sacking(c) -> void:
	var next := int(c.data.role) + 1
	if next > 3 or c.data.call or c.data.application:
		return
	var odds := 0.05
	if next == 3 and c.standings().find(int(c.data.club)) > c.clubs.size() * 0.66:
		odds = 0.15
	if randf() >= odds:
		return
	var title: String = c.ROLES[next][0]
	var club: Dictionary = c.clubs[int(c.data.club)]
	if int(c.data.rep) >= c.ROLES[next][1] - 15:
		c.data.application = {"file": c.data.league, "club": c.data.club, "name": club.name, "role": next, "due": c.data.day, "chance": 100}
		c.data.call = true
		c.mail("The %s has been sacked. The club are calling you about the job." % title.to_lower())
	else:
		c.mail("The %s has been sacked. You are not yet seen as ready to replace him." % title.to_lower())

# A real situation before a match. The right answer follows from the facts shown.
static func ask(c) -> void:
	var mine: int = int(c.data.club)
	var squad: Array = c.clubs[mine].players.duplicate()
	squad.shuffle()
	var three := squad.slice(0, 3)
	var insight := {}
	match randi() % 3:
		0:
			for game in c.fixtures(int(c.data.round)):
				if mine in game:
					var other: int = game[1] if game[0] == mine else game[0]
					var diff: int = int(c.clubs[mine].club_rating) - int(c.clubs[other].club_rating)
					insight = {"text": "Next up: %s, rated %d. We are rated %d. How should we play?" % [c.clubs[other].name, c.clubs[other].club_rating, c.clubs[mine].club_rating], "options": ["Sit deep", "Stay balanced", "Go at them"], "answer": 2 if diff > 2 else (0 if diff < -2 else 1)}
		1:
			var tired := randi() % 3
			var fit := range(3).map(func(i): return randi_range(55, 68) if i == tired else randi_range(80, 98))
			insight = {"text": "The physio is worried. Who should be rested before he gets hurt?", "options": range(3).map(func(i): return "%s, fitness %d%%" % [three[i].name, fit[i]]), "answer": tired}
		2:
			var best := randi() % 3
			var form := range(3).map(func(i): return randi_range(8, 9) if i == best else randi_range(4, 6))
			insight = {"text": "One place left in the side. Who is in the best form?", "options": range(3).map(func(i): return "%s, last five ratings average %d.%d" % [three[i].name, form[i], randi() % 10]), "answer": best}
	c.data.insight = insight

static func answer(c, choice: int) -> void:
	var good: bool = choice == int(c.data.insight.answer)
	c.data.verdict = good
	c.data.boost = float(c.data.boost) + (2.5 if good else -2.0)
	c.data.insight = {}
	c.mail("The manager took your advice. Match day will show if it works.")
	c.save()

static func after_match(c, won: bool, upset: bool) -> void:
	if c.data.has("verdict"):
		if not c.data.verdict:
			gain(c, -3, "Your advice backfired")
		elif won:
			gain(c, 6, "Your advice worked and the manager is telling people")
		else:
			gain(c, 1, "Your read was right, even without the win")
		c.data.erase("verdict")
	if c.role() == "Manager" and won and upset:
		gain(c, 5, "A win against a much stronger side")
	c.data.boost = 0.0
	c.data.insight = {}
