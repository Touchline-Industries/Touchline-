extends RefCounted
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchState := preload("res://scripts/match/match_state.gd")
const BallModel := preload("res://scripts/match/ball.gd")
const Movement := preload("res://scripts/match/movement.gd")
const Possession := preload("res://scripts/match/possession.gd")
const TeamBrain := preload("res://scripts/match/team_brain.gd")
const Finishing := preload("res://scripts/match/finishing.gd")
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
	_state.ball = BallModel.create()

func step() -> Dictionary:
	if _completed:
		return snapshot()
	_apply_commands()
	if _completed:
		return snapshot()
	_state.tick += 1
	_state.elapsed_seconds = float(_state.tick) * STEP_SECONDS
	if _state.phase == "first_half" or _state.phase == "second_half":
		var brain: Dictionary = TeamBrain.calculate(_state.players, _state.ball, _state.possession_team, _state.teams)
		_state.offside_team = int(brain.offside_team)
		_state.offside_players = brain.offside_players.duplicate()
		_state.offside_lines = brain.offside_lines.duplicate(true)
		var moved: Dictionary = Movement.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, STEP_SECONDS, brain.targets)
		_state.players = moved.players
		_state.ball = moved.ball
		var possession: Dictionary = Possession.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, _state.possession_elapsed, STEP_SECONDS)
		_state.ball = possession.ball
		_state.possession_team = int(possession.possession_team)
		_state.possession_player = int(possession.possession_player)
		_state.possession_elapsed = float(possession.possession_elapsed)
		var action: Dictionary = Finishing.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, _state.possession_elapsed, _rng)
		_state.ball = action.ball
		_state.possession_team = int(action.possession_team)
		_state.possession_player = int(action.possession_player)
		_state.possession_elapsed = float(action.possession_elapsed)
		_state.last_event = str(action.event)
		for scoring_team in action.goals:
			_state.goals[int(scoring_team)] = int(_state.goals.get(int(scoring_team), 0)) + int(action.goals[scoring_team])
	return snapshot()

func queue_command(command: Dictionary) -> bool:
	if str(command.get("type", "")) != "set_phase" or str(command.get("phase", "")) not in VALID_PHASES:
		return false
	_state.pending_commands.append(command.duplicate(true))
	return true

func _apply_commands() -> void:
	for command in _state.pending_commands:
		_state.phase = str(command.phase)
		if _state.phase == "full_time":
			_completed = true
	_state.pending_commands.clear()

func snapshot() -> Dictionary:
	return _state.snapshot()

func result() -> Dictionary:
	return {"completed": _completed, "phase": _state.phase, "elapsed_seconds": _state.elapsed_seconds, "home_goals": int(_state.goals.get(0, 0)), "away_goals": int(_state.goals.get(1, 0))}
