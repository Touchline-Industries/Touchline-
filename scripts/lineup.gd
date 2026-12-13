extends HBoxContainer
## Team sheet: click a shirt to pick the player and his instruction, drag it to move him.
signal changed
const Academy := preload("res://scripts/academy.gd")
const Tactics := preload("res://scripts/tactics.gd")
var store: Dictionary
var players: Array
var slot := -1
var drag := -1
var moved := false
var role_box := OptionButton.new()
var list := ItemList.new()
var pitch := Panel.new()

func setup(team: Dictionary, squad: Array) -> void:
	store = team
	players = squad.duplicate()
	players.sort_custom(func(a, b): return a.overall > b.overall)

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	var grass := StyleBoxFlat.new()
	grass.bg_color = Color("1f6b43")
	grass.set_border_width_all(2)
	grass.set_corner_radius_all(10)
	pitch.add_theme_stylebox_override("panel", grass)
	pitch.size_flags_horizontal = SIZE_EXPAND_FILL
	pitch.size_flags_stretch_ratio = 1.6
	add_child(pitch)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(side)
	var orders := GridContainer.new()
	orders.columns = 2
	side.add_child(orders)
	for key in Tactics.TEAM:
		var order := Button.new()
		order.text = "%s: %s" % [key.capitalize(), Tactics.TEAM[key][int(store.tactic[key])]]
		order.size_flags_horizontal = SIZE_EXPAND_FILL
		order.pressed.connect(func():
			store.tactic[key] = (int(store.tactic[key]) + 1) % 3
			store.familiar = maxi(0, int(store.familiar) - 1)
			changed.emit())
		orders.add_child(order)
	for role in Tactics.ROLES:
		role_box.add_item("Instruction: " + role)
	role_box.disabled = true
	role_box.item_selected.connect(func(i):
		store.roles[slot] = Tactics.ROLES[i]
		store.familiar = maxi(0, int(store.familiar) - 1)
		changed.emit())
	side.add_child(role_box)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.item_selected.connect(_choose)
	list.add_item("Click a shirt. Drag it to move him.")
	list.add_item("Robotic Learning (RL) = how reliably this player follows your instructions.")
	list.add_item("Practice with this plan: %d/10" % store.familiar)
	side.add_child(list)
	pitch.resized.connect(_draw_shirts)
	_draw_shirts.call_deferred()

# The pitch is drawn attacking upwards.
func _place(shirt: Control, k: int) -> void:
	var s: Array = store.slots[k]
	shirt.position = Vector2(s[1] * pitch.size.x, (1.0 - (s[0] * 1.08 + 0.06)) * pitch.size.y) - shirt.size / 2

func _draw_shirts() -> void:
	for child in pitch.get_children():
		child.queue_free()
	for k in 11:
		var name: String = store.xi[k]
		var clean := name.trim_suffix(" Jr")
		var shirt := Button.new()
		var role: String = store.roles[k]
		shirt.text = "%s\n%s" % [clean.get_slice(" ", clean.get_slice_count(" ") - 1) if name else Academy.FORMATIONS[store.formation][k], role if role != "Balanced" else ("RL %d" % Tactics.follow(name, int(store.familiar), Tactics.base_learning(store, name)) if name else "+")]
		shirt.clip_text = true
		shirt.add_theme_font_size_override("font_size", 12)
		shirt.size = Vector2(92, 42)
		_place(shirt, k)
		shirt.gui_input.connect(_drag.bind(k, shirt))
		pitch.add_child(shirt)

func _drag(event: InputEvent, k: int, shirt: Button) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag = k
			moved = false
		elif drag == k:
			drag = -1
			if moved:
				store.familiar = maxi(0, int(store.familiar) - 1)
				changed.emit()
			else:
				_pick(k)
	elif event is InputEventMouseMotion and drag == k and k > 0:
		if event.relative.length() > 1:
			moved = true
			var at := pitch.get_local_mouse_position() / pitch.size
			store.slots[k] = [clampf((1.0 - at.y - 0.06) / 1.08, 0.1, 0.82), clampf(at.x, 0.07, 0.93)]
			_place(shirt, k)

func _pick(k: int) -> void:
	slot = k
	role_box.disabled = k == 0
	role_box.selected = Tactics.ROLES.find(store.roles[k])
	list.clear()
	list.add_item("(leave empty)")
	list.set_item_metadata(0, "")
	for p in players:
		var i := list.add_item("%s  %s  %d   RL %d%s" % [p.position, p.name, p.overall, Tactics.follow(p.name, int(store.familiar), Tactics.base_learning(store, p.name)), "  (in)" if p.name in store.xi else ""])
		list.set_item_metadata(i, p.name)

func _choose(i: int) -> void:
	if slot < 0:
		return
	var chosen: String = list.get_item_metadata(i)
	var old: int = store.xi.find(chosen)
	if chosen and old >= 0:
		store.xi[old] = store.xi[slot]
	store.xi[slot] = chosen
	_draw_shirts()
	changed.emit()
