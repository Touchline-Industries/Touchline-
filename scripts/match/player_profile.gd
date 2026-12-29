extends RefCounted
## Normalizes a player's football attributes for the simulation.
## Missing attributes use conservative defaults until league data is mapped.
static func build(player_name: String, team: int, shirt: int, attributes: Dictionary = {}) -> Dictionary:
	var is_goalkeeper := bool(attributes.get("is_goalkeeper", shirt == 0))
	return {
		"name": player_name if not player_name.is_empty() else ("Home %02d" % (shirt + 1) if team == 0 else "Away %02d" % (shirt + 1)),
		"team": team,
		"shirt": shirt + 1,
		"is_goalkeeper": is_goalkeeper,
		"pace": _rating(attributes, "pace", 50),
		"passing": _rating(attributes, "passing", 50),
		"shooting": _rating(attributes, "shooting", 50),
		"defending": _rating(attributes, "defending", 50),
		"keeping": _rating(attributes, "keeping", 65 if is_goalkeeper else 15),
		"stamina": _rating(attributes, "stamina", 65),
		"composure": _rating(attributes, "composure", 50),
		"vision": _rating(attributes, "vision", 50),
		"decisions": _rating(attributes, "decisions", 50),
		"teamwork": _rating(attributes, "teamwork", 50),
		"first_touch": _rating(attributes, "first_touch", 50),
		"off_the_ball": _rating(attributes, "off_the_ball", 50),
		"work_rate": _rating(attributes, "work_rate", 50),
		"aggression": _rating(attributes, "aggression", 50),
		"marking": _rating(attributes, "marking", 50),
		"positioning": _rating(attributes, "positioning", 50),
		"dribbling": _rating(attributes, "dribbling", 50),
		"agility": _rating(attributes, "agility", 50),
		"balance": _rating(attributes, "balance", 50)
	}

static func _rating(attributes: Dictionary, key: String, fallback: int) -> int:
	return clampi(int(attributes.get(key, fallback)), 1, 99)
