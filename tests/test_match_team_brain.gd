extends RefCounted
const TeamBrain := preload("res://scripts/match/team_brain.gd")
var runner

func test_goalkeeper_moves_to_claim_reachable_through_ball() -> void:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var position := Vector2(50.0 + float(shirt), 12.0 + float(shirt) * 4.0) if team == 0 else Vector2(80.0 + float(shirt) * 0.5, 12.0 + float(shirt) * 4.0)
			if team == 0 and shirt == 0:
				position = Vector2(8.0, 34.0)
			if team == 1 and shirt == 1:
				position = Vector2(31.0, 34.0)
			players.append({
				"team": team,
				"shirt": shirt + 1,
				"position": position,
				"home_position": position,
				"velocity": Vector2.ZERO,
				"pace": 85,
				"decisions": 85,
				"positioning": 85,
				"stamina": 90,
				"stamina_current": 100,
				"is_goalkeeper": shirt == 0
			})
	var ball := {"position": Vector2(18.0, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = TeamBrain.calculate(players, ball, -1, [{}, {}])
	var keeper_target: Vector2 = result.targets[0]
	runner.check(keeper_target.distance_to(ball.position) < 0.1, "the goalkeeper should sweep toward a dangerous loose ball when favoured in the race")

func test_goalkeeper_keeps_goal_position_when_attacker_wins_race() -> void:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var position := Vector2(50.0 + float(shirt), 12.0 + float(shirt) * 4.0) if team == 0 else Vector2(80.0 + float(shirt) * 0.5, 12.0 + float(shirt) * 4.0)
			if team == 0 and shirt == 0:
				position = Vector2(8.0, 34.0)
			if team == 1 and shirt == 1:
				position = Vector2(23.0, 34.0)
			players.append({
				"team": team,
				"shirt": shirt + 1,
				"position": position,
				"home_position": position,
				"velocity": Vector2.ZERO,
				"pace": 85,
				"decisions": 85,
				"positioning": 85,
				"stamina": 90,
				"stamina_current": 100,
				"is_goalkeeper": shirt == 0
			})
	var ball := {"position": Vector2(18.0, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = TeamBrain.calculate(players, ball, -1, [{}, {}])
	var keeper_target: Vector2 = result.targets[0]
	runner.check(keeper_target.distance_to(ball.position) > 1.0, "the goalkeeper should protect the goal when the attacker is likely to arrive first")


func test_only_first_defender_forces_press_from_distance() -> void:
	var players := _pressing_test_players(23.0)
	var ball := {"position": Vector2(50.0, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = TeamBrain.calculate(players, ball, 1, [{}, {}], -1, 0)
	var first_target: Vector2 = result.targets[1]
	var second_target: Vector2 = result.targets[2]
	runner.check(first_target.distance_to(ball.position) < 5.0, "the closest defender should initiate pressure")
	runner.check(second_target.distance_to(ball.position) > 10.0, "the second defender should preserve cover instead of automatically joining the press")

func test_second_defender_can_join_when_close_and_supported() -> void:
	var players := _pressing_test_players(6.0)
	players[1]["position"] = Vector2(48.0, 34.0)
	players[1]["home_position"] = Vector2(48.0, 34.0)
	# Add nearby defensive support so committing a second player is covered.
	players[3]["position"] = Vector2(43.0, 39.0)
	players[3]["home_position"] = Vector2(43.0, 39.0)
	players[4]["position"] = Vector2(42.0, 29.0)
	players[4]["home_position"] = Vector2(42.0, 29.0)
	var ball := {"position": Vector2(50.0, 34.0), "velocity": Vector2.ZERO, "in_play": true}
	var result: Dictionary = TeamBrain.calculate(players, ball, 1, [{}, {}], -1, 0)
	var second_target: Vector2 = result.targets[2]
	runner.check(second_target.distance_to(ball.position) < 8.0, "a nearby supported second defender should be allowed to press")

func _pressing_test_players(second_defender_distance: float) -> Array:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var position := Vector2(70.0 + float(shirt), 8.0 + float(shirt) * 4.5) if team == 0 else Vector2(85.0 + float(shirt), 8.0 + float(shirt) * 4.5)
			if team == 0 and shirt == 0:
				position = Vector2(4.0, 34.0)
			elif team == 0 and shirt == 1:
				position = Vector2(38.0, 34.0)
			elif team == 0 and shirt == 2:
				position = Vector2(50.0 - second_defender_distance, 34.0)
			elif team == 1 and shirt == 0:
				position = Vector2(50.0, 34.0)
			players.append({
				"team": team, "shirt": shirt + 1, "position": position,
				"home_position": position, "velocity": Vector2.ZERO,
				"pace": 85, "decisions": 85, "positioning": 85,
				"defending": 85, "work_rate": 85, "teamwork": 85,
				"marking": 85, "aggression": 85, "composure": 85,
				"stamina": 90, "stamina_current": 100,
				"is_goalkeeper": shirt == 0
			})
	return players

func test_pressing_assignments_survive_small_nearest_player_changes() -> void:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var x := 20.0 + float(shirt) if team == 0 else 60.0 + float(shirt)
			var position := Vector2(x, 34.0 + float(shirt % 3))
			players.append({"team": team, "shirt": shirt + 1, "position": position, "home_position": position, "velocity": Vector2.ZERO, "pace": 65, "is_goalkeeper": shirt == 0})
	var ball := {"position": Vector2(50.0, 34.0), "velocity": Vector2.ZERO}
	var first: Dictionary = TeamBrain.calculate(players, ball, 0, [{}, {}])
	var original: Array = first.pressers[1].duplicate()
	players[16].position = Vector2(59.5, 34.0)
	var second: Dictionary = TeamBrain.calculate(players, ball, 0, [{}, {}])
	var retained := true
	for index in original:
		if not second.pressers[1].has(index):
			retained = false
	runner.check(original.size() == 4, "default defending press should select four players")
	runner.check(retained, "small distance changes should not constantly replace assigned pressers")

func test_support_assignments_survive_small_distance_changes() -> void:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var x := 35.0 + float(shirt) if team == 0 else 80.0 + float(shirt)
			var position := Vector2(x, 20.0 + float(shirt) * 2.0)
			players.append({"team": team, "shirt": shirt + 1, "position": position, "home_position": position, "velocity": Vector2.ZERO, "pace": 65, "is_goalkeeper": shirt == 0})
	var first: Array = TeamBrain._stable_supporters(players, 0, 9, Vector2(50.0, 34.0), 3)
	var replacement_index := 6
	players[replacement_index].position = Vector2(49.0, 34.0)
	var second: Array = TeamBrain._stable_supporters(players, 0, 9, Vector2(50.0, 34.0), 3)
	var retained := true
	for index in first:
		if not second.has(index):
			retained = false
	runner.check(first.size() == 3, "three supporting runners should be selected")
	runner.check(retained, "small positional changes should not constantly replace supporting runners")

func test_marking_assignment_has_hysteresis_for_small_utility_changes() -> void:
	var players: Array = []
	for team in 2:
		for shirt in 11:
			var position := Vector2(10.0 + float(shirt), 60.0) if team == 0 else Vector2(95.0 + float(shirt), 60.0)
			players.append({
				"team": team, "shirt": shirt + 1, "position": position,
				"home_position": position, "velocity": Vector2.ZERO,
				"marking": 70, "positioning": 70, "decisions": 70,
				"stamina_current": 100, "is_goalkeeper": shirt == 0
			})
	players[1].position = Vector2(45.0, 33.0)
	players[2].position = Vector2(45.0, 35.0)
	players[12].position = Vector2(50.0, 34.0)
	var first: Dictionary = TeamBrain._assign_marks(players, 1, [], Vector2(50.0, 34.0))
	var original_mark := int(first.get(12, -1))
	players[2].position = Vector2(46.0, 35.0)
	var second: Dictionary = TeamBrain._assign_marks(players, 1, [], Vector2(50.0, 34.0))
	runner.check(original_mark == 1, "initial equal-utility marking should choose the first equivalent attacker")
	runner.check(int(second.get(12, -1)) == original_mark, "a small utility change should not make a defender abandon their existing mark")
