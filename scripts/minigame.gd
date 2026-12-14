extends VBoxContainer
## Twenty daily-task minigames, five per job.
## Each round sets `answer`, the id the player has to press next.
signal finished(reward: int)
signal sound(name: String)

# id: [job, title, how to play, rounds to win, mistakes allowed, seconds per round (0 = none)]
const GAMES := {
	"shirts": ["Kit Staff", "SHIRT ORDER", "Memorise the numbers, then tap them in order.", 3, 0, 10],
	"pairs": ["Kit Staff", "MATCHING KIT", "Find all 8 pairs before time runs out.", 8, 10, 45],
	"laundry": ["Kit Staff", "LAUNDRY RUSH", "Press the basket that matches the shirt colour.", 25, 2, 1.1],
	"oddboot": ["Kit Staff", "ODD BOOT OUT", "One label is different. Find it.", 8, 1, 4],
	"hunt": ["Kit Staff", "PEG HUNT", "Tap 1 to 25 in order.", 25, 2, 35],
	"passing": ["Youth Coach", "PASSING DRILL", "Tap the green team-mate. Never red.", 20, 2, 0.9],
	"cones": ["Youth Coach", "CONE PATTERN", "Watch the cones flash, then repeat. It grows from 3 to 7.", 5, 0, 8],
	"bibs": ["Youth Coach", "BIB CONFUSION", "Press the colour of the INK, not the word.", 18, 2, 1.7],
	"juggle": ["Youth Coach", "KEEPY-UPPIES", "Click the ball each time before it drops.", 15, 2, 1.0],
	"sprint": ["Youth Coach", "SPRINT START", "Press only when it turns GO. Early is a false start.", 6, 1, 0],
	"talent": ["Scout", "SPOT THE TALENT", "Pick the player who matches the brief.", 5, 1, 8],
	"compare": ["Scout", "HEAD TO HEAD", "Which player has the higher total?", 10, 1, 5],
	"report": ["Scout", "REPORT RECALL", "Read the report, then answer from memory.", 5, 1, 7],
	"cups": ["Scout", "FOLLOW THE PROSPECT", "Watch the marked shirt as they swap, then click it.", 4, 1, 6],
	"trend": ["Scout", "GROWTH CURVE", "Which rating comes next?", 6, 1, 10],
	"setpiece": ["Manager", "SET-PIECE TIMING", "Stop the marker in the green zone (button or Space).", 5, 2, 0],
	"shape": ["Manager", "REMEMBER THE SHAPE", "Memorise the marked zones, then tap them all.", 4, 1, 8],
	"budget": ["Manager", "WAGE BUDGET", "Sign players whose wages add up exactly to the budget.", 4, 1, 20],
	"press": ["Manager", "PRESSING TRAP", "Get every zone green. A tap flips it and its neighbours.", 3, 0, 40],
	"offside": ["Manager", "OFFSIDE CALL", "Attack goes right. Is the yellow striker past the last blue defender?", 10, 1, 2.5],
}
const COLOURS := {"RED": Color("e5484d"), "BLUE": Color("3e82f7"), "GREEN": Color("22b573"), "GOLD": Color("e8b423")}

var id := "shirts"
var info := Label.new()
var status := Label.new()
var bar := ProgressBar.new()
var strip := Control.new()
var area := GridContainer.new()
var phase := "intro"
var answer = 0
var round_no := 0
var mistakes := 0
var time_left := 0.0
var time_total := 1.0
var after := Callable()
var list := []
var step := 0
var picked := []
var marker := 0.0
var direction := 1.0
var zone := Vector2.ZERO
var ball := Vector2.ZERO
var total := 0
var buttons := {}

static func pick(job: String, last: String) -> String:
	return GAMES.keys().filter(func(k): return GAMES[k][0] == job and k != last).pick_random()

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	for label in [info, status]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	var g: Array = GAMES[id]
	info.text = "%s\n%s  Win %d, with no more than %d mistake(s)." % [g[1], g[2], g[3], g[4]]
	status.add_theme_font_size_override("font_size", 28)
	bar.show_percentage = false
	bar.max_value = 1
	bar.custom_minimum_size.y = 10
	add_child(bar)
	strip.custom_minimum_size.y = 260 if id in ["juggle", "cups", "offside"] else 70
	strip.visible = false
	strip.draw.connect(_draw_strip)
	strip.gui_input.connect(_strip_input)
	add_child(strip)
	add_child(area)
	var start := _button(self, "Start", "")
	start.button_down.connect(func():
		start.queue_free()
		_setup())

func _button(parent: Node, text: String, key, color := Color.TRANSPARENT) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(80, 54)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	if color.a > 0:
		_paint(button, color)
	if parent == area:
		buttons[key] = button
		button.button_down.connect(_tap.bind(key))
	parent.add_child(button)
	return button

func _paint(button: Button, color: Color) -> void:
	var look := StyleBoxFlat.new()
	look.bg_color = color
	look.set_corner_radius_all(10)
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, look)

func _grid(columns: int, texts: Array, keys := []) -> void:
	area.columns = columns
	for i in texts.size():
		_button(area, str(texts[i]), keys[i] if keys else i)

func _clear() -> void:
	buttons = {}
	for child in area.get_children():
		area.remove_child(child)
		child.queue_free()

func _time(seconds: float) -> void:
	# Give the player a little more thinking time without slowing memory/show
	# animations or the visual rhythm of the minigames.
	var adjusted := seconds * (1.15 if phase == "play" else 1.0)
	time_total = adjusted
	time_left = adjusted

# Display something for a while, then carry on.
func _show(seconds: float, next: Callable) -> void:
	phase = "show"
	after = next
	_time(seconds)

# Games whose board lasts across several taps.
func _setup() -> void:
	match id:
		"pairs":
			list = ["GK", "CB", "LB", "RB", "CM", "LW", "RW", "ST"]
			list += list.duplicate()
			list.shuffle()
			_grid(4, list.map(func(_x): return "?"))
			_time(45)
			phase = "play"
			_pair_answer()
		"hunt":
			var numbers := range(1, 26)
			numbers.shuffle()
			_grid(5, numbers, numbers)
			answer = 1
			_time(35)
			phase = "play"
		_:
			_next()
	_status()

func _status() -> void:
	if phase != "done":
		status.text = "%d / %d     Mistakes %d / %d" % [round_no, GAMES[id][3], mistakes, GAMES[id][4] + 1]

func _next() -> void:
	_clear()
	phase = "play"
	picked = []
	step = 0
	var seconds: float = GAMES[id][5]
	match id:
		"shirts":
			var n := range(1, 31)
			n.shuffle()
			list = n.slice(0, 5 + round_no)
			info.text = "Memorise:  " + "   ".join(list.map(func(x): return str(x)))
			_show(3.5, func():
				info.text = "Now tap them in order"
				var mixed: Array = n.slice(0, 15)
				mixed.shuffle()
				_grid(5, mixed, mixed)
				answer = list[0]
				phase = "play"
				_time(10))
			return
		"laundry":
			var names := COLOURS.keys()
			answer = names.pick_random()
			area.columns = 4
			for name in names:
				_button(area, name + " BASKET", name, COLOURS[name])
			strip.visible = true
			seconds = maxf(0.6, 1.2 - round_no * 0.022)
		"oddboot":
			var odd: Array = [["B8", "88"], ["O0", "00"], ["l1", "11"], ["S5", "55"], ["Z2", "22"]].pick_random()
			answer = randi() % 40
			var cells := range(40).map(func(i): return odd[1] if i == answer else odd[0])
			_grid(8, cells)
		"passing", "talent":
			if id == "passing":
				var spots := range(12)
				spots.shuffle()
				answer = spots[0]
				_grid(4, range(12).map(func(_i): return ""))
				_paint(buttons[answer], COLOURS.GREEN)
				for i in spots.slice(1, 5):
					_paint(buttons[i], COLOURS.RED)
				seconds = maxf(0.5, 1.1 - round_no * 0.033)
			else:
				var stat: String = ["pace", "passing", "shooting"].pick_random()
				var players := []
				for i in 6:
					players.append({"age": randi_range(16, 23), "pace": randi_range(40, 90), "passing": randi_range(40, 90), "shooting": randi_range(40, 90)})
				players[randi() % 6].age = 17
				answer = -1
				for i in 6:
					if players[i].age <= 18 and (answer < 0 or players[i][stat] > players[answer][stat]):
						answer = i
				players[answer][stat] += 2
				info.text = "Best %s among players aged 18 or under" % stat
				_grid(3, players.map(func(p): return "Age %d\nPace %d\nPass %d\nShot %d" % [p.age, p.pace, p.passing, p.shooting]))
		"cones":
			list = range(3 + round_no).map(func(_i): return randi() % 9)
			_grid(3, range(9).map(func(_i): return "▲"))
			_flash(0)
			return
		"bibs":
			var names := COLOURS.keys()
			answer = names.pick_random()
			var word: String = names.filter(func(n): return n != answer).pick_random()
			info.text = word
			info.add_theme_font_size_override("font_size", 56)
			info.add_theme_color_override("font_color", COLOURS[answer])
			names.shuffle()
			_grid(4, names, names)
		"juggle":
			strip.visible = true
			ball = Vector2(randf_range(0.05, 0.95), randf_range(0.15, 0.85))
			answer = "ball"
			seconds = maxf(0.6, 1.1 - round_no * 0.03)
		"sprint":
			_grid(1, ["WAIT..."], ["go"])
			answer = "none"
			_show(randf_range(1.0, 3.5), func():
				answer = "go"
				buttons.go.text = "GO!"
				_paint(buttons.go, COLOURS.GREEN)
				phase = "play"
				_time(0.42))
			return
		"compare":
			var a := [randi_range(40, 90), randi_range(40, 90), randi_range(40, 90)]
			var b := a.map(func(x): return x + randi_range(-9, 9))
			if a[0] + a[1] + a[2] == b[0] + b[1] + b[2]:
				b[0] += 1
			answer = 0 if a[0] + a[1] + a[2] > b[0] + b[1] + b[2] else 1
			_grid(2, [a, b].map(func(p): return "Technique %d\nPhysical %d\nMental %d" % p))
		"report":
			var names := ["Silva", "Okafor", "Berg", "Haddad"]
			names.shuffle()
			var rows := names.map(func(n): return {"n": n, "age": randi_range(16, 22), "goals": randi_range(0, 30)})
			for i in 4:
				rows[i].goals = i * 7 + randi_range(0, 5)
			info.text = "\n".join(rows.map(func(r): return "%s, age %d, %d goals" % [r.n, r.age, r.goals]))
			_show(5.0, func():
				var target: int = randi() % 4
				var most := randf() < 0.5
				answer = names[3] if most else names[target]
				info.text = "Who scored the most?" if most else "Who had exactly %d goals?" % rows[target].goals
				names.shuffle()
				_grid(4, names, names)
				phase = "play"
				_time(7))
			return
		"cups":
			strip.visible = true
			list = [0, 1, 2, 3]
			picked = [0.0, 1.0, 2.0, 3.0]
			answer = randi() % 4
			info.text = "Watch the yellow shirt"
			_show(1.2, _swap.bind(5 + round_no * 2))
			return
		"trend":
			var value := randi_range(20, 40)
			var gap := randi_range(2, 6)
			var grow := randi_range(1, 3)
			var numbers := []
			for i in 5:
				numbers.append(value)
				value += gap + grow * i
			info.text = "  →  ".join(numbers.slice(0, 4).map(func(x): return str(x))) + "  →  ?"
			answer = numbers[4]
			var options := [answer, answer + grow, answer - grow, answer + gap + grow]
			options = [answer, answer + 1 + grow, answer - grow, answer + gap + 5]
			options.shuffle()
			_grid(4, options, options)
		"setpiece":
			strip.visible = true
			var width := 0.15 - round_no * 0.018
			var from := randf_range(0.1, 0.9 - width)
			zone = Vector2(from, from + width)
			marker = 0.0
			direction = 1.0
			answer = "strike"
			_grid(1, ["STRIKE"], ["strike"])
		"shape":
			var cells := range(20)
			cells.shuffle()
			list = cells.slice(0, 5 + round_no)
			_grid(5, range(20).map(func(_i): return ""))
			for i in list:
				_paint(buttons[i], COLOURS.GOLD)
			_show(2.2, func():
				_clear()
				_grid(5, range(20).map(func(_i): return ""))
				answer = list[0]
				phase = "play"
				_time(8))
			return
		"budget":
			var wages := []
			while wages.size() < 8:
				var w := randi_range(7, 39)
				if not w in wages:
					wages.append(w)
			list = range(8)
			list.shuffle()
			list = list.slice(0, 3 + int(round_no > 1))
			total = list.reduce(func(sum, i): return sum + wages[i], 0)
			info.text = "Budget: £%dk. Spend it exactly." % total
			area.columns = 4
			for i in 8:
				_button(area, "£%dk" % wages[i], i).set_meta("wage", wages[i])
			answer = list[0]
		"press":
			picked = [true, true, true, true, true, true, true, true, true]
			var cells := range(9)
			cells.shuffle()
			list = cells.slice(0, 3 + round_no)
			_grid(3, range(9).map(func(_i): return ""))
			for i in list:
				_flip(i)
			answer = list[0]
		"offside":
			strip.visible = true
			var line := randf_range(0.55, 0.85)
			var offside := randf() < 0.5
			marker = line + (1 if offside else -1) * randf_range(0.012, 0.05)
			zone = Vector2(line, 0)
			list = [Vector2(line, randf()), Vector2(randf_range(0.3, line - 0.1), randf()), Vector2(randf_range(0.3, line - 0.05), randf()), Vector2(randf_range(0.3, line - 0.15), randf())]
			answer = "off" if offside else "on"
			_grid(2, ["OFFSIDE", "ONSIDE"], ["off", "on"])
			seconds = 2.5
	if seconds > 0:
		_time(seconds)
	else:
		time_left = 0
	strip.queue_redraw()
	_status()

func _flash(i: int) -> void:
	for b in buttons.values():
		b.remove_theme_stylebox_override("normal")
	info.text = "Watch..."
	if i >= list.size() * 2:
		info.text = "Your turn"
		answer = list[0]
		phase = "play"
		_time(8)
		return
	if i % 2 == 0:
		_paint(buttons[list[i / 2]], COLOURS.GOLD)
	_show(0.42 if i % 2 == 0 else 0.15, _flash.bind(i + 1))

# Two shirts trade places; picked holds where each one is drawn.
func _swap(left: int) -> void:
	if left == 0:
		picked = picked.map(func(x): return roundf(x))
		info.text = "Where is he?"
		phase = "play"
		_time(6)
		return
	var two := [0, 1, 2, 3]
	two.shuffle()
	var from: float = roundf(picked[two[0]])
	var to: float = roundf(picked[two[1]])
	var time := maxf(0.2, 0.42 - round_no * 0.05)
	var tween := create_tween().set_parallel()
	tween.tween_method(func(v): picked[two[0]] = v; strip.queue_redraw(), from, to, time)
	tween.tween_method(func(v): picked[two[1]] = v; strip.queue_redraw(), to, from, time)
	_show(time + 0.04, _swap.bind(left - 1))

func _flip(i: int) -> void:
	for j in 9:
		if absi(i / 3 - j / 3) + absi(i % 3 - j % 3) <= 1:
			picked[j] = not picked[j]
			_paint(buttons[j], COLOURS.GREEN if picked[j] else COLOURS.RED)

func _pair_answer() -> void:
	for i in 16:
		if not buttons[i].disabled and not i in picked:
			answer = i if picked.is_empty() else range(16).filter(func(j): return j != picked[0] and list[j] == list[picked[0]])[0]
			return

func _hit() -> void:
	sound.emit("click")
	round_no += 1
	if round_no >= GAMES[id][3]:
		_end(true)
	elif id in ["pairs", "hunt"]:
		_status()
	else:
		_next()

func _miss() -> void:
	mistakes += 1
	sound.emit("whistle")
	if mistakes > GAMES[id][4] + 1 or (id in ["pairs", "hunt", "press"] and time_left <= 0):
		_end(false)
	elif id in ["pairs", "hunt"]:
		_status()
	else:
		_next()

func _tap(key) -> void:
	if id == "sprint" and phase == "show":
		_miss()
		return
	if phase != "play":
		return
	match id:
		"shirts", "cones", "shape":
			var good: bool = key in list and not key in picked if id == "shape" else key == list[step]
			if not good:
				_miss()
				return
			picked.append(key)
			step += 1
			if id == "shape":
				_paint(buttons[key], COLOURS.GOLD)
			if step == list.size():
				_hit()
			else:
				var rest: Array = list.filter(func(x): return not x in picked)
				answer = list[step] if id != "shape" else rest[0]
		"pairs":
			if buttons[key].disabled or key in picked:
				return
			buttons[key].text = list[key]
			picked.append(key)
			if picked.size() == 1:
				_pair_answer()
				return
			var a: int = picked[0]
			picked = []
			if list[a] == list[key]:
				buttons[a].disabled = true
				buttons[key].disabled = true
				_hit()
			else:
				phase = "show"
				var left := time_left
				_show(0.6, func():
					buttons[a].text = "?"
					buttons[key].text = "?"
					phase = "play"
					time_left = left
					time_total = 45
					_miss())
				return
			if phase == "play":
				_pair_answer()
		"hunt":
			if key == answer:
				buttons[key].disabled = true
				answer += 1
				_hit()
			else:
				_miss()
		"budget":
			var button: Button = buttons[key]
			if button.disabled:
				return
			button.disabled = true
			total -= button.get_meta("wage")
			step += 1
			if total == 0:
				_hit()
			elif total < 0:
				_miss()
			else:
				status.text = "£%dk left to spend" % total
				answer = list[mini(step, list.size() - 1)]
		"press":
			_flip(key)
			if key in list:
				list.erase(key)
			else:
				list.append(key)
			if not false in picked:
				_hit()
			elif list:
				answer = list[0]
		"setpiece":
			if marker >= zone.x and marker <= zone.y:
				_hit()
			else:
				_miss()
		_:
			if typeof(key) == typeof(answer) and key == answer:
				_hit()
			else:
				_miss()

func _strip_input(event: InputEvent) -> void:
	if phase != "play" or not (event is InputEventMouseButton and event.pressed):
		return
	if id == "juggle":
		_tap("ball" if event.position.distance_to(_ball_at()) < 34 else "grass")
	elif id == "cups":
		var slot := int(event.position.x / (strip.size.x / 4))
		_tap(picked.find(float(slot)))

func _ball_at() -> Vector2:
	return ball * strip.size

func _draw_strip() -> void:
	var w := strip.size.x
	var h := strip.size.y
	match id:
		"laundry":
			strip.draw_rect(Rect2(w / 2 - 50, 0, 100, h), COLOURS[answer])
		"setpiece":
			strip.draw_rect(Rect2(0, 20, w, 30), Color("2e1c4d"))
			strip.draw_rect(Rect2(zone.x * w, 20, (zone.y - zone.x) * w, 30), COLOURS.GREEN)
			strip.draw_rect(Rect2(marker * w - 3, 8, 6, 54), Color.WHITE)
		"juggle":
			strip.draw_rect(Rect2(Vector2.ZERO, strip.size), Color("1f7a45"))
			strip.draw_circle(_ball_at(), 26, Color.WHITE)
			strip.draw_circle(_ball_at(), 9, Color.BLACK)
		"cups":
			if picked.size() == 4:
				for i in 4:
					var shown: bool = i == answer and info.text.begins_with("Watch") and time_total > 1.0
					strip.draw_rect(Rect2((picked[i] + 0.5) * w / 4 - 40, h / 2 - 50, 80, 100), COLOURS.GOLD if shown else Color("55388a"))
		"offside":
			strip.draw_rect(Rect2(Vector2.ZERO, strip.size), Color("1f7a45"))
			strip.draw_line(Vector2(w - 4, 0), Vector2(w - 4, h), Color.WHITE, 6)
			for p in list:
				strip.draw_circle(Vector2(p.x * w, 20 + p.y * (h - 40)), 12, COLOURS.BLUE)
			strip.draw_circle(Vector2(marker * w, h * 0.5), 12, COLOURS.GOLD)

func _end(won: bool) -> void:
	phase = "done"
	_clear()
	strip.visible = false
	bar.value = 0
	var reward := (6 if mistakes == 0 else 4) if won else 0
	status.text = ("Flawless!" if reward == 6 else "Passed!") if won else "Failed."
	sound.emit("soft_chime" if won else "whistle")
	area.columns = 1
	var done := _button(area, "Continue", "done")
	done.button_down.connect(func(): finished.emit(reward))

func _process(delta: float) -> void:
	if phase == "intro" or phase == "done":
		return
	if id == "setpiece" and phase == "play":
		marker += direction * delta * (0.95 + round_no * 0.15)
		if marker >= 1.0 or marker <= 0.0:
			direction = -direction
			marker = clampf(marker, 0, 1)
		strip.queue_redraw()
	if time_left <= 0:
		return
	time_left -= delta
	bar.value = time_left / time_total
	if time_left <= 0:
		if phase == "show":
			after.call()
			strip.queue_redraw()
		else:
			_miss()

func _unhandled_key_input(event: InputEvent) -> void:
	if id == "setpiece" and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_tap("strike")
