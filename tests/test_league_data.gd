extends RefCounted
## Every league file the game ships must load and hold what career.gd reads.
const Career := preload("res://scripts/career.gd")
var runner

func test_league_files_exist() -> void:
	runner.check(Career.league_files().size() > 0, "no league files in res://data")

func test_every_league_file_has_clubs_with_players() -> void:
	for file in Career.league_files():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file))
		runner.check(parsed is Dictionary and parsed.has("clubs"), "%s: no clubs list" % file)
		if not (parsed is Dictionary and parsed.has("clubs")):
			continue
		runner.check(parsed.clubs.size() >= 2, "%s: fewer than 2 clubs" % file)
		for club in parsed.clubs:
			for key in ["name", "club_rating", "players"]:
				runner.check(club.has(key), "%s: club missing %s" % [file, key])
			runner.check(club.get("players", []).size() >= 11, "%s: %s has fewer than 11 players" % [file, club.get("name", "?")])
			for p in club.get("players", []):
				runner.check(p.has("name") and p.has("position") and p.has("overall"), "%s: player missing name/position/overall" % file)
