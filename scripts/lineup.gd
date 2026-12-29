extends HBoxContainer
## Premium tactical lineup sheet: drawn football pitch, formation-positioned
## player cards with shirt number, position, surname, EA FC OVR and role/RL.
## Click a card to pick/swap a player and instruction; drag it to reposition.
signal changed
const Academy := preload("res://scripts/academy.gd")
const Tactics := preload("res://scripts/tactics.gd")
const PitchView := preload("res://scripts/ui/pitch_lineup_view.gd")
const UI := preload("res://scripts/ui/ui_theme.gd")

var store: Dictionary
var players: Array
var club_color := Color(UI.ACCENT)
var slot := -1
var drag := -1
var moved := false
var role_box := OptionButton.new()
var list := ItemList.new()
var pitch := Panel.new()
var pitch_canvas := PitchView.new()
var cards_layer := Control.new()

func setup(team: Dictionary, squad: Array, accent_color: Color = Color(UI.ACCENT)) -> void:
	store = team
	players = squad.duplicate()
	club_color = accent_color
	players.sort_custom(func(a, b): return int(a.get("overall", 0)) > int(b.get("overall", 0)))

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)

	# Drawn tactical pitch container
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("0d1c16")
	frame.set_corner_radius_all(12)
	frame.set_border_width_all(1)
	frame.border_color = Color(UI.BORDER_SUBTLE)
	pitch.add_theme_stylebox_override("panel", frame)
	pitch.size_flags_horizontal = SIZE_EXPAND_FILL
	pitch.size_flags_stretch_ratio = 1.65
	pitch.clip_contents = true
	add_child(pitch)

	pitch_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pitch.add_child(pitch_canvas)

	cards_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cards_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	pitch.add_child(cards_layer)

	# Tactical sidebar
	var side_card := PanelContainer.new()
	side_card.size_flags_horizontal = SIZE_EXPAND_FILL
	side_card.add_theme_stylebox_override("panel", UI.box(UI.BG_CARD, 14, 12, 12, UI.BORDER_SUBTLE, 1))
	add_child(side_card)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	side_card.add_child(side)

	UI.label(side, "TEAM INSTRUCTIONS", 13, UI.ACCENT, true)
	var orders := GridContainer.new()
	orders.columns = 2
	orders.add_theme_constant_override("h_separation", 6)
	orders.add_theme_constant_override("v_separation", 6)
	side.add_child(orders)
	for key in Tactics.TEAM:
		var order := Button.new()
		order.text = "%s: %s" % [key.capitalize(), Tactics.TEAM[key][int(store.tactic[key])]]
		order.size_flags_horizontal = SIZE_EXPAND_FILL
		order.add_theme_font_size_override("font_size", 12)
		order.pressed.connect(func():
			store.tactic[key] = (int(store.tactic[key]) + 1) % 3
			store.familiar = maxi(0, int(store.familiar) - 1)
			changed.emit())
		orders.add_child(order)

	for role in Tactics.ROLES:
		role_box.add_item("Role: " + role)
	role_box.disabled = true
	role_box.item_selected.connect(func(i):
		if slot >= 0:
			store.roles[slot] = Tactics.ROLES[i]
			store.familiar = maxi(0, int(store.familiar) - 1)
			changed.emit())
	side.add_child(role_box)

	var fam_row := HBoxContainer.new()
	fam_row.add_theme_constant_override("separation", 8)
	side.add_child(fam_row)
	UI.label(fam_row, "FAMILIARITY", 11, UI.TEXT_MUTED, true)
	var fam_bar := ProgressBar.new()
	fam_bar.max_value = 10
	fam_bar.value = int(store.familiar)
	fam_bar.show_percentage = false
	fam_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fam_bar.custom_minimum_size.y = 8
	fam_row.add_child(fam_bar)
	UI.label(fam_row, "%d/10" % int(store.familiar), 11, UI.ACCENT_BRIGHT, true)

	UI.label(side, "SQUAD PICKER", 13, UI.ACCENT, true)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.item_selected.connect(_choose)
	list.add_item("Click a player card to assign or edit role.")
	list.add_item("Drag any outfield card to adjust shape.")
	list.add_item("RL = Robotic Learning (tactical reliability).")
	side.add_child(list)

	pitch.resized.connect(_draw_shirts)
	_draw_shirts.call_deferred()

func _find_player(player_name: String) -> Dictionary:
	for p in players:
		if str(p.get("name", "")) == player_name:
			return p
	return {}

# The pitch is drawn attacking upwards.
func _place(card: Control, k: int) -> void:
	var s: Array = store.slots[k]
	card.position = Vector2(float(s[1]) * pitch.size.x, (1.0 - (float(s[0]) * 1.08 + 0.06)) * pitch.size.y) - card.size * 0.5

func _draw_shirts() -> void:
	for child in cards_layer.get_children():
		child.queue_free()
	var formation_pos: Array = Academy.FORMATIONS.get(store.formation, [])
	for k in 11:
		var name: String = str(store.xi[k])
		var clean := name.trim_suffix(" Jr")
		var surname := clean.get_slice(" ", clean.get_slice_count(" ") - 1) if not name.is_empty() else "EMPTY"
		var pos_tag := str(formation_pos[k]) if k < formation_pos.size() else ""
		var info := _find_player(name)
		var ovr := int(info.get("overall", 0))
		var role: String = str(store.roles[k])
		var rl := Tactics.follow(name, int(store.familiar), Tactics.base_learning(store, name)) if not name.is_empty() else 0

		var card := Button.new()
		card.size = Vector2(104, 54)
		card.clip_text = true
		var selected := (k == slot)
		var card_bg := Color("101b25") if not name.is_empty() else Color("0d161d")
		var style := StyleBoxFlat.new()
		style.bg_color = card_bg
		style.set_corner_radius_all(8)
		style.set_border_width_all(2 if selected else 1)
		style.border_color = Color(UI.ACCENT_BRIGHT) if selected else (Color(UI.GOLD) if k == 0 else club_color)
		style.content_margin_left = 4
		style.content_margin_right = 4
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		var hover := style.duplicate()
		hover.bg_color = Color("1a2a38")
		hover.border_color = Color(UI.ACCENT_BRIGHT)
		card.add_theme_stylebox_override("normal", style)
		card.add_theme_stylebox_override("hover", hover)
		card.add_theme_stylebox_override("pressed", hover)
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		card.text = ""

		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.add_theme_constant_override("separation", 1)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)

		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top_row)
		var num_lbl := Label.new()
		num_lbl.text = "#%d %s" % [k + 1, pos_tag]
		num_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		num_lbl.add_theme_font_size_override("font_size", 10)
		num_lbl.add_theme_color_override("font_color", Color(UI.GOLD if k == 0 else UI.TEXT_SECONDARY))
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(num_lbl)
		if ovr > 0:
			var ovr_lbl := Label.new()
			ovr_lbl.text = str(ovr)
			ovr_lbl.add_theme_font_override("font", UI.display_font())
			ovr_lbl.add_theme_font_size_override("font_size", 11)
			ovr_lbl.add_theme_color_override("font_color", Color(UI.rating_color(ovr)))
			ovr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_row.add_child(ovr_lbl)

		var name_lbl := Label.new()
		name_lbl.text = surname.to_upper()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.add_theme_font_override("font", UI.display_font())
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color", Color(UI.TEXT_PRIMARY if not name.is_empty() else UI.TEXT_MUTED))
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(name_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = role if role != "Balanced" else ("RL %d" % rl if not name.is_empty() else "Click to pick")
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.add_theme_font_size_override("font_size", 9)
		sub_lbl.add_theme_color_override("font_color", Color(UI.ACCENT if role != "Balanced" else UI.TEXT_MUTED))
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sub_lbl)

		_place(card, k)
		card.gui_input.connect(_drag.bind(k, card))
		cards_layer.add_child(card)

func _drag(event: InputEvent, k: int, card: Button) -> void:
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
			_place(card, k)

func _pick(k: int) -> void:
	slot = k
	role_box.disabled = k == 0
	role_box.selected = maxi(0, Tactics.ROLES.find(store.roles[k]))
	list.clear()
	list.add_item("(leave empty)")
	list.set_item_metadata(0, "")
	for p in players:
		var pname := str(p.get("name", ""))
		var pos := str(p.get("position", ""))
		var ovr := int(p.get("overall", 0))
		var i := list.add_item("%s  %d  %s  (RL %d)%s" % [pos, ovr, pname, Tactics.follow(pname, int(store.familiar), Tactics.base_learning(store, pname)), "  ★" if pname in store.xi else ""])
		list.set_item_metadata(i, pname)
	_draw_shirts()

func _choose(i: int) -> void:
	if slot < 0:
		return
	var chosen: String = str(list.get_item_metadata(i))
	var old: int = store.xi.find(chosen)
	if not chosen.is_empty() and old >= 0:
		store.xi[old] = store.xi[slot]
	store.xi[slot] = chosen
	_draw_shirts()
	changed.emit()
