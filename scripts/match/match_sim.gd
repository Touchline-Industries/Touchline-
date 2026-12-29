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
var _last_possession_team := -1

func _init(setup: Dictionary = {}, seed_value: int = 1) -> void:
	_rng.seed = seed_value
	_state = MatchState.new()
	_state.seed_value = seed_value
	var prepared: Dictionary = setup
	if not prepared.has("players"):
		prepared = MatchSetup.build(setup.get("teams", []), seed_value)
	_state.players = prepared.get("players", []).duplicate(true)
	_state.teams = prepared.get("teams", []).duplicate(true)
	_state.bench = prepared.get("bench", [[], []]).duplicate(true)
	while _state.bench.size() < 2:
		_state.bench.append([])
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
		return snapshot() if capture_snapshot else {}
	_state.events_this_tick.clear()
	var phase_before_commands := _state.phase
	_apply_commands()
	if _completed:
		return snapshot() if capture_snapshot else {}
	_state.tick += 1
	_state.elapsed_seconds = float(_state.tick) * STEP_SECONDS
	if _state.phase == "half_time" and phase_before_commands == "half_time":
		_state.players = Endurance.halftime_recovery(_state.players)
		_state.phase = "second_half"
		_record_event("half_time")
		return snapshot() if capture_snapshot else {}
	if _state.restart_timer > 0.0:
		_state.restart_timer = maxf(0.0, _state.restart_timer - STEP_SECONDS)
		if _state.restart_timer <= 0.0:
			# A restart breaks the previous possession phase; do not trigger a
			# false counterpress from the team that held the ball before it.
			_last_possession_team = -1
			var restart_type := str(_state.ball.get("restart", ""))
			if restart_type == "penalty":
				var penalty_team := _state.restart_team
				var taker := _nearest_player_for_team(penalty_team, _state.ball.get("position", Vector2(52.5, 34.0)))
				var outcome: Dictionary = MatchLaws.resolve_penalty(_state.players, penalty_team, taker, _rng)
				if bool(outcome.get("goal", false)):
					_state.goals[penalty_team] = int(_state.goals.get(penalty_team, 0)) + 1
					var scorer_index := penalty_team * 11 + taker
					if scorer_index >= 0 and scorer_index < _state.players.size():
						var scorer: Dictionary = _state.players[scorer_index]
						_state.goal_scorers.append({"team": penalty_team, "shirt": taker + 1, "name": str(scorer.get("name", "Player")), "minute": int(_state.elapsed_seconds / 60.0)})
					_record_event("goal")
					var kickoff_team := 1 - penalty_team
					var kickoff := {"type": "kickoff", "team": kickoff_team, "position": Vector2(52.5, 34.0)}
					_state.players = MatchLaws.stage_restart(_state.players, kickoff)
					_state.ball = MatchLaws.restart_ball(kickoff)
					_state.restart_timer = 2.0
					_state.restart_team = kickoff_team
					_state.possession_team = -1
					_state.possession_player = -1
					_state.possession_elapsed = 0.0
				elif str(outcome.get("event", "")) == "save":
					_record_event("save")
					var keeper_team := 1 - penalty_team
					var keeper_index := keeper_team * 11
					var keeper_position: Vector2 = _state.players[keeper_index].get("position", Vector2(52.5, 34.0))
					_state.ball = {"position": keeper_position, "velocity": Vector2.ZERO, "height": 0.0, "in_play": true}
					_state.possession_team = keeper_team
					_state.possession_player = 0
					_state.possession_elapsed = 0.0
				else:
					_record_event("miss")
					var defending_team := 1 - penalty_team
					var goal_kick := {"type": "goal_kick", "team": defending_team, "position": Vector2(5.5 if defending_team == 0 else 99.5, 34.0)}
					_state.players = MatchLaws.stage_restart(_state.players, goal_kick)
					_state.ball = MatchLaws.restart_ball(goal_kick)
					_state.restart_timer = 2.0
					_state.restart_team = defending_team
					_state.possession_team = -1
					_state.possession_player = -1
					_state.possession_elapsed = 0.0
			else:
				_state.ball["in_play"] = true
				_state.ball.erase("restart")
				_state.possession_team = _state.restart_team
				_state.possession_player = _nearest_player_for_team(_state.restart_team, _state.ball.get("position", Vector2(52.5, 34.0)))
				_state.possession_elapsed = 0.0
		return snapshot() if capture_snapshot else {}
	if _state.phase == "first_half" or _state.phase == "second_half":
		_state.players = Endurance.advance(_state.players, STEP_SECONDS, true)
		var transition_team := _last_possession_team if _last_possession_team >= 0 and _state.possession_team >= 0 and _last_possession_team != _state.possession_team else -1
		var brain: Dictionary = TeamBrain.calculate(_state.players, _state.ball, _state.possession_team, _state.teams, transition_team, _state.possession_player)
		if _state.possession_team >= 0:
			_last_possession_team = _state.possession_team
		_state.offside_team = int(brain.offside_team)
		_state.offside_players = brain.offside_players.duplicate()
		_state.offside_lines = brain.offside_lines.duplicate(true)
		var moved: Dictionary = Movement.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, STEP_SECONDS, brain.targets)
		_state.players = moved.players
		_state.ball = moved.ball
		var possession: Dictionary = Possession.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, _state.possession_elapsed, STEP_SECONDS, _state.teams, _rng)
		_state.ball = possession.ball
		_state.possession_team = int(possession.possession_team)
		_state.possession_player = int(possession.possession_player)
		_state.possession_elapsed = float(possession.possession_elapsed)
		if possession.has("offside"):
			var offside_data: Dictionary = possession.offside
			var attacking_team := int(offside_data.get("team", -1))
			var restart_team := 1 - attacking_team
			var restart_position: Vector2 = Vector2(offside_data.get("position", _state.ball.get("position", Vector2(52.5, 34.0))))
			var offside_restart := {"type": "offside", "team": restart_team, "position": restart_position}
			_state.players = MatchLaws.stage_restart(_state.players, offside_restart)
			_state.ball = MatchLaws.restart_ball(offside_restart)
			_state.restart_timer = 2.0
			_state.restart_team = restart_team
			_state.possession_team = -1
			_state.possession_player = -1
			_state.possession_elapsed = 0.0
			_record_event("offside", {"team": attacking_team, "restart_team": restart_team})
			return snapshot() if capture_snapshot else {}
		var carrier_index := _state.possession_team * 11 + _state.possession_player
		var finishing_team := _state.possession_team
		var finishing_player := _state.possession_player
		var action: Dictionary = Finishing.advance(_state.players, _state.ball, _state.possession_team, _state.possession_player, _state.possession_elapsed, _rng)
		# A foul is only possible as part of an actual tackle challenge, not on
		# every 100 ms tick that happens to find an opponent nearby.
		if str(action.event) == "tackle" and carrier_index >= 0 and carrier_index < _state.players.size():
			var foul: Dictionary = MatchLaws.resolve_foul(_state.players, carrier_index, _rng, true)
			if not foul.is_empty():
				_state.fouls[int(foul.team)] = int(_state.fouls.get(int(foul.team), 0)) + 1
				if str(foul.card) != "none":
					var card_record: Dictionary = foul.duplicate(true)
					card_record["minute"] = int(_state.elapsed_seconds / 60.0)
					var offender_index := int(foul.offender_index)
					if offender_index >= 0 and offender_index < _state.players.size():
						card_record["offender_name"] = str(_state.players[offender_index].get("name", "Player"))
						card_record["offender_team"] = int(_state.players[offender_index].get("team", 1))
					_state.cards.append(card_record)
				var restart_type := "penalty" if MatchLaws.is_penalty_area(int(foul.team), Vector2(foul.position)) else "free_kick"
				var restart_position: Vector2 = MatchLaws.penalty_spot(int(foul.team)) if restart_type == "penalty" else Vector2(foul.position)
				var restart := {"type": restart_type, "team": int(foul.team), "position": restart_position}
				_state.players = MatchLaws.stage_restart(_state.players, restart)
				_state.ball = MatchLaws.restart_ball(restart)
				_state.restart_timer = 2.0
				_state.restart_team = int(foul.team)
				_state.possession_team = -1
				_state.possession_player = -1
				_record_event("penalty" if restart_type == "penalty" else "foul")
				return snapshot() if capture_snapshot else {}
		if str(action.event) == "goal":
			var scorer_index := finishing_team * 11 + finishing_player
			if scorer_index >= 0 and scorer_index < _state.players.size():
				var scorer: Dictionary = _state.players[scorer_index]
				_state.goal_scorers.append({"team": finishing_team, "shirt": finishing_player + 1, "name": str(scorer.get("name", "Player")), "minute": int(_state.elapsed_seconds / 60.0)})
		_state.ball = action.ball
		_state.possession_team = int(action.possession_team)
		_state.possession_player = int(action.possession_player)
		_state.possession_elapsed = float(action.possession_elapsed)
		_record_event(str(action.event), action.get("event_data", {}))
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
				_record_event(str(restart.type))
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
	if _completed:
		return false
	var kind := str(command.get("type", ""))
	if kind == "set_phase":
		if str(command.get("phase", "")) not in VALID_PHASES:
			return false
	elif kind == "set_tactics":
		var team := int(command.get("team", -1))
		if team < 0 or team > 1 or not (command.get("tactics", {}) is Dictionary):
			return false
	elif kind == "substitute":
		if _state.phase not in ["first_half", "half_time", "second_half"]:
			return false
		var team := int(command.get("team", -1))
		var off_shirt := int(command.get("off_shirt", 0))
		var bench_index := int(command.get("bench_index", -1))
		if team < 0 or team > 1 or off_shirt < 1 or off_shirt > 11:
			return false
		if team >= _state.bench.size():
			return false
		var queued_substitutions := 0
		for pending in _state.pending_commands:
			if str(pending.get("type", "")) == "substitute" and int(pending.get("team", -1)) == team:
				queued_substitutions += 1
		if int(_state.substitutions.get(team, 0)) + queued_substitutions >= 5:
			return false
		if bench_index < 0 or bench_index >= _state.bench[team].size() - queued_substitutions:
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
		elif str(command.get("type", "")) == "substitute":
			var team := int(command.team)
			var active_index := team * 11 + int(command.off_shirt) - 1
			var bench_index := int(command.bench_index)
			if active_index >= 0 and active_index < _state.players.size() and team < _state.bench.size() and bench_index < _state.bench[team].size():
				var outgoing: Dictionary = _state.players[active_index]
				var incoming: Dictionary = _state.bench[team][bench_index].duplicate(true)
				incoming["team"] = team
				incoming["shirt"] = int(outgoing.get("shirt", int(command.off_shirt)))
				incoming["id"] = int(outgoing.get("id", active_index))
				incoming["position"] = outgoing.get("position", Vector2(52.5, 34.0))
				incoming["home_position"] = outgoing.get("home_position", incoming["position"])
				incoming["velocity"] = Vector2.ZERO
				incoming["role"] = str(outgoing.get("role", "Balanced"))
				_state.substitution_log.append({
					"team": team,
					"minute": int(_state.elapsed_seconds / 60.0),
					"outgoing_name": str(outgoing.get("name", "Player")),
					"incoming_name": str(incoming.get("name", "Substitute")),
					"shirt": int(outgoing.get("shirt", int(command.off_shirt)))
				})
				_state.players[active_index] = incoming
				_state.bench[team].remove_at(bench_index)
				_state.substitutions[team] = int(_state.substitutions.get(team, 0)) + 1
				_record_event("substitution")
	_state.pending_commands.clear()

func _record_event(event_name: String, event_data: Dictionary = {}) -> void:
	_state.last_event = event_name
	if not event_name.is_empty():
		_state.event_sequence += 1
		var record := {
			"sequence": _state.event_sequence,
			"type": event_name,
			"tick": _state.tick,
			"elapsed_seconds": _state.elapsed_seconds
		}
		record.merge(event_data, true)
		_state.events_this_tick.append(record)

func snapshot() -> Dictionary:
	return _state.snapshot()

func result() -> Dictionary:
	return {"completed": _completed, "phase": _state.phase, "elapsed_seconds": _state.elapsed_seconds, "home_goals": int(_state.goals.get(0, 0)), "away_goals": int(_state.goals.get(1, 0)), "goal_scorers": _state.goal_scorers.duplicate(true), "substitution_log": _state.substitution_log.duplicate(true)}
