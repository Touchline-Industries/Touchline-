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
