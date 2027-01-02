extends Control
## Snapshot-only renderer for the deterministic replacement match engine.
const FIELD := Vector2(105.0, 68.0)
var previous: Dictionary = {}
var current: Dictionary = {}
var interpolation := 1.0
var colors := [Color("ef6258"), Color("55a8ed")]
var font: Font
func _ready() -> void:
	custom_minimum_size = Vector2(560, 360)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	font = load("res://assets/BarlowCondensed-Bold.ttf") as Font if ResourceLoader.exists("res://assets/BarlowCondensed-Bold.ttf") else ThemeDB.fallback_font
func set_snapshot(snapshot: Dictionary) -> void:
	previous = current if not current.is_empty() else snapshot
	current = snapshot
	queue_redraw()

func set_interpolation(alpha: float) -> void:
	interpolation = clampf(alpha, 0.0, 1.0)
	queue_redraw()

func _interpolated_position(before: Dictionary, after: Dictionary) -> Vector2:
	var a: Vector2 = before.get("position", after.get("position", Vector2(52.5, 34.0)))
	var b: Vector2 = after.get("position", a)
	return a.lerp(b, interpolation)
func _at(point: Vector2) -> Vector2:
	var margin := Vector2(24.0, 20.0)
	var available := size - margin * 2.0
	var scale := minf(available.x / FIELD.x, available.y / FIELD.y)
	var pitch_size := FIELD * scale
	return (size - pitch_size) * 0.5 + point * scale
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("111a1c"))
	var a := _at(Vector2.ZERO)
	var b := _at(FIELD)
	var rect := Rect2(a, b - a)
	draw_rect(rect, Color("236b45"))
	var stripe := rect.size.x / 14.0
	for i in 14:
		if i % 2 == 0:
			draw_rect(Rect2(a.x + stripe * i, a.y, stripe + 1.0, rect.size.y), Color(1, 1, 1, 0.035))
	var line := Color(1, 1, 1, 0.72)
	draw_rect(rect, line, false, 2.0)
	draw_line(_at(Vector2(52.5, 0)), _at(Vector2(52.5, 68)), line, 2.0)
	draw_arc(_at(Vector2(52.5, 34)), rect.size.y * 0.145, 0.0, TAU, 48, line, 2.0)
	draw_circle(_at(Vector2(52.5, 34)), 3.0, line)
	for x in [0.0, 88.5]:
		draw_rect(Rect2(_at(Vector2(x, 13.8)), _at(Vector2(x + 16.5, 54.2)) - _at(Vector2(x, 13.8))), line, false, 2.0)
	for x in [0.0, 99.5]:
		draw_rect(Rect2(_at(Vector2(x, 24.8)), _at(Vector2(x + 5.5, 43.2)) - _at(Vector2(x, 24.8))), Color(1, 1, 1, 0.6), false, 1.5)
	var players: Array = current.get("players", [])
	var carrier_team := int(current.get("possession_team", -1))
	var carrier_shirt := int(current.get("possession_player", -1))
	for player_index in players.size():
		var player: Dictionary = players[player_index]
		var team := int(player.get("team", 0))
		var shirt := int(player.get("shirt", 0))
		var before_players: Array = previous.get("players", [])
		var before_player: Dictionary = before_players[player_index] if player_index >= 0 and player_index < before_players.size() else player
		var p := _at(_interpolated_position(before_player, player))
		var radius := maxf(7.0, rect.size.x / FIELD.x * 1.05)
		draw_circle(p + Vector2(1.5, 2.5), radius, Color(0, 0, 0, 0.35))
		var fill: Color = Color("f4d35e") if bool(player.get("is_goalkeeper", false)) else colors[clampi(team, 0, 1)]
		draw_circle(p, radius, fill)
		draw_arc(p, radius, 0.0, TAU, 24, Color("f4f2e9"), 1.4)
		draw_string(font, p + Vector2(-radius, 4.5), str(shirt), HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 12, Color("172023"))
		if team == carrier_team and shirt == carrier_shirt + 1:
			draw_arc(p, radius + 4.0, 0.0, TAU, 28, Color("fff0a6"), 2.0)
			var player_name := str(player.get("name", ""))
			if not player_name.is_empty():
				draw_string(font, p + Vector2(-55, -radius - 7), player_name, HORIZONTAL_ALIGNMENT_CENTER, 110, 14, Color.WHITE)
	var ball: Dictionary = current.get("ball", {})
	var previous_ball: Dictionary = previous.get("ball", ball)
	var ball_point := _at(_interpolated_position(previous_ball, ball))
	draw_circle(ball_point + Vector2(1, 2), 5.5, Color(0, 0, 0, 0.4))
	draw_circle(ball_point, 4.5, Color("fffdf2"))
	draw_arc(ball_point, 4.5, 0.0, TAU, 16, Color("172023"), 1.0)
