extends Node

const PATROL = preload("res://scripts/patrol.gd")
const AUDIO = preload("res://scripts/audio.gd")
const MODELS = preload("res://scripts/models.gd")
const SURFACE_SHIPS = preload("res://scripts/surface_ships.gd")
const SAVE_PATH := "user://ssn989-native.cfg"

var screen: Node
var best_score := 0
var victories := 0
var save_warning := ""
var save_writable := true
var save_path := SAVE_PATH
var fleet: Dictionary
var music_level := 0.45
var effects_level := 0.7
var haptics := true
var audio: Node

func _ready() -> void:
	_load_progress()
	audio = AUDIO.new()
	add_child(audio)
	audio.set_music_level(music_level)
	audio.set_effect_level(effects_level)
	var file := FileAccess.open("res://data/fleet.json", FileAccess.READ)
	if file == null:
		push_error("Unable to open the fleet archive: %s" % error_string(FileAccess.get_open_error()))
		_show_error("Fleet archive data is missing. Reinstall the game.")
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		push_error("Invalid fleet archive data: %s" % json.get_error_message())
		_show_error("Fleet archive data is invalid. Reinstall the game.")
		return
	fleet = json.data
	if not fleet.has("campaigns") or not fleet["campaigns"] is Array:
		push_error("Fleet archive data has no campaign list.")
		_show_error("Fleet archive data is incomplete. Reinstall the game.")
		return
	if not fleet.has("profiles") or not fleet["profiles"] is Dictionary:
		push_error("Fleet archive has no vessel model profiles.")
		_show_error("Fleet model data is missing. Reinstall the game.")
		return
	for campaign in fleet["campaigns"]:
		for stage in campaign["fleet"]:
			for role in ["player", "enemy", "boss"]:
				if stage.has(role) and not fleet["profiles"].has(stage[role]["name"]):
					push_error("Missing model profile for %s" % stage[role]["name"])
					_show_error("Fleet model data is incomplete. Reinstall the game.")
					return
	show_menu()

func _replace_screen(next: Node) -> void:
	if is_instance_valid(screen):
		screen.queue_free()
	screen = next
	add_child(screen)

func _panel() -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_replace_screen(root)
	var background := ColorRect.new()
	background.color = Color("#081b20")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 24)
	root.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)
	return layout

func _label(text: String, font_size: int = 22) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(220, 56)
	button.add_theme_font_size_override("font_size", 21)
	button.pressed.connect(callback)
	return button

func _show_error(message: String) -> void:
	var layout := _panel()
	layout.add_child(_label(message, 25))

func _header(title: String, back_text: String, callback: Callable) -> HBoxContainer:
	var header := HBoxContainer.new()
	var heading := _label(title, 32)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	header.add_child(_button(back_text, callback))
	return header

func _menu_text(text: String, at: Vector2, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.position = at
	label.add_theme_color_override("font_color", color)
	screen.add_child(label)
	return label

func _menu_action(text: String, callback: Callable, at: Vector2, width: float, primary: bool) -> void:
	var button := _button(text, callback)
	button.position = at
	button.custom_minimum_size = Vector2(width, 68)
	var ink := Color("#061d28") if primary else Color("#c6f6ee")
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(6)
		style.bg_color = Color("#ffbd65") if primary else Color("#092a39")
		style.border_color = Color("#ffdf9e") if primary else Color("#538d94")
		style.set_border_width_all(1)
		if state == "hover":
			style.bg_color = style.bg_color.lightened(0.15)
		elif state == "pressed":
			style.bg_color = style.bg_color.darkened(0.2)
		elif state == "focus":
			style.draw_center = false
			style.border_color = Color.WHITE
			style.set_border_width_all(3)
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, ink)
	screen.add_child(button)

func show_menu() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_replace_screen(root)
	var ocean := TextureRect.new()
	ocean.texture = preload("res://art/patrol.svg")
	ocean.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ocean.pivot_offset = Vector2(900, 354)
	ocean.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ocean)
	var drift := ocean.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	drift.tween_property(ocean, "scale", Vector2(1.035, 1.035), 12.0)
	drift.tween_property(ocean, "scale", Vector2.ONE, 12.0)

	var ivory := Color("#f1f8ef")
	var mint := Color("#83e4ce")
	var pale := Color("#b6d3d9")
	_menu_text("S I L E N T   R U N N I N G", Vector2(76, 53), 21, mint)
	var title := _menu_text("SSN 989", Vector2(66, 70), 102, ivory)
	var heavy := FontVariation.new()
	heavy.base_font = ThemeDB.fallback_font
	heavy.variation_embolden = 0.6
	title.add_theme_font_override("font", heavy)
	_menu_text("1939   /   WORLD WAR II", Vector2(74, 235), 18, Color("#ffbd65"))
	_menu_text("Arctic convoy escort", Vector2(72, 262), 35, ivory)
	_menu_text("Intercept Type VIIB U-boats and keep\nthe convoy safe for 55 seconds.", Vector2(74, 320), 22, pale)
	_menu_action("BEGIN PATROL     ›", start_patrol, Vector2(72, 419), 384, true)
	_menu_action("FLEET ARCHIVE", show_archive, Vector2(72, 501), 220, false)
	_menu_action("SETTINGS", show_settings, Vector2(304, 501), 152, false)
	_menu_text("BEST SCORE   %06d      /      VICTORIES   %d" % [best_score, victories], Vector2(74, 590), 17, mint)
	_menu_text("SARGO CLASS    /    CAPT. ELIAS MORGAN", Vector2(818, 586), 18, ivory)
	var hint := "WASD / Arrows   Steer       Space   Fire       Q   Sonar       F   Silent running       P   Pause"
	if DisplayServer.is_touchscreen_available():
		hint = "Drag on the left to steer. Hold FIRE on the right to launch torpedoes."
	if not save_warning.is_empty():
		hint = save_warning
	_menu_text(hint, Vector2(74, 651), 18, pale if save_warning.is_empty() else Color("#ffbd65"))

func show_archive(campaign_index: int = 0) -> void:
	var layout := _panel()
	layout.add_child(_header("FLEET ARCHIVE", "BACK", show_menu))
	layout.add_child(_label("Browse both fleets by era. Missions and matchups are alternate history; future vessels are fictional.", 17))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	layout.add_child(tabs)
	for index in range(fleet["campaigns"].size()):
		var campaign: Dictionary = fleet["campaigns"][index]
		var tab := _button(campaign["name"], show_archive.bind(index))
		tab.custom_minimum_size = Vector2(0, 52)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.disabled = index == campaign_index
		tabs.add_child(tab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	var campaign: Dictionary = fleet["campaigns"][campaign_index]
	list.add_child(_label("%s  /  %s  —  %s" % [campaign["name"], campaign["years"], campaign["commander"]], 26))
	var surface_button := _button("VIEW SURFACE SHIP", show_surface_vessel.bind(campaign_index))
	surface_button.custom_minimum_size = Vector2(220, 48)
	surface_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.add_child(surface_button)
	for stage in campaign["fleet"]:
		var availability := "PLAYABLE" if campaign["id"] == "ww2" and stage["year"] == 1939 else "ARCHIVE ONLY"
		list.add_child(_label("%s  •  %s" % [stage["year"], availability], 20))
		for role in ["player", "enemy", "boss"]:
			if not stage.has(role):
				continue
			var vessel: Dictionary = stage[role]
			list.add_child(_label("%s: %s — %s" % [role.to_upper(), vessel["name"], vessel["detail"]], 18))
			var view_model := _button("VIEW 3D MODEL", show_vessel.bind(campaign_index, vessel, role != "player"))
			view_model.custom_minimum_size = Vector2(220, 48)
			view_model.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			list.add_child(view_model)

func show_vessel(campaign_index: int, vessel: Dictionary, enemy: bool) -> void:
	var model: Node3D = MODELS.submarine(fleet["profiles"][vessel["name"]], enemy, vessel["name"])
	model.rotation.y = -PI / 2.0
	_show_vessel_preview(campaign_index, vessel["name"], vessel["detail"], model)

func show_surface_vessel(campaign_index: int) -> void:
	var era: String = fleet["campaigns"][campaign_index]["id"]
	var spec: Dictionary = SURFACE_SHIPS.ERAS[era]
	_show_vessel_preview(campaign_index, spec["name"], spec["detail"], SURFACE_SHIPS.create(era))

func _show_vessel_preview(campaign_index: int, title: String, detail: String, model: Node3D) -> void:
	var layout := _panel()
	layout.add_child(_header(title, "BACK TO ARCHIVE", show_archive.bind(campaign_index)))
	layout.add_child(_label(detail, 20))
	var container := SubViewportContainer.new()
	container.stretch = true
	container.custom_minimum_size = Vector2(0, 330)
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1000, 330)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#183a47")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a6c5c0")
	environment.ambient_light_energy = 0.9
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -25, 0)
	world.add_child(light)
	world.add_child(model)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 4.5, 18)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.5
	world.add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.current = true
	var turn := model.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	turn.tween_property(model, "rotation:y", model.rotation.y + TAU, 24.0)
	layout.add_child(_label("Class-proportioned reconstruction; equipment and refits are representative, not blueprint-exact.", 18))

func show_settings() -> void:
	var layout := _panel()
	layout.add_child(_header("SETTINGS", "BACK", show_menu))
	layout.add_child(_label("Audio and feedback", 24))
	_add_volume_control(layout, "MUSIC", music_level, _set_music_level)
	_add_volume_control(layout, "SOUND EFFECTS", effects_level, _set_effects_level)
	var feedback_toggle := CheckButton.new()
	feedback_toggle.text = "HAPTIC FEEDBACK"
	feedback_toggle.custom_minimum_size = Vector2(0, 56)
	feedback_toggle.button_pressed = haptics
	feedback_toggle.toggled.connect(_set_haptics)
	layout.add_child(feedback_toggle)
	layout.add_child(_label("Vibration requires a supported Android device. Settings are saved on this device.", 18))
	if not save_warning.is_empty():
		layout.add_child(_label(save_warning, 18))

func _add_volume_control(layout: VBoxContainer, title: String, value: float, callback: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.custom_minimum_size.y = 64
	layout.add_child(row)
	var name_label := _label(title, 21)
	name_label.custom_minimum_size.x = 210
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 1
	slider.step = 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 52
	row.add_child(slider)
	var amount := _label("%d%%" % roundi(value * 100), 21)
	amount.custom_minimum_size.x = 75
	row.add_child(amount)
	slider.value_changed.connect(func(level: float) -> void:
		amount.text = "%d%%" % roundi(level * 100)
		callback.call(level)
	)

func _set_music_level(value: float) -> void:
	music_level = clampf(value, 0, 1)
	audio.set_music_level(music_level)
	_save_progress()

func _set_effects_level(value: float) -> void:
	effects_level = clampf(value, 0, 1)
	audio.set_effect_level(effects_level)
	_save_progress()

func _set_haptics(enabled: bool) -> void:
	haptics = enabled
	_save_progress()

func _feedback(kind: String) -> void:
	audio.play_effect(kind)
	if haptics and OS.get_name() == "Android" and (kind == "hit" or kind == "sink"):
		Input.vibrate_handheld(90 if kind == "hit" else 45)

func start_patrol() -> void:
	var patrol := PATROL.new()
	var first_stage: Dictionary = fleet["campaigns"][0]["fleet"][0]
	patrol.player_profile = fleet["profiles"][first_stage["player"]["name"]]
	patrol.enemy_profile = fleet["profiles"][first_stage["enemy"]["name"]]
	patrol.player_class = first_stage["player"]["name"]
	patrol.enemy_class = first_stage["enemy"]["name"]
	patrol.era = fleet["campaigns"][0]["id"]
	patrol.bomber_stream = audio.sounds["bomber"]
	patrol.bomber_level = effects_level
	patrol.torpedo_stream = audio.sounds["torpedo_run"]
	patrol.effects_level = effects_level
	patrol.finished.connect(_patrol_finished)
	patrol.feedback.connect(_feedback)
	_replace_screen(patrol)

func _patrol_finished(success: bool, score: int, reason: String) -> void:
	best_score = maxi(best_score, score)
	if success:
		victories += 1
	_save_progress()
	var layout := _panel()
	layout.add_child(_label("MISSION COMPLETE" if success else "PATROL ENDED", 40))
	layout.add_child(_label(reason, 23))
	layout.add_child(_label("Score: %d    Best: %d" % [score, best_score], 22))
	if not save_warning.is_empty():
		layout.add_child(_label(save_warning, 18))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	layout.add_child(actions)
	actions.add_child(_button("RETRY", start_patrol))
	actions.add_child(_button("MAIN MENU", show_menu))

func _load_progress() -> void:
	var config := ConfigFile.new()
	var result := config.load(save_path)
	if result == ERR_FILE_NOT_FOUND:
		return
	if result != OK:
		save_warning = "Could not read the native save: %s" % error_string(result)
		save_writable = false
		push_warning(save_warning)
		return
	var saved_score = config.get_value("escort", "best_score", 0)
	var saved_victories = config.get_value("escort", "victories", 0)
	if saved_score is int:
		best_score = maxi(0, saved_score)
	if saved_victories is int:
		victories = maxi(0, saved_victories)
	var saved_music = config.get_value("settings", "music", music_level)
	var saved_effects = config.get_value("settings", "effects", effects_level)
	var saved_haptics = config.get_value("settings", "haptics", haptics)
	if (saved_music is float or saved_music is int) and is_finite(float(saved_music)):
		music_level = clampf(float(saved_music), 0, 1)
	if (saved_effects is float or saved_effects is int) and is_finite(float(saved_effects)):
		effects_level = clampf(float(saved_effects), 0, 1)
	if saved_haptics is bool:
		haptics = saved_haptics

func _save_progress() -> void:
	if not save_writable:
		return
	var config := ConfigFile.new()
	config.set_value("escort", "best_score", best_score)
	config.set_value("escort", "victories", victories)
	config.set_value("settings", "music", music_level)
	config.set_value("settings", "effects", effects_level)
	config.set_value("settings", "haptics", haptics)
	var result := config.save(save_path)
	if result != OK:
		save_warning = "Could not save native progress: %s" % error_string(result)
		push_warning(save_warning)
	else:
		save_warning = ""
