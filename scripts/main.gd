extends Node3D

const Player := preload("res://scripts/player.gd")
const LaptopUI := preload("res://scripts/laptop_ui.gd")

var player := Player.new()
var ui := LaptopUI.new()
var lamp: OmniLight3D
var flames: Array[Node] = []
var time := 0.0
var steps := AudioStreamPlayer.new()
var ring := AudioStreamPlayer.new()
var phone: StaticBody3D
var stride := 0.0
var prompt := Label.new()
var laptop: StaticBody3D

func _ready() -> void:
	_build_lighting()
	_build_office()
	player.position = Vector3(0, 0.05, 1.8)
	add_child(player)
	add_child(ui)
	add_child(steps)
	ring.stream = load("res://assets/phone_ring.wav")
	add_child(ring)
	steps.volume_db = -12
	ui.closed.connect(_on_laptop_closed)
	var hud := CanvasLayer.new()
	hud.layer = 2
	add_child(hud)
	var dot := Label.new()
	dot.text = "+"
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	hud.add_child(dot)
	prompt.position = Vector2(24, 24)
	hud.add_child(prompt)

func _build_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("050403")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a4a48")
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("0b0705")
	env.fog_density = 0.07
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_light(Vector3(1.6, 1.9, -2.1), "4f8f86", 0.6, 2.8, false)
	_light(Vector3(0, 2.4, -0.6), "ff9a4a", 0.35, 4.5, false)
	_candle(Vector3(0.78, 0.815, -1.5))
	_candle(Vector3(2.75, 1.625, -0.05))
	_candle(Vector3(-0.66, 0.815, -1.45))
	var filter := CanvasLayer.new()
	var screen := ColorRect.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/retro.gdshader")
	screen.material = material
	filter.add_child(screen)
	add_child(filter)

func _candle(base: Vector3) -> void:
	_round(0.07, 0.08, 0.015, base, "6b5330")
	_round(0.028, 0.032, 0.18, base + Vector3(0, 0.09, 0), "d9c9a0")
	_round(0.0, 0.018, 0.06, base + Vector3(0, 0.215, 0), "ffae42", 4.0)
	_light(base + Vector3(0, 0.3, 0), "ff8a30", 1.0, 3.2, flames.is_empty())
	flames.append(get_child(get_child_count() - 1))

func _light(pos: Vector3, color: String, energy: float, reach: float, shadow: bool) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = Color(color)
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = shadow
	add_child(light)
	if shadow:
		lamp = light

func _material(color: String, texture := "", glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = 0.7
	if texture:
		var image: Image = load("res://assets/%s.png" % texture).get_image()
		if image.is_compressed():
			image.decompress()
		image.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		m.albedo_texture = ImageTexture.create_from_image(image)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.6
	if glow > 0:
		m.emission_enabled = true
		m.emission = Color(color)
		m.emission_energy_multiplier = glow
	return m

func _mesh(mesh: PrimitiveMesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	mesh.material = material
	node.mesh = mesh
	node.position = pos
	add_child(node)
	return node

func _box(size: Vector3, pos: Vector3, color: String, texture := "", solid := false, glow := 0.0) -> StaticBody3D:
	var box := BoxMesh.new()
	box.size = size
	_mesh(box, pos, _material(color, texture, glow))
	if not solid:
		return null
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	shape.shape = bounds
	body.add_child(shape)
	body.position = pos
	add_child(body)
	return body

func _round(top: float, bottom: float, height: float, pos: Vector3, color: String, glow := 0.0) -> void:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	_mesh(c, pos, _material(color, "", glow))

func _build_office() -> void:
	# Room
	_box(Vector3(6, 0.2, 5), Vector3(0, -0.1, 0), "ffffff", "floorboards", true)
	_box(Vector3(6, 0.2, 5), Vector3(0, 3.1, 0), "8a7462", "dark_oak")
	_box(Vector3(6, 3, 0.2), Vector3(0, 1.5, -2.6), "8a7462", "dark_oak", true)
	_box(Vector3(6, 3, 0.2), Vector3(0, 1.5, 2.6), "8a7462", "dark_oak", true)
	_box(Vector3(0.2, 3, 5), Vector3(-3.1, 1.5, 0), "8a7462", "dark_oak", true)
	_box(Vector3(0.2, 3, 5), Vector3(3.1, 1.5, 0), "8a7462", "dark_oak", true)
	for z in [-2.48, 2.48]:
		_box(Vector3(6, 0.14, 0.04), Vector3(0, 0.07, z), "ffffff", "dark_oak")
		_box(Vector3(6, 0.06, 0.04), Vector3(0, 1.0, z), "ffffff", "dark_oak")
	_box(Vector3(3.2, 0.02, 2.4), Vector3(0, 0.01, -0.5), "ffffff", "rug")
	# Desk and chair
	_box(Vector3(1.9, 0.07, 0.85), Vector3(0, 0.78, -1.4), "ffffff", "walnut", true)
	for x in [-0.78, 0.78]:
		_box(Vector3(0.3, 0.75, 0.75), Vector3(x, 0.375, -1.4), "ffffff", "dark_oak", true)
	_box(Vector3(0.55, 0.1, 0.5), Vector3(0, 0.48, -2.0), "26272c")
	_box(Vector3(0.55, 0.75, 0.1), Vector3(0, 0.9, -2.25), "26272c")
	# Laptop, lamp, mug, papers
	laptop = _box(Vector3(0.45, 0.02, 0.3), Vector3(0, 0.826, -1.32), "ffffff", "brushed_metal", true)
	_box(Vector3(0.47, 0.3, 0.015), Vector3(0, 0.99, -1.48), "22252b")
	_box(Vector3(0.43, 0.26, 0.005), Vector3(0, 0.99, -1.47), "c98a2e", "", false, 0.8)
	_round(0.045, 0.045, 0.11, Vector3(0.5, 0.87, -1.2), "b03a3a")
	_box(Vector3(0.3, 0.01, 0.4), Vector3(0.6, 0.82, -1.55), "ffffff", "paper")
	# Desk phone
	phone = _box(Vector3(0.24, 0.07, 0.2), Vector3(-0.38, 0.85, -1.18), "7a1f1f", "", true)
	_box(Vector3(0.27, 0.05, 0.06), Vector3(-0.38, 0.905, -1.23), "1a1a1a")
	# Window onto the pitch at night
	_box(Vector3(1.5, 1.1, 0.03), Vector3(1.6, 1.85, -2.49), "0d1a24", "", false, 1.0)
	_box(Vector3(1.5, 0.4, 0.035), Vector3(1.6, 1.5, -2.488), "163a2a", "", false, 0.7)
	for x in [1.1, 2.1]:
		_box(Vector3(0.14, 0.07, 0.04), Vector3(x, 2.25, -2.485), "d8e8c8", "", false, 1.5)
	for x in [0.84, 1.6, 2.36]:
		_box(Vector3(0.05, 1.18, 0.07), Vector3(x, 1.85, -2.47), "ffffff", "dark_oak")
	for y in [1.28, 2.42]:
		_box(Vector3(1.57, 0.05, 0.07), Vector3(1.6, y, -2.47), "ffffff", "dark_oak")
	# Cork tactics board with pins
	_box(Vector3(0.04, 1.1, 1.6), Vector3(-2.97, 1.65, -0.3), "ffffff", "cork")
	for i in 11:
		_round(0.035, 0.035, 0.03, Vector3(-2.94, 1.25 + (i % 4) * 0.25, -0.9 + (i % 3) * 0.55), "e8e8e8")
	# Bookcase and trophies
	for y in [0.5, 1.05, 1.6]:
		_box(Vector3(0.35, 0.05, 1.5), Vector3(2.82, y, -0.8), "ffffff", "walnut")
		for i in 9:
			_box(Vector3(0.22, 0.26 + (i % 3) * 0.04, 0.07), Vector3(2.85, y + 0.16 + (i % 3) * 0.02, -1.45 + i * 0.09), ["8c2f39", "1f4e79", "c9a14a"][i % 3])
		_round(0.08, 0.03, 0.14, Vector3(2.82, y + 0.19, -0.3), "e8b93c", 0.2)
		_round(0.05, 0.06, 0.09, Vector3(2.82, y + 0.07, -0.3), "3a2a1a")
	# Plant
	_round(0.2, 0.15, 0.4, Vector3(-2.6, 0.2, -2.1), "8a4b32")
	for i in 7:
		var leaf := SphereMesh.new()
		leaf.radius = 0.17
		leaf.height = 0.34
		_mesh(leaf, Vector3(-2.6 + sin(i * 2.4) * 0.17, 0.55 + i * 0.09, -2.1 + cos(i * 2.4) * 0.17), _material("2f6b3a"))

func _process(delta: float) -> void:
	time += delta
	for i in flames.size():
		flames[i].light_energy = 1.0 + sin(time * 11.0 + i * 2.0) * 0.08 + sin(time * 23.0 + i) * 0.05
	if player.active and Vector2(player.velocity.x, player.velocity.z).length() > 1.0:
		stride -= delta
		if stride <= 0:
			stride = 0.5
			steps.stream = load("res://assets/footstep_wood_%d.wav" % randi_range(1, 2))
			steps.play()
	var looking := player.ray.get_collider() == laptop
	var calling: bool = ui.career.data.get("call", false)
	if calling and not ui.visible and not ring.playing:
		ring.play()
	elif ring.playing and (ui.visible or not calling):
		ring.stop()
	prompt.text = "Press E to use laptop" if looking and not ui.visible else "WASD move  |  Mouse look  |  F1 shadows  |  Esc free mouse"
	if calling and not ui.visible:
		prompt.text = "Press E to answer the phone" if player.ray.get_collider() == phone else "Your phone is ringing!"

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_E and not ui.visible and player.ray.get_collider() == phone and ui.career.data.get("call", false):
		ui.phone_call()
		player.active = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.physical_keycode == KEY_E and not ui.visible and player.ray.get_collider() == laptop:
		ui.visible = true
		player.active = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.physical_keycode == KEY_ESCAPE:
		if ui.visible:
			ui.close_laptop()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.physical_keycode == KEY_F1:
		lamp.shadow_enabled = not lamp.shadow_enabled

func _on_laptop_closed() -> void:
	player.active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
