extends RefCounted
## Team sheet: where each player stands, what he is told, and how well he follows it.
const Academy := preload("res://scripts/academy.gd")
const ROLES := ["Balanced", "Stay back", "Get forward", "Overlap", "Cut inside", "Roam", "Press hard"]
const TEAM := {"width": ["Narrow", "Normal", "Wide"], "line": ["Deep", "Normal", "High"], "press": ["Low", "Medium", "High"], "tempo": ["Slow", "Normal", "Fast"], "passing": ["Short", "Mixed", "Direct"]}

static func slots(formation: String) -> Array:
	var parts := formation.split("-")
	var rows := [int(parts[0]), int(parts[1]), int(parts[2])]
	var out := [[0.05, 0.5]]
	for r in 3:
		for i in rows[r]:
			out.append([[0.22, 0.45, 0.7][r], (i + 1.0) / (rows[r] + 1)])
	return out

static func ensure(store: Dictionary) -> void:
	store.merge({"tactic": {"width": 1, "line": 1, "press": 1, "tempo": 1, "passing": 1}, "slots": slots(store.get("formation", "4-3-3")), "roles": ["Balanced", "Balanced", "Balanced", "Balanced", "Balanced", "Balanced", "Balanced", "Balanced", "Balanced", "Balanced", "Balanced"], "familiar": 0, "learning_stats": {}})
	if not store.learning_stats is Dictionary:
		store.learning_stats = {}
	for name in store.get("xi", []):
		if name and not store.learning_stats.has(name):
			store.learning_stats[name] = learning(name)

# Persistent player attribute, initialized once and saved with the career.
static func base_learning(store: Dictionary, name: String) -> int:
	if not store.has("learning_stats") or not store.learning_stats is Dictionary:
		store.learning_stats = {}
	if not store.learning_stats.has(name):
		store.learning_stats[name] = learning(name)
	return int(store.learning_stats[name])

# Robotic learning is a game stat made from the player's name; it is not EA data.
static func learning(name: String) -> int:
	return 35 + absi(name.hash()) % 61

# Practice with the same plan adds up to 15.
static func follow(name: String, familiar: int, base := -1) -> int:
	var rating := learning(name) if base < 0 else base
	return mini(99, rating + int(familiar * 1.5))

# A demanding plan helps a side that can follow it and hurts one that cannot.
static func edge(store: Dictionary) -> float:
	var asked := 0
	for value in store.tactic.values():
		asked += absi(int(value) - 1)
	asked += store.roles.filter(func(r): return r != "Balanced").size()
	var total := 0.0
	var count := 0
	for name in store.xi:
		if name:
			total += follow(name, int(store.familiar))
			count += 1
	if not count:
		return 0.0
	return clampf((total / count - 65.0) * minf(asked, 8) * 0.02, -3.0, 3.0)

# What the match view needs to know about one side.
static func sheet(store: Dictionary) -> Dictionary:
	return {"slots": store.slots.duplicate(true), "roles": store.roles.duplicate(), "names": store.xi.duplicate(), "learn": store.xi.map(func(n): return follow(n, int(store.familiar), base_learning(store, n)) if n else 60), "tactic": store.tactic.duplicate()}

static func default_sheet() -> Dictionary:
	var names := []
	names.resize(11)
	names.fill("")
	return {"slots": slots("4-3-3"), "roles": range(11).map(func(_i): return "Balanced"), "names": names, "learn": range(11).map(func(_i): return randi_range(55, 80)), "tactic": {"width": 1, "line": 1, "press": 1, "tempo": 1, "passing": 1}}
