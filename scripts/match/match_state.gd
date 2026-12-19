extends RefCounted
var seed_value: int = 1
var tick: int = 0
var elapsed_seconds: float = 0.0
var phase: String = "kickoff"
var players: Array = []
var teams: Array = []
var bench: Array = [[], []]
var substitutions: Dictionary = {0: 0, 1: 0}
var ball: Dictionary = {}
var possession_team: int = 0
var possession_player: int = 9
var possession_elapsed: float = 0.0
var offside_team: int = -1
var offside_players: Array = []
var offside_lines: Dictionary = {0: 0.0, 1: 0.0}
var goals: Dictionary = {0: 0, 1: 0}
var last_event: String = ""
var event_sequence: int = 0
var events_this_tick: Array = []
var restart_timer: float = 0.0
var restart_team: int = 0
var fouls: Dictionary = {0: 0, 1: 0}
var cards: Array = []
var goal_scorers: Array = []
var substitution_log: Array = []
var pending_commands: Array = []

func snapshot() -> Dictionary:
	return {"seed": seed_value, "tick": tick, "elapsed_seconds": elapsed_seconds, "phase": phase, "players": players.duplicate(true), "teams": teams.duplicate(true), "bench": bench.duplicate(true), "substitutions": substitutions.duplicate(true), "ball": ball.duplicate(true), "possession_team": possession_team, "possession_player": possession_player, "possession_elapsed": possession_elapsed, "offside_team": offside_team, "offside_players": offside_players.duplicate(), "offside_lines": offside_lines.duplicate(true), "goals": goals.duplicate(true), "last_event": last_event, "event_sequence": event_sequence, "events_this_tick": events_this_tick.duplicate(true), "restart_timer": restart_timer, "restart_team": restart_team, "fouls": fouls.duplicate(true), "cards": cards.duplicate(true), "goal_scorers": goal_scorers.duplicate(true), "substitution_log": substitution_log.duplicate(true)}
