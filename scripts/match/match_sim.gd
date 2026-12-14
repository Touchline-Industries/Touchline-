extends RefCounted
## Deterministic, renderer-independent match simulation foundation.
const MatchSetup := preload("res://scripts/match/match_setup.gd")
const MatchState := preload("res://scripts/match/match_state.gd")
const BallModel := preload("res://scripts/match/ball.gd")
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
	_state.ball = BallModel.create()
	_state.possession_team = 0
	_state.possession_player = 9

## Advances exactly one simulation tick (100 ms), independent of render frame rate.
func step() -> Dictionary:
	if _completed:
		return snapshot()
	_apply_commands()
	_state.tick += 1
	_state.elapsed_seconds = float(_state.tick) * STEP_SECONDS
	return snapshot()

## Commands are queued and applied at the next fixed simulation tick.
## Phase 1 intentionally supports only explicit match-phase changes.
func queue_command(command: Dictionary) -> bool:
	if str(command.get("type", "")) != "set_phase":
		return false
	if str(command.get("phase", "")) not in VALID_PHASES:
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
	return {
		"completed": _completed,
		"phase": _state.phase,
		"elapsed_seconds": _state.elapsed_seconds,
		"home_goals": 0,
		"away_goals": 0
	}
