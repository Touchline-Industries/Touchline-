extends RefCounted
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchState := preload("res://scripts/match/match_state.gd")
const BallModel := preload("res://scripts/match/ball.gd")
const Movement := preload("res://scripts/match/movement.gd")
const Possession := preload("res://scripts/match/possession.gd")
const TeamBrain := preload("res://scripts/match/team_brain.gd")
const Finishing := preload("res://scripts/match/finishing.gd")
const Endurance := preload("res://scripts/match/endurance.gd")
const MatchLaws := preload("res://scripts/match/match_laws.gd")
const STEP_SECONDS := 0.1
const VALID_PHASES := ["kickoff", "first_half", "half_time", "second_half", "full_time"]
var _rng := RandomNumberGenerator.new()
var _state: MatchState
var _completed := false

func _init(setup: Dictionary = {}, seed_value: int = 1) -> void:
	_rng.seed = seed_value
	_state = MatchState.new()
	_state.seed_value = seed_value
	var prepared: Dictionary = setup
	if not prepared.has("players"):
		prepared = MatchSetup.build(setup.get("teams", []), seed_value)
	_state.players = prepared.get("players", []).duplicate(true)
	_state.teams = prepared.get("teams", []).duplicate(true)
	for player in _state.players:
		player["home_position"] = player.get("position", Vector2(52.5, 34.0))
	if _state.players.size() > 9:
		var kickoff_player: Dictionary = _state.players[9]
		kickoff_player["position"] = Vector2(52.5, 34.0)
		kickoff_player["velocity"] = Vector2.ZERO
		_state.players[9] = kickoff_player
	_state.ball = BallModel.create()

func step(capture_snapshot: bool = true) -> Dictionary:
	if _completed:
		return snapshot() if capture_snapshot else {} if capture_snapshot else {}
	var phase_before_commands := _state.phase
	_apply_commands()
	if _completed:
		return snapshot() if capture_snapshot else {}
	_state.tick += 1
	_state.elapsed_seconds = float(_state.tick) * STEP_SECONDS
	if _state.phase == "half_time" and phase_before_commands == "half_time":
		_state.players = Endurance.halftime_recovery(_state.players)
		_state.phase = "second_half"
		_state.last_event = "half_time"
		return snapshot() if capture_snapshot else {}
	if _state.restart_timer > 0.0:
		_state.restart_timer = maxf(0.0, _state.restart_timer - STEP_SECONDS)
		if _state.restart_timer <= 0.0:
			_state.ball["in_play"] = true
			_state.ball.erase("restart")
			_state.possession_team = _state.restart_team
			_state.possession_player = _nearest_player_for_team(_state.restart_team, _state.ball.get("position", Vector2(52.5, 34.0)))
			_state.possession_elapsed = 0.0
		return snapshot() if capture_snapshot else {}
	if _state.phase == "first_half" or _state.phase == "second_half":
		_state.players = Endurance.advance(_state.players, STEP_SECONDS, true)
		var brain: Dictionary = TeamBrain.calculate(_state.players, _state.ball, _state.possession_team, _state.teams)
		_state.offside_team = int(brain.offside_team)
		_state.offside_players = brain.offside_players.duplicate()
		_state.offside_lines = brain.offside_lines.duplicate(true)
		var moved: Dictionary = Movement.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, STEP_SECONDS, brain.targets)
		_state.players = moved.players
		_state.ball = moved.ball
		var possession: Dictionary = Possession.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, _state.possession_elapsed, STEP_SECONDS, _state.teams)
		_state.ball = possession.ball
		_state.possession_team = int(possession.possession_team)
		_state.possession_player = int(possession.possession_player)
		_state.possession_elapsed = float(possession.possession_elapsed)
		var carrier_index := _state.possession_team * 11 + _state.possession_player
		if carrier_index >= 0 and carrier_index < _state.players.size():
			var foul: Dictionary = MatchLaws.resolve_foul(_state.players, carrier_index, _rng)
			if not foul.is_empty():
				_state.fouls[int(foul.team)] = int(_state.fouls.get(int(foul.team), 0)) + 1
				if str(foul.card) != "none":
					_state.cards.append(foul.duplicate(true))
				_state.players = MatchLaws.stage_restart(_state.players, {"team": foul.team, "position": foul.position})
				_state.ball = MatchLaws.restart_ball({"type": "free_kick", "team": foul.team, "position": foul.position})
				_state.restart_timer = 2.0
				_state.restart_team = int(foul.team)
				_state.possession_team = -1
				_state.possession_player = -1
				_state.last_event = "foul"
				return snapshot() if capture_snapshot else {}
		var action: Dictionary = Finishing.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, _state.possession_elapsed, _rng)
		_state.ball = action.ball
		_state.possession_team = int(action.possession_team)
		_state.possession_player = int(action.possession_player)
		_state.possession_elapsed = float(action.possession_elapsed)
		_state.last_event = str(action.event)
		var scoring_team_for_kickoff := 0
		for scoring_team in action.goals:
			_state.goals[int(scoring_team)] = int(_state.goals.get(int(scoring_team), 0)) + int(action.goals[scoring_team])
			if int(action.goals[scoring_team]) > 0:
				scoring_team_for_kickoff = int(scoring_team)
		if str(action.event) == "goal":
			var kickoff_team := 1 - scoring_team_for_kickoff
			var kickoff_restart := {"type": "kickoff", "team": kickoff_team, "position": Vector2(52.5, 34.0)}
			_state.players = MatchLaws.stage_restart(_state.players, kickoff_restart)
			_state.ball = MatchLaws.restart_ball(kickoff_restart)
			_state.restart_timer = 2.0
			_state.restart_team = kickoff_team
			_state.possession_team = -1
			_state.possession_player = -1
		else:
			var restart: Dictionary = MatchLaws.detect_restart(_state.ball, _state.possession_team)
			if not restart.is_empty():
				_state.players = MatchLaws.stage_restart(_state.players, restart)
				_state.ball = MatchLaws.restart_ball(restart)
				_state.restart_timer = 2.0
				_state.restart_team = int(restart.team)
				_state.possession_team = -1
				_state.possession_player = -1
				_state.last_event = str(restart.type)
	return snapshot() if capture_snapshot else {}

func _nearest_player_for_team(team: int, point: Vector2) -> int:
	var best_index := 0
	var best_distance := INF
	for i in _state.players.size():
		if int(_state.players[i].get("team", -1)) != team:
			continue
		var d := Vector2(_state.players[i].get("position", point)).distance_to(point)
		if d < best_distance:
			best_distance = d
			best_index = int(_state.players[i].get("shirt", 1)) - 1
	return best_index

func queue_command(command: Dictionary) -> bool:
	var kind := str(command.get("type", ""))
	if kind == "set_phase":
		if str(command.get("phase", "")) not in VALID_PHASES:
			return false
	elif kind == "set_tactics":
		var team := int(command.get("team", -1))
		if team < 0 or team > 1 or not (command.get("tactics", {}) is Dictionary):
			return false
	else:
		return false
	_state.pending_commands.append(command.duplicate(true))
	return true

func _apply_commands() -> void:
	for command in _state.pending_commands:
		if str(command.get("type", "")) == "set_phase":
			_state.phase = str(command.phase)
			if _state.phase == "full_time":
				_completed = true
		elif str(command.get("type", "")) == "set_tactics":
			var team := int(command.team)
			var tactics: Dictionary = command.tactics.duplicate(true)
			if team >= 0 and team < _state.teams.size():
				var sheet: Dictionary = _state.teams[team]
				sheet["tactic"] = tactics
				_state.teams[team] = sheet
	_state.pending_commands.clear()

func snapshot() -> Dictionary:
	return _state.snapshot()

func result() -> Dictionary:
	return {"completed": _completed, "phase": _state.phase, "elapsed_seconds": _state.elapsed_seconds, "home_goals": int(_state.goals.get(0, 0)), "away_goals": int(_state.goals.get(1, 0))}
