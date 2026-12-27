extends Node3D

signal finished(success: bool, score: int, reason: String)
signal feedback(kind: String)

const MODELS = preload("res://scripts/models.gd")
const TOUCH = preload("res://scripts/touch_controls.gd")
const SEABED = preload("res://scripts/seabed.gd")
const SUBMARINE = preload("res://scripts/submarine_motion.gd")
const WATER_EFFECTS = preload("res://scripts/underwater_effects.gd")
const SURFACE_SHIPS = preload("res://scripts/surface_ships.gd")
const DURATION := 55.0
const ENEMY_LIMIT := 10
const TORPEDO_LIMIT := 16
const CHARGE_LIMIT := 12
const ENEMY_TORPEDO_LIMIT := 10
const EXPLOSION_LIMIT := 8
const DEBRIS_LIMIT := 48
const ENEMY_SPAWN_X := 23.0
const CONVOY_LINE_X := -23.0
const SCENERY_SPAN := 78.0
const BOMB_LIMIT := 8
const AIR_SPOT_CHANCE := 0.5
const AIR_ARRIVAL_MIN := 4.0
const AIR_ARRIVAL_MAX := 10.0
const AIR_QUEUE_LIMIT := 3
const AIR_AIM_ERROR := 2.5
const BOMB_NOSE := 0.375
const HULL_HALF_LENGTH := 4.4
const HULL_HALF_HEIGHT := 0.55
const DEBRIS_BUOYANCY := 3.0
const SINKING_DEBRIS_LIFE := 5.0
const FLOATING_DEBRIS_LIFE := 18.0
const SURFACED_DEBRIS_LIFE := 12.0
const WATER_SURFACE_Y := 9.6
const VIEW_BOTTOM_Y := -12.0
const MIN_SKY_HEIGHT := 2.4
const SKY_CLEARANCE := 0.5
const SURFACE_SHIP_SPEED := 1.5
const SURFACE_SHIP_BOW := 6.5
const SURFACE_WAKE_END := 14.3
const TORPEDO_CAPACITY := 24
const TORPEDO_RELOAD := 3.0
const CHARGE_STERN_X := 5.9
const UNITS_PER_KNOT := 0.5
const PLAYER_SUB_SPEED := 8.75 * UNITS_PER_KNOT
const ENEMY_SUB_SPEED := 8.0 * UNITS_PER_KNOT
const PLAYER_TORPEDO_SPEED := 46.0 * UNITS_PER_KNOT
const ENEMY_TORPEDO_SPEED := 44.0 * UNITS_PER_KNOT
const ENEMY_MIN_FIRING_DISTANCE := 16.0
const ENEMY_INTERVALS := {"escort": 4.0, "minefield": 8.0, "deep": 3.0, "volcanic": 5.0}
const MINE_SPARES := 3
const MINE_SPEED := 2.0
const BOSS_HEALTH := 5
const BOSS_LABEL := "FLAGSHIP"
const ARMOR_STEP := 3

var player: SUBMARINE
var camera: Camera3D
var touch: Control
var hud_values: Dictionary = {}
var hull_bar: ProgressBar
var hull_fill: StyleBoxFlat
var status: Label
var status_panel: PanelContainer
var pause_panel: Control
var enemies: Array[Dictionary] = []
var torpedoes: Array[Dictionary] = []
var charges: Array[Node3D] = []
var enemy_torpedoes: Array[Dictionary] = []
var explosions: Array[Dictionary] = []
var debris: Array[Dictionary] = []
var bombs: Array[Dictionary] = []
var aircraft: Node3D
var air_alert := -1.0
var air_cooldown := 0.0
var air_target_x := 0.0
# Wrecks spotted while another raid is underway wait their turn here.
var air_queue: Array[float] = []
var air_drop_x := 0.0
var air_bomb_ready := false
var seabed: Array[Node3D] = []
var elapsed := 0.0
var hull := 100
var convoy := 3
var score := 0
var kills := 0
var enemy_timer := 3.0
var charge_timer := 7.0
var fire_timer := 0.0
var torpedo_ammo := TORPEDO_CAPACITY
var suspended_particles: CPUParticles3D
var surface_ship: Node3D
var water_material: ShaderMaterial
var wake_material: ShaderMaterial
var sky_material: ShaderMaterial
var beam_material: ShaderMaterial
var bomber_stream: AudioStreamWAV
var bomber_level := 0.7
var bomber_audio: AudioStreamPlayer3D
var torpedo_stream: AudioStreamWAV
var effects_level := 0.7
var torpedo_bonus := 0
var armor := 0
var damage_taken := 0
var invulnerable := 0.0
var ended := false
var paused := false
var rng := RandomNumberGenerator.new()
var player_class: String
var enemy_class: String
var era := "ww2"
var mission := "escort"
var goal := 0
var goal_time := DURATION
var speed_scale := 1.0
var enemy_speed_scale := 1.0
var reload_time := TORPEDO_RELOAD
var boss_class := ""
var boss_spawned := false
var boss_sunk := false
var mines: Array[Dictionary] = []
var mines_spawned := 0
var mines_cleared := 0
var mine_timer := 2.0
var capsules: Array[Dictionary] = []
var capsules_collected := 0
var capsule_timer := 3.0
var hud_headings: Dictionary = {}

func _ready() -> void:
	rng.randomize()
	_create_world()
	_create_hud()

func _create_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#183a47")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#71959b")
	environment.ambient_light_energy = 0.7
	environment.fog_enabled = true
	environment.fog_light_color = Color("#244c58")
	environment.fog_density = 0.014
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var moonlight := DirectionalLight3D.new()
	moonlight.name = "Moonlight"
	moonlight.rotation_degrees = Vector3(-48, -32, 0)
	moonlight.light_color = Color("#afc9e3")
	moonlight.light_energy = 0.8
	moonlight.shadow_enabled = false
	add_child(moonlight)
	surface_ship = SURFACE_SHIPS.create(era)
	surface_ship.position = Vector3(-12, WATER_SURFACE_Y, -4)
	add_child(surface_ship)
	var sky_height := maxf(MIN_SKY_HEIGHT, MODELS.top(surface_ship) + SKY_CLEARANCE)
	var sky := MeshInstance3D.new()
	sky.name = "MoonlitSky"
	var sky_mesh := QuadMesh.new()
	sky_mesh.size = Vector2(60, sky_height)
	sky.mesh = sky_mesh
	sky.position = Vector3(0, WATER_SURFACE_Y + sky_height * 0.5, -15)
	sky_material = ShaderMaterial.new()
	sky_material.shader = preload("res://art/moonlit_sky.gdshader")
	sky_material.set_shader_parameter("sky_height", sky_height)
	sky.material_override = sky_material
	add_child(sky)
	var water := MODELS.box(self, Vector3(60, 0.2, 8), Vector3(0, 9.5, -4), Color("#629c9e"))
	water.name = "WaterSurface"
	var water_mesh := water.mesh as BoxMesh
	water_mesh.subdivide_width = 119
	water_mesh.subdivide_depth = 15
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://art/water.gdshader")
	water_material.set_shader_parameter("water_detail", preload("res://art/water_detail.svg"))
	water.material_override = water_material
	suspended_particles = WATER_EFFECTS.create(self)
	beam_material = get_node("Sunbeam0").material_override
	var wake := MeshInstance3D.new()
	wake.name = "SurfaceWake"
	var wake_mesh := QuadMesh.new()
	wake_mesh.size = Vector2(8.0, 0.55)
	wake.mesh = wake_mesh
	wake.position = Vector3(10.3, 0.08, 4.1)
	wake_material = ShaderMaterial.new()
	wake_material.shader = preload("res://art/surface_wake.gdshader")
	wake.material_override = wake_material
	surface_ship.add_child(wake)
	for i in range(3):
		var tile: Node3D = SEABED.tile(i)
		tile.position.x = -26.0 + i * 26.0
		add_child(tile)
		seabed.append(tile)
	player = MODELS.submarine(player_class)
	player.position = Vector3(-10, 0, 0)
	player.rotation.y = -PI / 2.0
	add_child(player)
	camera = Camera3D.new()
	# The seabed stays on the bottom edge; the view grows upward to fit the ship's masts.
	var view_top := WATER_SURFACE_Y + sky_height
	camera.position = Vector3(0, (view_top + VIEW_BOTTOM_Y) * 0.5, 45)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = view_top - VIEW_BOTTOM_Y
	camera.far = 180
	camera.current = true

func _create_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	touch = TOUCH.new()
	layer.add_child(touch)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.offset_left = 190
	margin.offset_right = -200
	margin.offset_top = -170
	margin.offset_bottom = -16
	var layout := VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(layout)
	layout.add_theme_constant_override("separation", 6)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(spacer)
	status_panel = PanelContainer.new()
	status_panel.add_theme_stylebox_override("panel", _hud_style(Color(0.025, 0.12, 0.15, 0.68), Color("#467c7e")))
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(status_panel)
	status = Label.new()
	status.clip_text = true
	status.add_theme_font_size_override("font_size", 16)
	status.add_theme_color_override("font_color", Color("#b5ddd5"))
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_child(status)
	var readouts := HBoxContainer.new()
	readouts.add_theme_constant_override("separation", 6)
	readouts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(readouts)
	for item in [["TIME", "time"], ["HULL", "hull"], ["CONVOY", "convoy"], ["TORPEDOES", "torpedoes"], ["SUNK", "kills"], ["SCORE", "score"]]:
		readouts.add_child(_readout(item[0], item[1]))
	_create_pause_panel(root)
	_refresh_hud()

func _create_pause_panel(root: Control) -> void:
	pause_panel = ColorRect.new()
	(pause_panel as ColorRect).color = Color(0.0, 0.05, 0.08, 0.72)
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.visible = false
	root.add_child(pause_panel)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title := Label.new()
	title.text = "PATROL PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)
	var resume_button := Button.new()
	resume_button.name = "ResumeButton"
	resume_button.text = "RESUME"
	resume_button.custom_minimum_size = Vector2(260, 60)
	_style_hud_button(resume_button)
	resume_button.pressed.connect(toggle_pause)
	box.add_child(resume_button)
	var abort_button := Button.new()
	abort_button.name = "AbortButton"
	abort_button.text = "ABORT"
	abort_button.custom_minimum_size = Vector2(260, 60)
	_style_hud_button(abort_button)
	abort_button.pressed.connect(func() -> void: _finish(false, "Patrol aborted."))
	box.add_child(abort_button)
	touch.reserve_control(resume_button)
	touch.reserve_control(abort_button)

func _hud_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

func _readout(title: String, key: String) -> Control:
	var panel := MarginContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_constant_override("margin_left", 6)
	panel.add_theme_constant_override("margin_right", 6)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = title
	hud_headings[key] = heading
	heading.add_theme_font_size_override("font_size", 12)
	heading.add_theme_color_override("font_color", Color("#8abdb8"))
	heading.add_theme_constant_override("outline_size", 2)
	heading.add_theme_color_override("font_outline_color", Color("#081b20"))
	column.add_child(heading)
	var value := Label.new()
	value.add_theme_font_size_override("font_size", 20)
	value.add_theme_color_override("font_color", Color("#edf8e9"))
	value.add_theme_constant_override("outline_size", 2)
	value.add_theme_color_override("font_outline_color", Color("#081b20"))
	column.add_child(value)
	hud_values[key] = value
	if key == "hull":
		hull_bar = ProgressBar.new()
		hull_bar.custom_minimum_size.y = 5
		hull_bar.show_percentage = false
		var bar_background := StyleBoxFlat.new()
		bar_background.bg_color = Color("#173b3b")
		hull_fill = StyleBoxFlat.new()
		hull_fill.bg_color = Color("#7dd9b2")
		hull_bar.add_theme_stylebox_override("background", bar_background)
		hull_bar.add_theme_stylebox_override("fill", hull_fill)
		column.add_child(hull_bar)
	return panel

func _style_hud_button(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var background := Color("#12383d")
		if state == "hover":
			background = Color("#225459")
		elif state == "pressed":
			background = Color("#1b6460")
		elif state == "disabled":
			background = Color("#172a2c")
		background.a = 0.8
		var style := _hud_style(background, Color("#6aaba5"))
		if state == "focus":
			style.draw_center = false
			style.border_color = Color("#f0e2b9")
			style.set_border_width_all(2)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#d8f2e8"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("#9bb2ab"))

func _set_hud_color(label: Label, color: Color) -> void:
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)

func _process(delta: float) -> void:
	if ended or paused:
		return
	elapsed += delta
	var viewport_size := get_viewport().get_visible_rect().size
	var half_width := camera.size * 0.5 * viewport_size.x / maxf(viewport_size.y, 1.0)
	surface_ship.position.x = wrapf(surface_ship.position.x - SURFACE_SHIP_SPEED * delta, -half_width - SURFACE_WAKE_END, half_width + SURFACE_SHIP_BOW)
	surface_ship.position.y = WATER_SURFACE_Y + 0.075 * sin(surface_ship.position.x * 1.7 + elapsed * 1.2) * sin(elapsed * 0.7)
	water_material.set_shader_parameter("wave_time", elapsed)
	wake_material.set_shader_parameter("wave_time", elapsed)
	sky_material.set_shader_parameter("wave_time", elapsed)
	beam_material.set_shader_parameter("wave_time", elapsed)
	enemy_timer -= delta
	charge_timer -= delta
	fire_timer -= delta
	invulnerable = maxf(0, invulnerable - delta)
	var direction := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	)
	if touch.steering.length() > direction.length():
		direction = touch.steering
	direction = direction.limit_length(1.0)
	var speed := PLAYER_SUB_SPEED * speed_scale
	player.set_propulsion(1.0)
	player.position.x = clampf(player.position.x + direction.x * speed * delta, -16.0, 8.0)
	player.position.y = clampf(player.position.y - direction.y * speed * delta, -7.0, 6.0)
	for rock in seabed:
		rock.position.x -= 2.0 * delta
		if rock.position.x < -SCENERY_SPAN / 2.0:
			rock.position.x = wrapf(rock.position.x, -SCENERY_SPAN / 2.0, SCENERY_SPAN / 2.0)
	if (Input.is_key_pressed(KEY_SPACE) or touch.firing) and fire_timer <= 0.0:
		fire()
	if enemy_timer <= 0.0:
		if enemies.size() < ENEMY_LIMIT:
			if mission == "deep" and not boss_spawned and kills >= goal / 2:
				_spawn_enemy(true)
			else:
				_spawn_enemy()
		enemy_timer = ENEMY_INTERVALS[mission]
	_update_mission_objects(delta)
	if charge_timer <= 0.0:
		if charges.size() < CHARGE_LIMIT and absf(surface_ship.position.x + CHARGE_STERN_X) < half_width:
			_spawn_charge()
			charge_timer = 7.0
		else:
			charge_timer = 0.5
	_update_enemies(delta)
	_update_torpedoes(delta)
	_update_enemy_torpedoes(delta)
	_update_charges(delta)
	_update_explosions(delta)
	_update_debris(delta)
	_update_air_raid(delta)
	if hull <= 0:
		_finish(false, "Your submarine was lost.")
	elif convoy <= 0:
		_finish(false, "The convoy was lost.")
	elif mission == "escort" and elapsed >= goal_time:
		_finish(true, "The convoy reached safe waters.")
	elif mission == "minefield" and mines_cleared >= goal:
		_finish(true, "The approach is clear of mines.")
	elif mission == "minefield" and mines_spawned >= goal + MINE_SPARES and mines.is_empty() and mines_cleared < goal:
		_finish(false, "Too many mines slipped through the field.")
	elif mission == "deep" and kills >= goal and boss_sunk:
		_finish(true, "The enemy fleet and its flagship are destroyed.")
	elif mission == "volcanic" and capsules_collected >= goal:
		_finish(true, "All research capsules were recovered.")
	_refresh_hud()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P or event.keycode == KEY_ESCAPE:
			toggle_pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and not ended and not paused and is_instance_valid(pause_panel):
		toggle_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not ended:
		toggle_pause()

func toggle_pause() -> void:
	if ended:
		return
	paused = not paused
	touch.reset_controls()
	pause_panel.visible = paused
	suspended_particles.speed_scale = 0.0 if paused else 1.0
	if is_instance_valid(bomber_audio):
		bomber_audio.stream_paused = paused
	if is_instance_valid(aircraft):
		(aircraft as SUBMARINE).set_propulsion(1.0, paused)
	player.set_propulsion(1.0, paused)
	for enemy in enemies:
		var boat := enemy["node"] as SUBMARINE
		boat.set_propulsion(1.0, paused)
	for shot in torpedoes + enemy_torpedoes:
		var projectile := shot["node"] as SUBMARINE
		projectile.set_propulsion(1.0, paused)
		projectile.get_node("TorpedoSound").stream_paused = paused
	_refresh_hud()

func _spawn_enemy(boss: bool = false) -> void:
	var enemy: Node3D = MODELS.submarine(boss_class if boss and not boss_class.is_empty() else enemy_class)
	enemy.position = Vector3(ENEMY_SPAWN_X, rng.randf_range(-5, 4), 0)
	enemy.rotation.y = PI / 2.0
	add_child(enemy)
	var marker := Label3D.new()
	marker.text = "%s: %s" % [BOSS_LABEL, boss_class if not boss_class.is_empty() else enemy_class] if boss else enemy_class
	marker.font_size = 32
	marker.pixel_size = 0.012
	marker.position.y = 2.0
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	enemy.add_child(marker)
	if boss:
		boss_spawned = true
		marker.modulate = Color("#ffbd65")
	enemies.append({"node": enemy, "marker": marker, "fire_timer": rng.randf_range(0.8, 1.4), "health": BOSS_HEALTH if boss else 1, "boss": boss})

func _fire_enemy_torpedo(enemy: Node3D) -> void:
	var projectile: Node3D = MODELS.torpedo(true)
	projectile.position = enemy.position + Vector3(-4.3, 0, 0)
	var direction := Vector3.LEFT
	add_child(projectile)
	projectile.look_at(projectile.position + direction, Vector3.BACK)
	_start_torpedo_sound(projectile)
	enemy_torpedoes.append({"node": projectile, "direction": direction, "life": 6.0})
	feedback.emit("fire")

func _spawn_charge() -> void:
	var charge: Node3D = MODELS.charge()
	charge.position = surface_ship.position + Vector3(CHARGE_STERN_X, 0.3, 0)
	add_child(charge)
	charges.append(charge)
	feedback.emit("charge_drop")

func _start_torpedo_sound(projectile: Node3D) -> void:
	var sound := AudioStreamPlayer.new()
	sound.name = "TorpedoSound"
	sound.stream = torpedo_stream
	sound.volume_db = linear_to_db(effects_level * 0.5)
	projectile.add_child(sound)
	sound.play()

func fire() -> void:
	if ended or paused or fire_timer > 0.0 or torpedo_ammo <= 0 or torpedoes.size() >= TORPEDO_LIMIT:
		return
	var projectile: Node3D = MODELS.torpedo()
	projectile.position = player.position + Vector3(4.5, 0, 0)
	projectile.rotation.y = -PI / 2.0
	add_child(projectile)
	_start_torpedo_sound(projectile)
	torpedoes.append({"node": projectile, "life": 4.0, "damage": 1 + torpedo_bonus, "speed": 1.0})
	torpedo_ammo -= 1
	fire_timer = reload_time
	feedback.emit("fire")
	_refresh_hud()

func _update_enemies(delta: float) -> void:
	for index in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[index]
		var node: Node3D = enemy["node"]
		var marker: Label3D = enemy["marker"]
		marker.visible = enemy["boss"]
		node.position.x -= ENEMY_SUB_SPEED * enemy_speed_scale * delta
		enemy["fire_timer"] -= delta
		if enemy["fire_timer"] <= 0.0 and node.position.x < 19.0 and node.position.x > player.position.x + ENEMY_MIN_FIRING_DISTANCE and enemy_torpedoes.size() < ENEMY_TORPEDO_LIMIT:
			_fire_enemy_torpedo(node)
			enemy["fire_timer"] = rng.randf_range(2.5, 3.5)
		var contact := (node.position - player.position).abs()
		if contact.x < 8.5 and contact.y < 0.75 and contact.z < 1.0:
			_destroy_enemy(index, false)
			_damage_player(80, true)
		elif node.position.x < CONVOY_LINE_X:
			_remove_enemy(index)
			convoy -= 1

func _update_torpedoes(delta: float) -> void:
	for index in range(torpedoes.size() - 1, -1, -1):
		var shot: Dictionary = torpedoes[index]
		var node: Node3D = shot["node"]
		var direction := Vector3.RIGHT
		var previous := node.position
		node.position += direction * PLAYER_TORPEDO_SPEED * float(shot["speed"]) * delta
		node.look_at(node.position + direction, Vector3.BACK)
		shot["life"] -= delta
		var hit := -1
		for enemy_index in range(enemies.size()):
			var enemy: Node3D = enemies[enemy_index]["node"]
			var segment := node.position - previous
			var fraction := clampf((enemy.position - previous).dot(segment) / segment.length_squared(), 0.0, 1.0) if segment.length_squared() > 0 else 0.0
			if (previous + segment * fraction).distance_to(enemy.position) < 0.75:
				hit = enemy_index
				break
		if hit >= 0:
			_hit_enemy(hit, int(shot["damage"]))
		if hit >= 0 or shot["life"] <= 0:
			node.queue_free()
			torpedoes.remove_at(index)

func _update_enemy_torpedoes(delta: float) -> void:
	for index in range(enemy_torpedoes.size() - 1, -1, -1):
		var shot: Dictionary = enemy_torpedoes[index]
		var node: Node3D = shot["node"]
		var previous := node.position
		node.position += shot["direction"] * ENEMY_TORPEDO_SPEED * delta
		shot["life"] -= delta
		var segment := node.position - previous
		var fraction := clampf((player.position - previous).dot(segment) / segment.length_squared(), 0.0, 1.0) if segment.length_squared() > 0 else 0.0
		if (previous + segment * fraction).distance_to(player.position) < 1.5:
			_damage_player(15)
			node.queue_free()
			enemy_torpedoes.remove_at(index)
		elif shot["life"] <= 0 or node.position.x < -25 or absf(node.position.y) > 12:
			node.queue_free()
			enemy_torpedoes.remove_at(index)

func _spawn_explosion(at: Vector3, size: float = 1.0, duration: float = 1.1, follow_player: bool = false) -> void:
	if explosions.size() >= EXPLOSION_LIMIT:
		explosions[0]["node"].queue_free()
		explosions.pop_front()
	var blast: Node3D = MODELS.explosion()
	blast.position = at
	blast.scale = Vector3.ONE * size * 0.8
	add_child(blast)
	explosions.append({"node": blast, "elapsed": 0.0, "size": size, "duration": duration, "follow_player": follow_player})

func _update_explosions(delta: float) -> void:
	for index in range(explosions.size() - 1, -1, -1):
		var effect: Dictionary = explosions[index]
		effect["elapsed"] += delta
		var progress := clampf(float(effect["elapsed"]) / float(effect["duration"]), 0.0, 1.0)
		var blast: Node3D = effect["node"]
		blast.scale = Vector3.ONE * float(effect["size"]) * (0.8 + progress * 0.45)
		if effect["follow_player"]:
			blast.position = player.position + Vector3(0, 0, 0.8)
		var sprite := blast.get_child(0) as Sprite3D
		sprite.frame = mini(7, int(progress * 8))
		sprite.modulate.a = minf(1.0, (1.0 - progress) * 4)
		if progress >= 1.0:
			blast.queue_free()
			explosions.remove_at(index)

func _break_vessel(vessel: Node3D) -> void:
	# Fragments of one wreck share this record so only the first to surface can be spotted.
	var wreck := {"spotted": false}
	for child in vessel.find_children("*", "MeshInstance3D", true, false):
		var piece := child as MeshInstance3D
		if debris.size() >= DEBRIS_LIMIT:
			debris[0]["node"].queue_free()
			debris.pop_front()
		var fragment := MeshInstance3D.new()
		fragment.mesh = piece.mesh
		fragment.material_override = piece.material_override
		add_child(fragment)
		fragment.global_transform = piece.global_transform
		# Recenter the real mesh around its own bounds so hull sections tumble individually.
		var center := piece.mesh.get_aabb().get_center()
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.global_position = piece.to_global(center)
		fragment.reparent(pivot, true)
		var hull_piece := piece.name.begins_with("HullSection")
		var angle := rng.randf_range(0, TAU)
		debris.append({
			"node": pivot,
			"velocity": Vector3(cos(angle) * 3.0, sin(angle) * 2.5, rng.randf_range(-0.3, 0.3)),
			"spin": Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8), rng.randf_range(-1.2, 1.2)),
			"buoyancy": -0.8 if hull_piece else DEBRIS_BUOYANCY,
			"life": SINKING_DEBRIS_LIFE if hull_piece else FLOATING_DEBRIS_LIFE,
			"surfaced": false,
			"bob": rng.randf_range(0, TAU),
			"wreck": wreck
		})

func _update_debris(delta: float) -> void:
	for index in range(debris.size() - 1, -1, -1):
		var fragment: Dictionary = debris[index]
		var node: Node3D = fragment["node"]
		if fragment["surfaced"]:
			node.position.y = WATER_SURFACE_Y + 0.06 * sin(elapsed * 1.4 + float(fragment["bob"]))
			fragment["spin"] *= exp(-1.5 * delta)
			node.rotation += fragment["spin"] * delta
		else:
			var velocity: Vector3 = fragment["velocity"]
			velocity *= exp(-1.1 * delta)
			velocity.y += float(fragment["buoyancy"]) * delta
			fragment["velocity"] = velocity
			node.position += velocity * delta
			node.rotation += fragment["spin"] * delta
			node.position.y = maxf(node.position.y, -10.5)
			if node.position.y <= -10.5:
				fragment["velocity"] = Vector3.ZERO
				fragment["spin"] = Vector3.ZERO
			elif float(fragment["buoyancy"]) > 0 and node.position.y >= WATER_SURFACE_Y:
				node.position.y = WATER_SURFACE_Y
				fragment["surfaced"] = true
				fragment["velocity"] = Vector3.ZERO
				fragment["life"] = SURFACED_DEBRIS_LIFE
				var wreck: Dictionary = fragment["wreck"]
				if not wreck["spotted"]:
					wreck["spotted"] = true
					_alert_aircraft(node.position.x)
		fragment["life"] -= delta
		node.scale = Vector3.ONE * clampf(float(fragment["life"]), 0.0, 1.0)
		if fragment["life"] <= 0:
			node.queue_free()
			debris.remove_at(index)

func _update_charges(delta: float) -> void:
	for index in range(charges.size() - 1, -1, -1):
		var charge := charges[index]
		var previous_y := charge.position.y
		charge.position.y -= 3.5 * delta
		var floor_y := _seabed_height(charge.position.x)
		var closest_y := clampf(player.position.y, charge.position.y, previous_y)
		var hit_player := Vector2(charge.position.x - player.position.x, closest_y - player.position.y).length() < 1.5 and closest_y >= floor_y
		if hit_player or charge.position.y <= floor_y:
			charge.position.y = closest_y if hit_player else floor_y
			_spawn_explosion(charge.position)
			feedback.emit("charge_blast")
			if hit_player:
				_damage_player(20)
			charge.queue_free()
			charges.remove_at(index)

func _seabed_height(x: float) -> float:
	var nearest := seabed[0]
	for tile in seabed:
		if absf(x - tile.position.x) < absf(x - nearest.position.x):
			nearest = tile
	var local_x := clampf(x - nearest.position.x, -13.0, 13.0)
	var left := floorf((local_x + 13.0) / 0.25) * 0.25 - 13.0
	var right := minf(left + 0.25, 13.0)
	var variant: int = nearest.get_meta("variant")
	return lerpf(SEABED.height(left, variant), SEABED.height(right, variant), (local_x - left) / 0.25)

func _remove_enemy(index: int) -> void:
	var node: Node3D = enemies[index]["node"]
	if enemies[index].get("boss", false) and not boss_sunk:
		boss_spawned = false
	node.queue_free()
	enemies.remove_at(index)

func _damage_player(amount: int, collision: bool = false) -> void:
	if invulnerable > 0 and not collision:
		return
	amount = maxi(1, amount - armor * ARMOR_STEP)
	damage_taken += amount
	hull = maxi(0, hull - amount)
	invulnerable = 1.2
	_spawn_explosion(player.position + Vector3(0, 0, 0.8), 0.22, 0.45, true)
	feedback.emit("hit")

func _hit_enemy(index: int, damage: int = 1) -> void:
	enemies[index]["health"] -= damage
	if enemies[index]["health"] > 0:
		_spawn_explosion(enemies[index]["node"].position, 0.5, 0.6)
		score += 25
		feedback.emit("hit")
		return
	_destroy_enemy(index)

func _destroy_enemy(index: int, scored: bool = true) -> void:
	if scored and enemies[index].get("boss", false):
		boss_sunk = true
		score += 400
	_spawn_explosion(enemies[index]["node"].position)
	_break_vessel(enemies[index]["node"])
	_remove_enemy(index)
	if scored:
		kills += 1
		score += 100
		if kills == 5 or kills == 12:
			hull = mini(100, hull + 30)
	feedback.emit("sink")

## Surfaced wreckage may be spotted by a patrolling bomber, which then raids that spot.
func _alert_aircraft(wreck_x: float, chance: float = AIR_SPOT_CHANCE) -> void:
	if era != "ww2" or rng.randf() >= chance:
		return
	if air_alert >= 0 or is_instance_valid(aircraft):
		if air_queue.size() < AIR_QUEUE_LIMIT:
			air_queue.append(wreck_x)
		return
	_schedule_raid(wreck_x)

func _schedule_raid(wreck_x: float) -> void:
	air_alert = maxf(rng.randf_range(AIR_ARRIVAL_MIN, AIR_ARRIVAL_MAX), air_cooldown)
	air_target_x = wreck_x
	feedback.emit("alarm")

func _bomb_strikes(x: float, previous_y: float, y: float, target: Vector3) -> bool:
	# Sweep the bomb's fall this frame against the target hull's side profile.
	return absf(x - target.x) < HULL_HALF_LENGTH and y - BOMB_NOSE <= target.y + HULL_HALF_HEIGHT and previous_y + BOMB_NOSE >= target.y - HULL_HALF_HEIGHT

func _update_air_raid(delta: float) -> void:
	air_cooldown = maxf(0, air_cooldown - delta)
	if air_alert < 0 and not is_instance_valid(aircraft) and not air_queue.is_empty():
		_schedule_raid(air_queue.pop_front())
	if air_alert >= 0:
		air_alert -= delta
		if air_alert <= 0:
			air_alert = -1
			aircraft = MODELS.bomber()
			aircraft.position = Vector3(25, WATER_SURFACE_Y + 1.0, 0)
			add_child(aircraft)
			bomber_audio = AudioStreamPlayer3D.new()
			bomber_audio.stream = bomber_stream
			bomber_audio.volume_db = linear_to_db(bomber_level)
			bomber_audio.unit_size = 40.0
			bomber_audio.max_distance = 100.0
			aircraft.add_child(bomber_audio)
			bomber_audio.play()
			air_bomb_ready = true
			air_drop_x = air_target_x + rng.randf_range(-AIR_AIM_ERROR, AIR_AIM_ERROR)
			air_cooldown = 12.0
	if is_instance_valid(aircraft):
		aircraft.position.x -= 12.0 * delta
		if air_bomb_ready and aircraft.position.x <= air_drop_x and bombs.size() < BOMB_LIMIT:
			var bomb: Node3D = MODELS.bomb()
			bomb.position = aircraft.position + Vector3(0, -0.3, 0)
			add_child(bomb)
			bombs.append({"node": bomb, "speed": 1.0, "life": 8.0})
			feedback.emit("bomb_drop")
			air_bomb_ready = false
		if aircraft.position.x < -27:
			aircraft.queue_free()
			aircraft = null
	for index in range(bombs.size() - 1, -1, -1):
		var payload: Dictionary = bombs[index]
		var bomb: Node3D = payload["node"]
		payload["speed"] += 2.2 * delta
		var previous_y := bomb.position.y
		bomb.position.y -= payload["speed"] * delta
		payload["life"] -= delta
		var hit_player := _bomb_strikes(bomb.position.x, previous_y, bomb.position.y, player.position)
		var hit_enemy := -1
		if not hit_player:
			for enemy_index in range(enemies.size()):
				if _bomb_strikes(bomb.position.x, previous_y, bomb.position.y, enemies[enemy_index]["node"].position):
					hit_enemy = enemy_index
					break
		if hit_player or hit_enemy >= 0 or bomb.position.y - BOMB_NOSE <= _seabed_height(bomb.position.x):
			_spawn_explosion(bomb.position)
			feedback.emit("bomb")
			if hit_player:
				_damage_player(30)
			elif hit_enemy >= 0:
				# Friendly fire: the Luftwaffe sinks its own boat; the player earns no credit.
				_destroy_enemy(hit_enemy, false)
			bomb.queue_free()
			bombs.remove_at(index)
		elif payload["life"] <= 0:
			bomb.queue_free()
			bombs.remove_at(index)

func _set_objective_hud() -> void:
	var heading: String = "TIME"
	var text: String = "%02d SEC" % ceili(maxf(0, goal_time - elapsed))
	if mission == "minefield":
		heading = "MINES"
		text = "%d / %d" % [mines_cleared, goal]
	elif mission == "deep":
		heading = "FLEET"
		text = "%d / %d%s" % [mini(kills, goal), goal, "" if boss_sunk else " + BOSS"]
	elif mission == "volcanic":
		heading = "CAPSULES"
		text = "%d / %d" % [capsules_collected, goal]
	hud_headings["time"].text = heading
	hud_values["time"].text = text

func _update_mission_objects(delta: float) -> void:
	if mission == "minefield":
		mine_timer -= delta
		if mine_timer <= 0.0 and mines_spawned < goal + MINE_SPARES:
			_spawn_mine()
			mine_timer = 3.0
		_update_mines(delta)
	elif mission == "volcanic":
		capsule_timer -= delta
		if capsule_timer <= 0.0 and capsules.size() + capsules_collected < goal:
			_spawn_capsule()
			capsule_timer = 4.0
		_update_capsules(delta)

func _spawn_mine() -> void:
	var mine := Node3D.new()
	mine.position = Vector3(ENEMY_SPAWN_X, rng.randf_range(-5.0, 4.0), 0)
	MODELS.part(mine, SphereMesh.new(), Vector3.ZERO, Color("#3a4a46"))
	for angle in range(0, 360, 60):
		var spike := MODELS.part(mine, CylinderMesh.new(), Vector3.ZERO, Color("#c9b27a"), Vector3(0, 0, deg_to_rad(angle)))
		(spike.mesh as CylinderMesh).top_radius = 0.05
		(spike.mesh as CylinderMesh).bottom_radius = 0.12
		(spike.mesh as CylinderMesh).height = 2.2
	add_child(mine)
	mines.append({"node": mine})
	mines_spawned += 1

func _update_mines(delta: float) -> void:
	for index in range(mines.size() - 1, -1, -1):
		var node: Node3D = mines[index]["node"]
		node.position.x -= MINE_SPEED * delta
		node.rotation.z += delta
		var cleared := false
		for shot_index in range(torpedoes.size() - 1, -1, -1):
			var shot_node: Node3D = torpedoes[shot_index]["node"]
			if shot_node.position.distance_to(node.position) < 1.4:
				shot_node.queue_free()
				torpedoes.remove_at(shot_index)
				cleared = true
				break
		if cleared:
			_spawn_explosion(node.position, 0.8, 0.8)
			feedback.emit("sink")
			mines_cleared += 1
			score += 75
		elif (node.position - player.position).length() < 1.6:
			_spawn_explosion(node.position, 0.8, 0.8)
			_damage_player(30, true)
		elif node.position.x < CONVOY_LINE_X:
			convoy -= 1
		else:
			continue
		node.queue_free()
		mines.remove_at(index)

func _spawn_capsule() -> void:
	var capsule := Node3D.new()
	capsule.position = Vector3(ENEMY_SPAWN_X, rng.randf_range(-5.0, 4.0), 0)
	var body := MODELS.part(capsule, CapsuleMesh.new(), Vector3.ZERO, Color("#ffbd65"), Vector3(0, 0, PI / 2.0))
	(body.mesh as CapsuleMesh).radius = 0.5
	(body.mesh as CapsuleMesh).height = 1.8
	body.material_override.emission_enabled = true
	body.material_override.emission = Color("#ff8a30")
	add_child(capsule)
	capsules.append({"node": capsule})

func _update_capsules(delta: float) -> void:
	for index in range(capsules.size() - 1, -1, -1):
		var node: Node3D = capsules[index]["node"]
		node.position.x -= MINE_SPEED * delta
		node.position.y += 0.4 * sin(elapsed * 2.0 + node.position.x) * delta
		if (node.position - player.position).length() < 2.2:
			capsules_collected += 1
			score += 150
			feedback.emit("sonar")
		elif node.position.x < CONVOY_LINE_X:
			capsule_timer = minf(capsule_timer, 1.0)
		else:
			continue
		node.queue_free()
		capsules.remove_at(index)

func _refresh_hud() -> void:
	if hud_values.is_empty():
		return
	var tube_status := "EMPTY" if torpedo_ammo == 0 else ("%ds" % ceili(fire_timer) if fire_timer > 0 else "READY")
	_set_objective_hud()
	hud_values["hull"].text = "%d%%" % hull
	hud_values["convoy"].text = "%d / 3" % convoy
	hud_values["torpedoes"].text = "%d / %d  %s" % [torpedo_ammo, TORPEDO_CAPACITY, tube_status]
	hud_values["kills"].text = "%02d" % kills
	hud_values["score"].text = "%06d" % score
	hull_bar.value = hull
	var hull_color := Color("#ff8670") if hull <= 30 else Color("#7dd9b2")
	_set_hud_color(hud_values["hull"], hull_color)
	if hull_fill.bg_color != hull_color:
		hull_fill.bg_color = hull_color
	_set_hud_color(hud_values["torpedoes"], Color("#ffbd65") if torpedo_ammo == 0 or fire_timer > 0 else Color("#edf8e9"))
	status_panel.visible = paused or air_alert >= 0 or is_instance_valid(aircraft) or not bombs.is_empty()
	if paused:
		status.text = "PATROL PAUSED"
		_set_hud_color(status, Color("#ffdf9e"))
	elif air_alert >= 0:
		status.text = "LUFTWAFFE ALERT %ds  •  Bomber spotted the wreckage - steer clear" % ceili(air_alert)
		_set_hud_color(status, Color("#ffbd65"))
	elif is_instance_valid(aircraft) or not bombs.is_empty():
		status.text = "AIR RAID  •  Avoid the falling bombs!"
		_set_hud_color(status, Color("#ff8670"))
	else:
		status.text = ""

func _finish(success: bool, reason: String) -> void:
	if ended:
		return
	ended = true
	if is_instance_valid(bomber_audio):
		bomber_audio.stop()
	for shot in torpedoes + enemy_torpedoes:
		var projectile := shot["node"] as SUBMARINE
		projectile.set_propulsion(0.0, true)
		projectile.get_node("TorpedoSound").stop()
	finished.emit(success, score, reason)
