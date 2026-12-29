extends RefCounted
## Temporary Exhibition Match Mode backend.
## Reads clubs and players directly from Touchline's existing EA FC 26 database.
## Completely independent of Career saves, standings, academy, or transfers.
## Remove this file and scripts/ui/exhibition_screen.gd when retiring test mode.

const Academy := preload("res://scripts/academy.gd")
const Tactics := preload("res://scripts/tactics.gd")

const FEATURED_CLUB_NAMES := [
	"Liverpool",
	"Real Madrid",
	"FC Barcelona",
	"Manchester City",
	"Manchester United",
	"Arsenal",
	"FC Bayern München",
	"Paris Saint-Germain",
	"Juventus",
	"Inter",
	"AC Milan",
	"Atlético de Madrid"
]

var _clubs: Array = []
var _leagues: Array = []
var _loaded := false

func load_database() -> void:
	if _loaded:
		return
	_clubs.clear()
	_leagues.clear()
	var files: Array = Array(DirAccess.get_files_at("res://data")).filter(func(f): return str(f).ends_with("_eafc26.json"))
	files.sort()
	for file in files:
		var path := "res://data/" + str(file)
		var raw := FileAccess.get_file_as_string(path)
		if raw.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(raw)
		if not (parsed is Dictionary):
			continue
		var league_name := str(parsed.get("league", str(file).trim_suffix("_eafc26.json").replace("_", " ").capitalize()))
		if not _leagues.has(league_name):
			_leagues.append(league_name)
		for entry in parsed.get("clubs", []):
			if not (entry is Dictionary):
				continue
			var club: Dictionary = entry.duplicate(true)
			club["source_file"] = str(file)
			club["league"] = str(club.get("league", league_name))
			_clubs.append(club)
	_leagues.sort()
	_loaded = true

func clubs() -> Array:
	load_database()
	return _clubs

func leagues() -> Array:
	load_database()
	return _leagues

func featured_clubs() -> Array:
	load_database()
	var found: Array = []
	for wanted in FEATURED_CLUB_NAMES:
		for c in _clubs:
			if str(c.get("name", "")) == wanted:
				found.append(c)
				break
	return found

func missing_featured_clubs() -> Array:
	load_database()
	var missing: Array = []
	for wanted in FEATURED_CLUB_NAMES:
		var exists := false
		for c in _clubs:
			if str(c.get("name", "")) == wanted:
				exists = true
				break
		if not exists:
			missing.append(wanted)
	return missing

func filter_clubs(league_filter: String = "", query: String = "") -> Array:
	load_database()
	var q := query.strip_edges().to_lower()
	var result: Array = []
	for c in _clubs:
		if not league_filter.is_empty() and league_filter != "All Leagues" and str(c.get("league", "")) != league_filter:
			continue
		if not q.is_empty():
			var haystack := "%s %s %s" % [str(c.get("name", "")), str(c.get("league", "")), str(c.get("country", ""))]
			if not q in haystack.to_lower():
				continue
		result.append(c)
	result.sort_custom(func(a, b):
		var ra := int(a.get("club_rating", 0))
		var rb := int(b.get("club_rating", 0))
		if ra != rb:
			return ra > rb
		return str(a.get("name", "")) < str(b.get("name", "")))
	return result

static func squad_summary(club: Dictionary) -> Dictionary:
	var roster: Array = club.get("players", [])
	var counts := {"GK": 0, "DEF": 0, "MID": 0, "FWD": 0}
	var total_ovr := 0
	for p in roster:
		total_ovr += int(p.get("overall", 50))
		var pos := str(p.get("position", "")).to_upper()
		if pos == "GK":
			counts["GK"] += 1
		elif pos in ["CB", "LB", "RB", "LWB", "RWB"]:
			counts["DEF"] += 1
		elif pos in ["CDM", "CM", "CAM", "LM", "RM"]:
			counts["MID"] += 1
		else:
			counts["FWD"] += 1
	var avg_ovr := int(round(float(total_ovr) / float(maxi(1, roster.size()))))
	var top := roster.duplicate()
	top.sort_custom(func(a, b): return int(a.get("overall", 0)) > int(b.get("overall", 0)))
	return {
		"count": roster.size(),
		"avg_ovr": avg_ovr,
		"club_rating": int(club.get("club_rating", avg_ovr)),
		"counts": counts,
		"top_players": top.slice(0, 5)
	}

static func _player_attributes(player: Dictionary) -> Dictionary:
	var detail: Dictionary = player.get("attributes", {})
	var is_gk := str(player.get("position", "")).to_upper() == "GK"
	return {
		"pace": int(player.get("pace", detail.get("Sprint Speed", player.get("overall", 50)))),
		"passing": int(player.get("passing", detail.get("Short Passing", player.get("overall", 50)))),
		"shooting": int(player.get("shooting", detail.get("Finishing", player.get("overall", 50)))),
		"defending": int(player.get("defending", detail.get("Def Awareness", player.get("overall", 50)))),
		"stamina": int(player.get("stamina", detail.get("Stamina", player.get("physicality", 65)))),
		"keeping": int(detail.get("GK Reflexes", detail.get("GK Diving", 65 if is_gk else 15))),
		"composure": int(detail.get("Composure", player.get("overall", 50))),
		"is_goalkeeper": is_gk
	}

static func select_starting_xi(club: Dictionary) -> Array:
	var roster: Array = club.get("players", []).duplicate()
	roster.sort_custom(func(a, b): return int(a.get("overall", 0)) > int(b.get("overall", 0)))
	var selected: Array = []
	for p in roster:
		if str(p.get("position", "")).to_upper() == "GK":
			selected.append(p)
			break
	for p in roster:
		if selected.size() >= 11:
			break
		if not selected.has(p):
			selected.append(p)
	return selected.slice(0, 11)

static func build_match_sheet(club: Dictionary, formation: String = "4-3-3", tactic_override: Dictionary = {}) -> Dictionary:
	var form := formation if Academy.FORMATIONS.has(formation) else "4-3-3"
	var selected := select_starting_xi(club)
	var roster: Array = club.get("players", [])
	var names: Array = []
	var attributes: Array = []
	for p in selected:
		names.append(str(p.get("name", "Player")))
		attributes.append(_player_attributes(p))
	while names.size() < 11:
		names.append("Reserve %d" % (names.size() + 1))
		attributes.append({})
	var bench: Array = []
	for p in roster:
		if selected.has(p) or bench.size() >= 9:
			continue
		bench.append({
			"name": str(p.get("name", "Substitute")),
			"attributes": _player_attributes(p),
			"role": "Balanced",
			"learn": 70
		})
	var tactic := {"width": 1, "line": 1, "press": 1, "tempo": 1, "passing": 1}
	for k in tactic.keys():
		if tactic_override.has(k):
			tactic[k] = clampi(int(tactic_override[k]), 0, 2)
	return {
		"slots": Tactics.slots(form),
		"roles": range(11).map(func(_i): return "Balanced"),
		"names": names,
		"learn": range(11).map(func(_i): return 70),
		"tactic": tactic,
		"attributes": attributes,
		"bench": bench
	}

static func build_live_match(home_club: Dictionary, away_club: Dictionary, seed_value: int, options: Dictionary = {}) -> Dictionary:
	var home_formation := str(options.get("home_formation", "4-3-3"))
	var away_formation := str(options.get("away_formation", "4-3-3"))
	var home_tactic: Dictionary = options.get("home_tactic", {})
	var away_tactic: Dictionary = options.get("away_tactic", {})
	var home_sheet := build_match_sheet(home_club, home_formation, home_tactic)
	var away_sheet := build_match_sheet(away_club, away_formation, away_tactic)
	var safe_seed := maxi(1, seed_value)
	return {
		"engine_match": true,
		"exhibition": true,
		"pending_result": false,
		"teams": [home_sheet, away_sheet],
		"home": str(home_club.get("name", "Home")),
		"away": str(away_club.get("name", "Away")),
		"home_badge": str(home_club.get("badge_text", "")),
		"away_badge": str(away_club.get("badge_text", "")),
		"home_league": str(home_club.get("league", "")),
		"away_league": str(away_club.get("league", "")),
		"home_rating": int(home_club.get("club_rating", 0)),
		"away_rating": int(away_club.get("club_rating", 0)),
		"home_formation": home_formation,
		"away_formation": away_formation,
		"seed": safe_seed,
		"user_team": 0
	}

static func empty_stats(live: Dictionary) -> Dictionary:
	return {
		"home": str(live.get("home", "Home")),
		"away": str(live.get("away", "Away")),
		"home_badge": str(live.get("home_badge", "")),
		"away_badge": str(live.get("away_badge", "")),
		"home_league": str(live.get("home_league", "")),
		"away_league": str(live.get("away_league", "")),
		"home_rating": int(live.get("home_rating", 0)),
		"away_rating": int(live.get("away_rating", 0)),
		"home_goals": 0,
		"away_goals": 0,
		"possession_ticks": [0, 0],
		"shots": [0, 0],
		"shots_on_target": [0, 0],
		"passes_attempted": [0, 0],
		"passes_completed": [0, 0],
		"tackles": [0, 0],
		"fouls": [0, 0],
		"corners": [0, 0],
		"yellow_cards": [0, 0],
		"red_cards": [0, 0],
		"goal_scorers": [],
		"cards": [],
		"substitution_log": [],
		"seed": int(live.get("seed", 1)),
		"exhibition": bool(live.get("exhibition", false))
	}

static func finalize_stats(base_stats: Dictionary, sim_state: Dictionary, sim_result: Dictionary) -> Dictionary:
	var out := base_stats.duplicate(true)
	out["home_goals"] = int(sim_result.get("home_goals", 0))
	out["away_goals"] = int(sim_result.get("away_goals", 0))
	out["goal_scorers"] = sim_result.get("goal_scorers", []).duplicate(true)
	out["substitution_log"] = sim_result.get("substitution_log", []).duplicate(true)
	var fouls: Dictionary = sim_state.get("fouls", {0: 0, 1: 0})
	out["fouls"] = [int(fouls.get(0, 0)), int(fouls.get(1, 0))]
	var cards: Array = sim_state.get("cards", []).duplicate(true)
	out["cards"] = cards
	var yc := [0, 0]
	var rc := [0, 0]
	for card in cards:
		var t := clampi(int(card.get("offender_team", 0)), 0, 1)
		if str(card.get("card", "")) == "red":
			rc[t] += 1
		elif str(card.get("card", "")) == "yellow":
			yc[t] += 1
	out["yellow_cards"] = yc
	out["red_cards"] = rc
	return out
