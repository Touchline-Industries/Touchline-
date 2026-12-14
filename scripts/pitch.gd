extends Control
## 2D match engine view. Metres on a 105 x 68 pitch; side 0 attacks right.
signal shot_done
signal restart_started(kind: String, team: int)
const SIZE := Vector2(105, 68)
const BALL_CONTROL_RADIUS := 1.8
const Tactics := preload("res://scripts/tactics.gd")

var colors := [Color("ff5a4f"), Color("4aa8ff")]
var teams := []
var men := []
var ball := SIZE / 2
var owner_id := 9
var target_id := -1
var flight := Vector2.ZERO
var think := 0.6
var shooting := -1.0
var scored := false
var shot_side := 0
var flash := 0.0
var pace := 1.0
var clock := 0.0
var passes := 0
var turnovers := 0
var restart_kind := ""
var restart_team := -1
var restart_spot := Vector2.ZERO
var restart_taker := -1
var restart_timer := 0.0 # Elapsed time after the ball reaches the restart spot.
var shot_speed := 34.0

func setup(sheets: Array) -> void:
	teams = sheets if sheets.size() == 2 else [Tactics.default_sheet(), Tactics.default_sheet()]

func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	clip_contents = true
	if teams.is_empty():
		setup([])
	for i in 22:
		var t := i / 11
		var k := i % 11
		var sheet: Dictionary = teams[t]
		var slot: Array = sheet.slots[k]
		men.append({"t": t, "k": k, "slot": Vector2(slot[0], slot[1]), "role": sheet.roles[k], "learn": float(sheet.learn[k]) / 100.0, "name": sheet.names[k], "pos": Vector2.ZERO, "vel": Vector2.ZERO, "run": 0.0, "lapse": Vector2.ZERO, "lapse_time": randf() * 3, "speed": randf_range(6.2, 7.8)})
	_kickoff(0)

func _dir(t: int) -> float:
	return 1.0 if t == 0 else -1.0

# Attacking-frame point (0..1 up the pitch) to pitch metres.
func _world(t: int, p: Vector2) -> Vector2:
	return p * SIZE if t == 0 else (Vector2.ONE - p) * SIZE

func _kickoff(t: int) -> void:
	for m in men:
		var p: Vector2 = m.slot
		p.x = minf(p.x * 0.68, 0.47)
		m.pos = _world(m.t, p)
		m.vel = Vector2.ZERO
		m.run = 0.0
	owner_id = t * 11 + 9
	men[owner_id].pos = SIZE / 2
	ball = SIZE / 2
	target_id = -1
	think = 0.8

func _near(t: int, point: Vector2, skip := -1) -> int:
	var best := -1
	for i in range(t * 11 + 1, t * 11 + 11):
		if i != skip and (best < 0 or men[i].pos.distance_squared_to(point) < men[best].pos.distance_squared_to(point)):
			best = i
	return best

# Where a player wants to be. The instructed spot is blended in by how well he learns.
func _wanted(i: int, attacking: bool, holder: Dictionary) -> Vector2:
	var m: Dictionary = men[i]
	var t: int = m.t
	var plan: Dictionary = teams[t].tactic
	var bx: float = ball.x / SIZE.x if t == 0 else 1.0 - ball.x / SIZE.x
	var by: float = ball.y / SIZE.y if t == 0 else 1.0 - ball.y / SIZE.y
	var p: Vector2 = m.slot
	if m.k == 0:
		return _world(t, Vector2(0.04 + bx * 0.08, 0.5 + (by - 0.5) * 0.2))
	# Players shift as a unit toward the ball, but retain their lane and depth.
	var basic := p + Vector2((bx - 0.45) * 0.78, (by - p.y) * 0.28)
	var told := p
	var width: float = 0.8 + int(plan.width) * 0.2
	if attacking:
		told.y = 0.5 + (p.y - 0.5) * width * 1.2
		told.x += (bx - 0.4) * 0.82 + (int(plan.line) - 1) * 0.045
		var wide := absf(p.y - 0.5) > 0.22
		match m.role:
			"Stay back": told.x = minf(told.x, p.x + 0.04)
			"Get forward": told.x += 0.16
			"Overlap":
				if wide and (by - 0.5) * (p.y - 0.5) > 0:
					told = Vector2(bx + 0.16, 0.05 if p.y < 0.5 else 0.95)
			"Cut inside":
				if bx > 0.55:
					told.y = 0.5 + (p.y - 0.5) * 0.35
			"Roam": told += Vector2(sin(clock * 0.7 + i) * 0.1, cos(clock * 0.5 + i) * 0.22)
		# A run in behind the last line.
		if m.run > 0:
			told = Vector2(minf(0.93, _line(1 - t) + 0.07), lerpf(told.y, 0.5, 0.35))
	else:
		told.y = 0.5 + (p.y - 0.5) * width * 0.75 + (by - 0.5) * 0.35
		told.x = p.x * 0.68 + (bx - 0.5) * 0.66 + (int(plan.line) - 1) * 0.14 + 0.04
		if m.role == "Get forward" or m.role == "Stay back":
			told.x += 0.09 if m.role == "Get forward" else -0.06
	var spot: Vector2 = basic.lerp(told, m.learn) + m.lapse * (1.0 - m.learn)
	var world := _world(t, spot.clamp(Vector2(0.03, 0.03), Vector2(0.96, 0.97)))
	if not attacking:
		# Mark the nearest opponent, goal side of him.
		var other := _near(1 - t, world)
		if men[other].pos.distance_to(world) < 11:
			world = world.lerp(men[other].pos - Vector2(_dir(t) * 3.2, 1.5), (0.55 if m.k <= 4 else 0.2) * m.learn)
	elif i != owner_id and m.pos.distance_to(holder.pos) < 22 and m.run <= 0:
		# Step out of the shadow of a marker to offer a pass.
		var marker := _near(1 - t, m.pos)
		if men[marker].pos.distance_to(m.pos) < 6:
			world += (m.pos - men[marker].pos).normalized() * 5
	return world

# Depth of a side's defence in the opponent's attacking frame.
func _line(t: int) -> float:
	var xs: Array = range(t * 11 + 1, t * 11 + 11).map(func(i): return men[i].pos.x / SIZE.x if t == 1 else 1.0 - men[i].pos.x / SIZE.x)
	xs.sort()
	return xs[-2]

func shoot(team: int, goal: bool) -> void:
	shot_side = team
	scored = goal
	shooting = 0.0
	# Win the ball high up so the move can start.
	if owner_id < 0 or men[owner_id].t != team:
		owner_id = _near(team, ball)
		target_id = -1
	for i in [team * 11 + 8, team * 11 + 9, team * 11 + 10]:
		men[i].run = 3.0

func _pass_to(i: int) -> void:
	target_id = i
	flight = men[i].pos + men[i].vel * 0.5
	owner_id = -1
	passes += 1

func _decide() -> void:
	var me: Dictionary = men[owner_id]
	var t: int = me.t
	var plan: Dictionary = teams[t].tactic
	var goal := _world(t, Vector2(1, 0.5))
	var direct := int(plan.passing) - 1
	var best := -1
	var best_score := -1e9
	for i in range(t * 11, t * 11 + 11):
		if i == owner_id:
			continue
		var m: Dictionary = men[i]
		var gap: float = m.pos.distance_to(me.pos)
		var forward: float = (m.pos.x - me.pos.x) * _dir(t)
		var space: float = men[_near(1 - t, m.pos)].pos.distance_to(m.pos)
		var score := forward * (0.35 + direct * 0.25) + minf(space, 9) * 1.4 - absf(gap - (16 + direct * 9)) * 0.45 + randf() * 9
		if m.run > 0 and forward > 0:
			score += 9
		if i % 11 == 0:
			score -= 20
		if score > best_score:
			best = i
			best_score = score
	think = randf_range(0.5, 1.3) * [1.45, 1.0, 0.65][int(plan.tempo)]
	var pressed: bool = men[_near(1 - t, me.pos)].pos.distance_to(me.pos) < 4
	if pressed or randf() < 0.72 or me.pos.distance_to(goal) < 14:
		_pass_to(best)

func _turnover(i: int) -> void:
	if shooting >= 0:
		return
	owner_id = i
	target_id = -1
	turnovers += 1
	think = 0.7
	# The side that wins it breaks forward.
	men[men[i].t * 11 + randi_range(8, 10)].run = 2.5

func _process(delta: float) -> void:
	var step := minf(delta, 0.05) * pace * 1.25
	clock += step
	flash = maxf(0, flash - delta)
	var holder: Dictionary = men[owner_id if owner_id >= 0 else target_id] if owner_id >= 0 or target_id >= 0 else men[9]
	var side: int = restart_team if restart_kind != "" else (shot_side if shooting >= 0 else holder.t)
	var defenders := 1 - side
	var first := _near(defenders, ball)
	var second := _near(defenders, ball, first)
	for i in 22:
		var m: Dictionary = men[i]
		m.run = maxf(0, m.run - step)
		m.lapse_time -= step
		if m.lapse_time <= 0:
			m.lapse_time = randf_range(2, 5)
			m.lapse = Vector2(randf_range(-0.14, 0.14), randf_range(-0.18, 0.18))
		var attacking: bool = m.t == side
		if attacking and m.k >= 5 and m.run <= 0 and randf() < step * 0.15 * (1.7 if m.role == "Get forward" else 1.0):
			m.run = randf_range(1.2, 2.6)
		var want := _wanted(i, attacking, holder)
		var urgency := 0.62
		var press := int(teams[m.t].tactic.press)
		if restart_kind == "" and not attacking and m.k and (i == first or (i == second and (press == 2 or m.role == "Press hard"))):
			if press > 0 or ball.distance_to(_world(m.t, Vector2(0, 0.5))) < 55:
				want = ball
				urgency = 0.95 if press == 2 or m.role == "Press hard" else 0.82
		if m.run > 0:
			urgency = 1.0
		# Players accelerate into space rather than waiting for a scripted event.
		if attacking and i != owner_id and i != target_id and m.k >= 5:
			var forward_space: float = (_world(m.t, Vector2(1.0, 0.5)).x - m.pos.x) * _dir(m.t)
			if forward_space > 18.0 and m.pos.distance_to(ball) < 24.0 and randf() < step * 0.08:
				m.run = maxf(m.run, randf_range(0.8, 1.8))
		if i == owner_id:
			if m.k == 0:
				# Keepers distribute rather than carrying the ball out of their area.
				want = m.pos
				urgency = 0.0
			else:
				want = m.pos + (_world(m.t, Vector2(1, 0.5)) - m.pos).normalized() * 8
				urgency = 0.55
		elif i == target_id:
			want = flight
			urgency = 0.9
		if shooting >= 0.0 and owner_id < 0 and target_id < 0 and m.t == 1 - shot_side and m.k == 0:
			# The goalkeeper reads the shot line and shifts across the goal mouth.
			var keeper_x := 4.0 if m.t == 0 else SIZE.x - 4.0
			want = Vector2(keeper_x, clampf(flight.y, 8.0, SIZE.y - 8.0))
			urgency = 1.0
		if restart_kind != "":
			if i == restart_taker:
				want = restart_spot
			elif m.t == restart_team:
				want = _world(m.t, m.slot)
			elif restart_kind == "GOAL KICK":
				# Opponents must remain outside the defending team's penalty area.
				want = _goal_kick_safe_position(m.t, want)
		var offset: Vector2 = want - m.pos
		var target_speed: float = m.speed * urgency * minf(1.0, offset.length() / 4.0)
		var desired_direction := offset.normalized() if offset.length_squared() > 0.01 else Vector2.ZERO
		# Players carry momentum through turns instead of snapping instantly onto a new heading.
		var turn_angle := absf(m.vel.normalized().angle_to(desired_direction)) if m.vel.length() > 0.25 and desired_direction != Vector2.ZERO else 0.0
		if turn_angle > 1.15:
			target_speed *= lerpf(0.72, 1.0, 1.0 - turn_angle / PI)
		var desired: Vector2 = desired_direction * target_speed
		var acceleration := 10.0 if turn_angle > 1.15 else 15.0
		m.vel = m.vel.move_toward(desired, step * acceleration)
		for other in men:
			var away: Vector2 = m.pos - other.pos
			if other != m and away.length_squared() < 4:
				m.vel += away.normalized() * step * 6
		m.pos = (m.pos + m.vel * step).clamp(Vector2(0.5, 0.5), SIZE - Vector2(0.5, 0.5))
		if restart_kind == "GOAL KICK" and m.t != restart_team:
			# Enforce the exclusion zone on actual positions too, not only targets.
			m.pos = _goal_kick_safe_position(m.t, m.pos)
	_move_ball(step, side)
	queue_redraw()

func _receiver_has_control(receiver_position: Vector2) -> bool:
	return ball.distance_to(receiver_position) < BALL_CONTROL_RADIUS

# Return a legal position outside the penalty area for a goal-kick opponent.
func _goal_kick_safe_position(team: int, point: Vector2) -> Vector2:
	var safe := point
	if restart_team == 0 and team == 1:
		safe.x = maxf(safe.x, 17.0)
	elif restart_team == 1 and team == 0:
		safe.x = minf(safe.x, 88.0)
	return safe

func _goal_kick_opponents_legal() -> bool:
	if restart_kind != "GOAL KICK":
		return true
	for m in men:
		if int(m.t) != restart_team:
			if restart_team == 0 and float(m.pos.x) < 16.5:
				return false
			if restart_team == 1 and float(m.pos.x) > 88.5:
				return false
	return true

func _move_ball(step: float, side: int) -> void:
	if restart_kind != "":
		# A dead ball cannot be contested, intercepted or acted on by either side.
		ball = ball.move_toward(restart_spot, step * 22.0)
		if ball.distance_to(restart_spot) < 0.35:
			restart_timer += step
			var ready := restart_kind != "GOAL KICK" or _goal_kick_opponents_legal()
			if (ready and restart_timer >= 1.0) or restart_timer >= 5.0:
				if restart_kind == "GOAL KICK":
					# The keeper puts the ball back into play with a pass; opponents
					# are released only after the ball has actually been kicked.
					var receiver := _near(restart_team, restart_spot, restart_taker)
					if receiver >= 0:
						_pass_to(receiver)
					else:
						owner_id = restart_taker
						target_id = -1
				else:
					owner_id = restart_taker
					target_id = -1
				think = 0.75
				restart_kind = ""
				restart_team = -1
		return
	if shooting >= 0:
		shooting += step
	if owner_id >= 0:
		var me: Dictionary = men[owner_id]
		ball = ball.lerp(me.pos + me.vel.normalized() * 1.2, minf(1, step * 14))
		think -= step
		var goal := _world(me.t, Vector2(1, 0.5))
		if shooting >= 0:
			var close: bool = me.pos.distance_to(goal) < 27 and me.k >= 6
			if (close and shooting > 0.7) or shooting > 4.0:
				# The shot itself.
				owner_id = -1
				target_id = -1
				# A wider spread creates occasional shots that miss beyond the goal line,
				# allowing the replay to distinguish corners from goal kicks.
				shot_speed = randf_range(31.0, 40.0)
				var accuracy_factor: float = 1.0 - float(me.learn) * 0.3
				var miss_spread: float = 45.0 * accuracy_factor
				flight = goal + Vector2(0, randf_range(-3.0, 3.0) if scored else randf_range(-miss_spread, miss_spread))
			elif think <= 0:
				var forward := range(me.t * 11 + 7, me.t * 11 + 11).filter(func(i): return i != owner_id)
				forward.sort_custom(func(a, b): return men[a].pos.distance_to(goal) < men[b].pos.distance_to(goal))
				_pass_to(forward[randi() % 2])
				think = 0.35
			return
		var rival := _near(1 - me.t, me.pos)
		if men[rival].pos.distance_to(me.pos) < 2.6 and randf() < step * 2.2:
			_turnover(rival)
		elif think <= 0:
			_decide()
		return
	var travel_speed := shot_speed if shooting >= 0.0 and target_id < 0 else (34.0 if target_id < 0 else 24.0)
	ball = ball.move_toward(flight, step * travel_speed)
	if target_id >= 0:
		var passer_side: int = men[target_id].t
		var cut := _near(1 - passer_side, ball)
		if shooting < 0 and men[cut].pos.distance_to(ball) < 2.2 and randf() < step * 7:
			_turnover(cut)
		elif _receiver_has_control(men[target_id].pos):
			owner_id = target_id
			target_id = -1
			think = maxf(think, 0.25) if shooting < 0 else 0.3
	elif ball.distance_to(flight) < 0.4:
		shooting = -1.0
		if scored:
			flash = 1.5
			_kickoff(1 - side)
		else:
			# A shot that misses the frame is a goal kick because the attacker
			# touched it last. A corner is awarded only when the goalkeeper
			# gets a hand to an on-target effort and turns it behind.
			var defending_team := 1 - side
			var on_target := flight.y >= 30.3 and flight.y <= 37.7
			var keeper_save := on_target and randf() < 0.28
			if keeper_save:
				var restart_x := 0.0 if side == 1 else SIZE.x
				var restart_y := 0.0 if flight.y < SIZE.y * 0.5 else SIZE.y
				_begin_restart("CORNER", side, Vector2(restart_x, restart_y))
			else:
				var goal_x := 5.0 if defending_team == 0 else SIZE.x - 5.0
				_begin_restart("GOAL KICK", defending_team, Vector2(goal_x, SIZE.y * 0.5))
		shot_done.emit()
		if restart_kind != "":
			restart_started.emit(restart_kind, restart_team)


func _begin_restart(kind: String, team: int, spot: Vector2) -> void:
	restart_kind = kind
	restart_team = team
	restart_spot = spot
	restart_timer = 0.0
	owner_id = -1
	target_id = -1
	shooting = -1.0
	if kind == "GOAL KICK":
		restart_taker = team * 11
	else:
		restart_taker = _near(team, spot)
	flight = spot

func _at(p: Vector2) -> Vector2:
	return Vector2(12, 12) + p / SIZE * (size - Vector2(24, 24))

func _draw() -> void:
	for i in 14:
		draw_rect(Rect2(size.x * i / 14.0, 0, size.x / 14.0 + 1, size.y), Color("1f7a45") if i % 2 else Color("23874c"))
	var line := Color(1, 1, 1, .6)
	draw_rect(Rect2(_at(Vector2.ZERO), _at(SIZE) - _at(Vector2.ZERO)), line, false, 2)
	draw_line(_at(Vector2(52.5, 0)), _at(Vector2(52.5, 68)), line, 2)
	draw_arc(_at(SIZE / 2), size.y * .13, 0, TAU, 48, line, 2)
	for x in [0.0, 88.5]:
		draw_rect(Rect2(_at(Vector2(x, 13.8)), _at(Vector2(x + 16.5, 54.2)) - _at(Vector2(x, 13.8))), line, false, 2)
	for x in [0.0, 105.0]:
		draw_line(_at(Vector2(x, 30.3)), _at(Vector2(x, 37.7)), Color.WHITE, 7)
	var font: Font = load("res://assets/BarlowCondensed-Bold.ttf") as Font if ResourceLoader.exists("res://assets/BarlowCondensed-Bold.ttf") else ThemeDB.fallback_font
	for i in men.size():
		var m: Dictionary = men[i]
		var p := _at(m.pos)
		draw_circle(p + Vector2(2, 4), 11, Color(0, 0, 0, .28))
		draw_circle(p, 11, Color("f4d35e") if m.k == 0 else colors[m.t])
		draw_line(p, p + m.vel * 2.2, Color(1, 1, 1, .5), 2)
		draw_arc(p, 11, 0, TAU, 20, Color.WHITE, 1.5)
		draw_string(font, p + Vector2(-10, 5), str(m.k + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 14, Color("1a0f2e"))
		if i == owner_id and m.name:
			draw_string(font, p + Vector2(-60, -16), m.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, Color.WHITE)
	if restart_kind != "":
		draw_string(font, Vector2(12, 28), restart_kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("fff0a6"))
	draw_circle(_at(ball), 6, Color.WHITE)
	draw_arc(_at(ball), 6, 0, TAU, 16, Color.BLACK, 1.5)
	if flash > 0:
		draw_rect(Rect2(0, size.y * .38, size.x, size.y * .24), Color(0, 0, 0, .65))
		draw_string(font, Vector2(0, size.y * .5 + 24), "GOAL!", HORIZONTAL_ALIGNMENT_CENTER, size.x, 68, Color("5ef2d6"))
