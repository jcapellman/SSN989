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
const WATER_SURFACE_Y := 9.6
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

var player: SUBMARINE
var camera: Camera3D
var touch: Control
var hud_values: Dictionary = {}
var hull_bar: ProgressBar
var hull_fill: StyleBoxFlat
var status: Label
var status_panel: PanelContainer
var sonar_button: Button
var silent_button: Button
var pause_button: Button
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
var air_drop_timer := 0.0
var air_drops := 0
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
var sonar_timer := 0.0
var sonar_cooldown := 0.0
var silent_timer := 0.0
var silent_cooldown := 0.0
var invulnerable := 0.0
var ended := false
var paused := false
var rng := RandomNumberGenerator.new()
var player_profile: Dictionary
var enemy_profile: Dictionary
var player_class: String
var enemy_class: String
var era := "ww2"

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
	var sky := MeshInstance3D.new()
	sky.name = "MoonlitSky"
	var sky_mesh := QuadMesh.new()
	sky_mesh.size = Vector2(60, 2.4)
	sky.mesh = sky_mesh
	sky.position = Vector3(0, WATER_SURFACE_Y + 1.2, -15)
	sky_material = ShaderMaterial.new()
	sky_material.shader = preload("res://art/moonlit_sky.gdshader")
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
	surface_ship = SURFACE_SHIPS.create(era)
	surface_ship.position = Vector3(-12, WATER_SURFACE_Y, -4)
	add_child(surface_ship)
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
	player = MODELS.submarine(player_profile, false, player_class)
	player.position = Vector3(-10, 0, 0)
	player.rotation.y = -PI / 2.0
	add_child(player)
	camera = Camera3D.new()
	camera.position = Vector3(0, 0, 45)
	add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 24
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(row)
	sonar_button = Button.new()
	sonar_button.custom_minimum_size = Vector2(170, 52)
	_style_hud_button(sonar_button)
	sonar_button.pressed.connect(use_sonar)
	row.add_child(sonar_button)
	silent_button = Button.new()
	silent_button.custom_minimum_size = Vector2(200, 52)
	_style_hud_button(silent_button)
	silent_button.pressed.connect(use_silent)
	row.add_child(silent_button)
	pause_button = Button.new()
	pause_button.text = "PAUSE"
	pause_button.custom_minimum_size = Vector2(110, 52)
	_style_hud_button(pause_button)
	pause_button.pressed.connect(toggle_pause)
	row.add_child(pause_button)
	var exit_button := Button.new()
	exit_button.text = "ABORT"
	exit_button.custom_minimum_size = Vector2(100, 52)
	_style_hud_button(exit_button)
	exit_button.pressed.connect(func() -> void: _finish(false, "Patrol aborted."))
	row.add_child(exit_button)
	for button in [sonar_button, silent_button, pause_button, exit_button]:
		touch.reserve_control(button)
	_refresh_hud()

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
	sonar_timer = maxf(0, sonar_timer - delta)
	sonar_cooldown = maxf(0, sonar_cooldown - delta)
	silent_timer = maxf(0, silent_timer - delta)
	silent_cooldown = maxf(0, silent_cooldown - delta)
	invulnerable = maxf(0, invulnerable - delta)
	var direction := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	)
	if touch.steering.length() > direction.length():
		direction = touch.steering
	direction = direction.limit_length(1.0)
	var speed := PLAYER_SUB_SPEED * (0.5 if silent_timer > 0 else 1.0)
	player.set_propulsion(0.35 if silent_timer > 0 else 1.0)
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
			_spawn_enemy()
		enemy_timer = 4.0
	if charge_timer <= 0.0:
		if silent_timer <= 0.0 and charges.size() < CHARGE_LIMIT and absf(surface_ship.position.x + CHARGE_STERN_X) < half_width:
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
	elif elapsed >= DURATION:
		_finish(true, "The convoy reached safe waters.")
	_refresh_hud()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q:
			use_sonar()
		elif event.keycode == KEY_F:
			use_silent()
		elif event.keycode == KEY_P:
			toggle_pause()
		elif event.keycode == KEY_ESCAPE:
			toggle_pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and not ended and not paused and is_instance_valid(pause_button):
		toggle_pause()

func toggle_pause() -> void:
	if ended:
		return
	paused = not paused
	touch.reset_controls()
	pause_button.text = "RESUME" if paused else "PAUSE"
	suspended_particles.speed_scale = 0.0 if paused else 1.0
	if is_instance_valid(bomber_audio):
		bomber_audio.stream_paused = paused
	player.set_propulsion(0.35 if silent_timer > 0 else 1.0, paused)
	for enemy in enemies:
		var boat := enemy["node"] as SUBMARINE
		boat.set_propulsion(1.0, paused)
	for shot in torpedoes + enemy_torpedoes:
		var projectile := shot["node"] as SUBMARINE
		projectile.set_propulsion(1.0, paused)
		projectile.get_node("TorpedoSound").stream_paused = paused
	_refresh_hud()

func _spawn_enemy() -> void:
	var enemy: Node3D = MODELS.submarine(enemy_profile, true, enemy_class)
	enemy.position = Vector3(ENEMY_SPAWN_X, rng.randf_range(-5, 4), 0)
	enemy.rotation.y = PI / 2.0
	add_child(enemy)
	var marker := Label3D.new()
	marker.text = "TYPE VIIB"
	marker.font_size = 32
	marker.pixel_size = 0.012
	marker.position.y = 2.0
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	enemy.add_child(marker)
	enemies.append({"node": enemy, "marker": marker, "fire_timer": rng.randf_range(0.8, 1.4)})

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
	torpedoes.append({"node": projectile, "life": 4.0})
	torpedo_ammo -= 1
	fire_timer = TORPEDO_RELOAD
	feedback.emit("fire")
	_refresh_hud()

func use_sonar() -> void:
	if ended or paused or sonar_cooldown > 0:
		return
	sonar_timer = 7.0
	sonar_cooldown = 9.0
	feedback.emit("sonar")
	_refresh_hud()

func use_silent() -> void:
	if ended or paused or silent_cooldown > 0:
		return
	silent_timer = 6.0
	silent_cooldown = 18.0
	_refresh_hud()

func _update_enemies(delta: float) -> void:
	for index in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[index]
		var node: Node3D = enemy["node"]
		var marker: Label3D = enemy["marker"]
		marker.visible = sonar_timer > 0
		node.position.x -= ENEMY_SUB_SPEED * delta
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
		node.position += direction * PLAYER_TORPEDO_SPEED * delta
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
			_destroy_enemy(hit)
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
			"buoyancy": -0.8 if hull_piece else 0.3,
			"life": 5.0
		})

func _update_debris(delta: float) -> void:
	for index in range(debris.size() - 1, -1, -1):
		var fragment: Dictionary = debris[index]
		var node: Node3D = fragment["node"]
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
	node.queue_free()
	enemies.remove_at(index)

func _damage_player(amount: int, collision: bool = false) -> void:
	if invulnerable > 0 and not collision:
		return
	hull = maxi(0, hull - amount)
	invulnerable = 1.2
	_spawn_explosion(player.position + Vector3(0, 0, 0.8), 0.22, 0.45, true)
	feedback.emit("hit")

func _destroy_enemy(index: int, scored: bool = true) -> void:
	_spawn_explosion(enemies[index]["node"].position)
	_break_vessel(enemies[index]["node"])
	_remove_enemy(index)
	if scored:
		kills += 1
		score += 100
	feedback.emit("sink")
	_alert_aircraft()

func _alert_aircraft() -> void:
	if air_alert >= 0 or is_instance_valid(aircraft):
		return
	air_alert = maxf(3.0, air_cooldown)
	air_target_x = player.position.x
	feedback.emit("alarm")

func _update_air_raid(delta: float) -> void:
	air_cooldown = maxf(0, air_cooldown - delta)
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
			air_drops = 3
			air_drop_timer = 0.0
			air_cooldown = 12.0
	if is_instance_valid(aircraft):
		aircraft.position.x -= 12.0 * delta
		air_drop_timer -= delta
		if aircraft.position.x <= air_target_x + 2.5 and air_drops > 0 and air_drop_timer <= 0 and bombs.size() < BOMB_LIMIT:
			var bomb: Node3D = MODELS.bomb()
			bomb.position = aircraft.position + Vector3(0, -0.3, 0)
			add_child(bomb)
			bombs.append({"node": bomb, "speed": 1.0, "life": 8.0})
			feedback.emit("bomb_drop")
			air_drops -= 1
			air_drop_timer = 0.25
		if aircraft.position.x < -27:
			aircraft.queue_free()
			aircraft = null
	for index in range(bombs.size() - 1, -1, -1):
		var payload: Dictionary = bombs[index]
		var bomb: Node3D = payload["node"]
		payload["speed"] += 2.2 * delta
		var previous := bomb.position
		bomb.position.y -= payload["speed"] * delta
		payload["life"] -= delta
		var crossed_player := absf(bomb.position.x - player.position.x) < 1.2 and previous.y >= player.position.y and bomb.position.y <= player.position.y
		if crossed_player or bomb.position.distance_to(player.position) < 1.2 or bomb.position.y < -10.0:
			_spawn_explosion(bomb.position)
			feedback.emit("bomb")
			if crossed_player or bomb.position.distance_to(player.position) < 1.2:
				_damage_player(30)
			bomb.queue_free()
			bombs.remove_at(index)
		elif payload["life"] <= 0:
			bomb.queue_free()
			bombs.remove_at(index)

func _refresh_hud() -> void:
	if hud_values.is_empty():
		return
	var tube_status := "EMPTY" if torpedo_ammo == 0 else ("%ds" % ceili(fire_timer) if fire_timer > 0 else "READY")
	hud_values["time"].text = "%02d SEC" % ceili(maxf(0, DURATION - elapsed))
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
	sonar_button.text = "SONAR  %ds" % ceili(sonar_cooldown) if sonar_cooldown > 0 else "SONAR  [Q]"
	silent_button.text = "SILENT  %ds" % ceili(silent_cooldown) if silent_cooldown > 0 else "SILENT  [F]"
	sonar_button.disabled = sonar_cooldown > 0
	silent_button.disabled = silent_cooldown > 0
	status_panel.visible = paused or air_alert >= 0 or is_instance_valid(aircraft) or not bombs.is_empty()
	if paused:
		status.text = "PATROL PAUSED"
		_set_hud_color(status, Color("#ffdf9e"))
	elif air_alert >= 0:
		status.text = "LUFTWAFFE ALERT %ds  •  Move away from your last position" % ceili(air_alert)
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
