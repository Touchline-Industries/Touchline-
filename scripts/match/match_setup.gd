extends RefCounted
## Converts existing team sheets into a stable, engine-ready match setup.
const PlayerProfile := preload("res://scripts/match/player_profile.gd")
const FIELD_SIZE := Vector2(105.0, 68.0)
const DEFAULT_TACTIC := {"width": 1, "line": 1, "press": 1, "tempo": 1, "passing": 1}

static func _default_slots() -> Array:
	var slots := [[0.05, 0.5]]
	for row in [[0.22, 4], [0.45, 3], [0.70, 3]]:
		for i in range(int(row[1])):
			slots.append([float(row[0]), (i + 1.0) / (int(row[1]) + 1.0)])
	return slots

static func build(team_sheets: Array, seed_value: int = 1) -> Dictionary:
	var sheets := team_sheets.duplicate(true)
	while sheets.size() < 2:
		sheets.append({})
	var players: Array = []
	var bench: Array = [[], []]
	for team in 2:
		var sheet: Dictionary = sheets[team] if sheets[team] is Dictionary else {}
		var slots: Array = sheet.get("slots", _default_slots())
		var names: Array = sheet.get("names", [])
		var roles: Array = sheet.get("roles", [])
		var learning: Array = sheet.get("learn", [])
		var attributes: Array = sheet.get("attributes", [])
		for shirt in 11:
			var defaults := _default_slots()
			var slot: Array = slots[shirt] if shirt < slots.size() and slots[shirt] is Array else defaults[shirt]
			var attacking_position := Vector2(float(slot[0]), float(slot[1]))
			var position := attacking_position * FIELD_SIZE
			if team == 1:
				position = (Vector2.ONE - attacking_position) * FIELD_SIZE
			var player_name := str(names[shirt]) if shirt < names.size() else ""
			var player_attributes: Dictionary = attributes[shirt] if shirt < attributes.size() and attributes[shirt] is Dictionary else {}
			var profile := PlayerProfile.build(player_name, team, shirt, player_attributes)
			profile["id"] = team * 11 + shirt
			profile["role"] = str(roles[shirt]) if shirt < roles.size() else "Balanced"
			profile["learning"] = clampi(int(learning[shirt]) if shirt < learning.size() else 60, 1, 99)
			profile["position"] = position
			profile["velocity"] = Vector2.ZERO
			players.append(profile)
		var bench_entries: Array = sheet.get("bench", [])
		for bench_index in bench_entries.size():
			var entry: Dictionary = bench_entries[bench_index] if bench_entries[bench_index] is Dictionary else {}
			var bench_attributes: Dictionary = entry.get("attributes", {})
			var bench_profile := PlayerProfile.build(str(entry.get("name", "")), team, 11 + bench_index, bench_attributes)
			bench_profile["id"] = team * 100 + 11 + bench_index
			bench_profile["role"] = str(entry.get("role", "Balanced"))
			bench_profile["learning"] = clampi(int(entry.get("learn", 60)), 1, 99)
			bench_profile["position"] = Vector2(52.5, 34.0)
			bench_profile["velocity"] = Vector2.ZERO
			bench[team].append(bench_profile)
	return {"field_size": FIELD_SIZE, "seed": seed_value, "teams": sheets, "players": players, "bench": bench}
