extends RefCounted
## Unified Touchline visual design system.
## Original dark stadium-obsidian palette with floodlight-emerald and gold accents.
## Safe font loading falls back cleanly when optional TTF assets are absent.

const BG_BASE := "0b1117"
const BG_ELEVATED := "111a23"
const BG_CARD := "172330"
const BG_CARD_ALT := "1b2a39"
const BG_CARD_HOVER := "223447"
const BG_INPUT := "0f1821"
const BORDER_SUBTLE := "283a4d"
const BORDER_STRONG := "385068"

const ACCENT := "37d6a8"
const ACCENT_BRIGHT := "96f2d7"
const ACCENT_DARK := "08241c"
const GOLD := "f4c95d"
const DANGER := "ef6258"
const INFO := "55a8ed"

const TEXT_PRIMARY := "f2f6fa"
const TEXT_SECONDARY := "9db0c4"
const TEXT_MUTED := "687d92"

const FONT_DISPLAY := "res://assets/BarlowCondensed-Bold.ttf"
const FONT_BODY := "res://assets/Barlow-Medium.ttf"

static func safe_font(path: String) -> Font:
	return load(path) as Font if ResourceLoader.exists(path) else ThemeDB.fallback_font

static func display_font() -> Font:
	return safe_font(FONT_DISPLAY)

static func body_font() -> Font:
	return safe_font(FONT_BODY)

static func box(bg_hex: String, pad_x: int = 14, pad_y: int = 12, radius: int = 10, border_hex: String = "", border_w: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(bg_hex)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	if border_w > 0 and not border_hex.is_empty():
		s.set_border_width_all(border_w)
		s.border_color = Color(border_hex)
	return s

static func accent_card_style(bg_hex: String = BG_CARD, accent_hex: String = ACCENT, side: String = "top", thickness: int = 3, radius: int = 12, pad: int = 16) -> StyleBoxFlat:
	var s := box(bg_hex, pad, pad, radius, BORDER_SUBTLE, 1)
	if side == "left":
		s.border_width_left = thickness
		s.border_color = Color(BORDER_SUBTLE)
	elif side == "bottom":
		s.border_width_bottom = thickness
	else:
		s.border_width_top = thickness
	if side == "left":
		# StyleBoxFlat uses a single border color; use crisp accent edge for focused cards.
		s.border_color = Color(accent_hex)
		s.set_border_width_all(0)
		s.border_width_left = thickness
	elif side == "top":
		s.border_color = Color(accent_hex)
		s.set_border_width_all(0)
		s.border_width_top = thickness
	elif side == "bottom":
		s.border_color = Color(accent_hex)
		s.set_border_width_all(0)
		s.border_width_bottom = thickness
	return s

static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 14
	t.set_color("font_color", "Label", Color(TEXT_PRIMARY))
	t.set_stylebox("panel", "PanelContainer", box(BG_ELEVATED, 16, 14, 12, BORDER_SUBTLE, 1))
	t.set_stylebox("normal", "Button", box(BG_CARD_ALT, 14, 9, 8, BORDER_SUBTLE, 1))
	t.set_stylebox("hover", "Button", box(BG_CARD_HOVER, 14, 9, 8, ACCENT, 1))
	t.set_stylebox("pressed", "Button", box(BG_CARD_HOVER, 14, 9, 8, ACCENT_BRIGHT, 1))
	t.set_stylebox("disabled", "Button", box(BG_INPUT, 14, 9, 8, BORDER_SUBTLE, 1))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(TEXT_PRIMARY))
	t.set_color("font_hover_color", "Button", Color(ACCENT_BRIGHT))
	t.set_color("font_disabled_color", "Button", Color(TEXT_MUTED))

	for opt_state in [["normal", BG_CARD_ALT, BORDER_SUBTLE], ["hover", BG_CARD_HOVER, ACCENT], ["pressed", BG_CARD_HOVER, ACCENT_BRIGHT], ["disabled", BG_INPUT, BORDER_SUBTLE]]:
		t.set_stylebox(opt_state[0], "OptionButton", box(opt_state[1], 12, 8, 8, opt_state[2], 1))
	t.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	t.set_color("font_color", "OptionButton", Color(TEXT_PRIMARY))

	t.set_stylebox("normal", "LineEdit", box(BG_INPUT, 12, 9, 8, BORDER_SUBTLE, 1))
	t.set_stylebox("focus", "LineEdit", box(BG_INPUT, 12, 9, 8, ACCENT, 1))
	t.set_color("font_color", "LineEdit", Color(TEXT_PRIMARY))
	t.set_color("font_placeholder_color", "LineEdit", Color(TEXT_MUTED))

	t.set_stylebox("panel", "Tree", box(BG_INPUT, 8, 8, 10, BORDER_SUBTLE, 1))
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("selected", "Tree", box(BG_CARD_HOVER, 4, 4, 4, ACCENT, 1))
	t.set_stylebox("selected_focus", "Tree", box(BG_CARD_HOVER, 4, 4, 4, ACCENT, 1))
	for part in ["title_button_normal", "title_button_hover", "title_button_pressed"]:
		t.set_stylebox(part, "Tree", box(BG_CARD, 8, 7, 4))
	t.set_color("font_color", "Tree", Color(TEXT_PRIMARY))
	t.set_color("title_button_color", "Tree", Color(TEXT_SECONDARY))
	t.set_constant("v_separation", "Tree", 8)

	t.set_stylebox("panel", "ItemList", box(BG_INPUT, 6, 6, 10, BORDER_SUBTLE, 1))
	t.set_stylebox("selected", "ItemList", box(BG_CARD_HOVER, 6, 5, 6, ACCENT, 1))
	t.set_stylebox("selected_focus", "ItemList", box(BG_CARD_HOVER, 6, 5, 6, ACCENT, 1))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_color("font_color", "ItemList", Color(TEXT_PRIMARY))
	t.set_constant("v_separation", "ItemList", 6)

	t.set_stylebox("background", "ProgressBar", box(BG_INPUT, 0, 0, 4))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 0, 0, 4))
	return t

static func style_primary_button(button: Button, radius: int = 8) -> void:
	var normal := box(ACCENT, 16, 10, radius)
	var hover := box(ACCENT_BRIGHT, 16, 10, radius)
	var pressed := box("28b88e", 16, 10, radius)
	var disabled := box(BG_CARD, 16, 10, radius, BORDER_SUBTLE, 1)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, Color(ACCENT_DARK))
	button.add_theme_color_override("font_disabled_color", Color(TEXT_MUTED))
	button.add_theme_font_override("font", display_font())

static func label(parent: Node, text: String, size: int = 14, color_hex: String = TEXT_PRIMARY, display: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(color_hex))
	if display or size >= 20:
		l.add_theme_font_override("font", display_font())
	parent.add_child(l)
	return l

static func pill(parent: Node, text: String, bg_hex: String = BG_CARD_HOVER, fg_hex: String = ACCENT_BRIGHT, size: int = 11) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", display_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(fg_hex))
	l.add_theme_stylebox_override("normal", box(bg_hex, 8, 3, 6))
	parent.add_child(l)
	return l

static func club_initials(club_name: String, badge_text: String = "") -> String:
	var clean := badge_text.strip_edges()
	if not clean.is_empty():
		return clean.left(3).to_upper()
	var words: Array = Array(club_name.strip_edges().split(" ", false))
	if words.is_empty():
		return "CLB"
	words.sort_custom(func(a, b): return str(a).length() > str(b).length())
	return str(words[0]).left(3).to_upper()

static func club_color(club_name: String) -> Color:
	var hue := fposmod(float(club_name.hash()) / 997.0, 1.0)
	return Color.from_hsv(hue, 0.58, 0.56)

static func crest(club_name: String, badge_text: String = "", px: int = 52) -> Label:
	## Text-initials placeholder crest (NOT an official club badge).
	var l := Label.new()
	l.text = club_initials(club_name, badge_text)
	l.custom_minimum_size = Vector2(px, px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bg := club_color(club_name)
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(int(px * 0.30))
	s.set_border_width_all(2)
	s.border_color = bg.lightened(0.32)
	l.add_theme_stylebox_override("normal", s)
	l.add_theme_font_override("font", display_font())
	l.add_theme_font_size_override("font_size", maxi(13, int(px * 0.34)))
	l.add_theme_color_override("font_color", Color(TEXT_PRIMARY))
	return l

static func rating_color(ovr: int) -> String:
	if ovr >= 84:
		return GOLD
	if ovr >= 76:
		return ACCENT
	if ovr >= 68:
		return INFO
	return TEXT_SECONDARY

static func backdrop_texture() -> GradientTexture2D:
	## Atmospheric procedural floodlight backdrop (no external stock images).
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("091017"), Color("0f222c"), Color("0b151e")])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(1.0, 1.0)
	return tex

static func fade_in(node: CanvasItem, duration: float = 0.16) -> void:
	node.modulate.a = 0.0
	node.create_tween().tween_property(node, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func add_hover_lift(button: Control) -> void:
	button.mouse_entered.connect(func(): button.create_tween().tween_property(button, "modulate", Color(1.06, 1.06, 1.06, 1.0), 0.10))
	button.mouse_exited.connect(func(): button.create_tween().tween_property(button, "modulate", Color.WHITE, 0.12))
