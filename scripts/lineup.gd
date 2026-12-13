extends HBoxContainer
## Build your own XI: click a shirt, then pick a player.
signal changed
const Academy := preload("res://scripts/academy.gd")
var formation: String
var xi: Array
var players: Array
var slot := -1
var list := ItemList.new()
var pitch := Panel.new()

func setup(f: String, chosen: Array, squad: Array) -> void:
	formation = f
	xi = chosen
	players = squad.duplicate()
	players.sort_custom(func(a, b): return a.overall > b.overall)

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	var grass := StyleBoxFlat.new()
	grass.bg_color = Color("1f6b43")
	grass.border_color = Color("cfe8d8")
	grass.set_border_width_all(2)
	grass.set_corner_radius_all(10)
	pitch.add_theme_stylebox_override("panel", grass)
	pitch.size_flags_horizontal = SIZE_EXPAND_FILL
	pitch.size_flags_stretch_ratio = 1.7
	add_child(pitch)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.item_selected.connect(_choose)
	add_child(list)
	list.add_item("Click a position on the pitch")
	list.set_item_disabled(0, true)
	pitch.resized.connect(_draw_shirts)
	_draw_shirts.call_deferred()

func _draw_shirts() -> void:
	for child in pitch.get_children():
		child.queue_free()
	var index := 0
	var parts := formation.split("-")
	var rows := [1, int(parts[0]), int(parts[1]), int(parts[2])]
	for r in 4:
		for c in rows[r]:
			var shirt := Button.new()
			var position: String = Academy.FORMATIONS[formation][index]
			shirt.text = position + "\n" + (xi[index].trim_suffix(" Jr").get_slice(" ", xi[index].trim_suffix(" Jr").get_slice_count(" ") - 1) if xi[index] else "+")
			shirt.clip_text = true
			shirt.add_theme_font_size_override("font_size", 13)
			shirt.size = Vector2(94, 46)
			shirt.position = Vector2(pitch.size.x * (c + 1.0) / (rows[r] + 1) - 47, pitch.size.y * [0.86, 0.63, 0.38, 0.12][r] - 23)
			shirt.pressed.connect(_pick.bind(index))
			pitch.add_child(shirt)
			index += 1

func _pick(index: int) -> void:
	slot = index
	list.clear()
	list.add_item("(leave empty)")
	list.set_item_metadata(0, "")
	for p in players:
		var i := list.add_item("%s  %s  %d%s" % [p.position, p.name, p.overall, "  (in XI)" if p.name in xi else ""])
		list.set_item_metadata(i, p.name)

func _choose(i: int) -> void:
	if slot < 0:
		return
	var chosen: String = list.get_item_metadata(i)
	var old := xi.find(chosen)
	if chosen and old >= 0:
		xi[old] = xi[slot]
	xi[slot] = chosen
	_draw_shirts()
	changed.emit()
