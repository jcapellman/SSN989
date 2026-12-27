extends Node

const PATROL = preload("res://scripts/patrol.gd")
const AUDIO = preload("res://scripts/audio.gd")
const MODELS = preload("res://scripts/models.gd")
const SURFACE_SHIPS = preload("res://scripts/surface_ships.gd")
const SAVE_PATH := "user://ssn989-native.cfg"
const MISSION_TITLES := {
	"escort": "Arctic convoy escort",
	"minefield": "Coastal mine clearance",
	"deep": "Deep-ocean hunt",
	"volcanic": "Volcanic trench salvage"
}
const BASE_PLAYER_SPEED := 210.0
const BASE_RELOAD := 0.65
const MISSION_PRESSURE := 0.025
const DAMAGE_SCALE := 0.65
const ENEMY_FIRE_SCALE := 1.4
const SPAWN_SCALE := 1.25
const UPGRADES := {"hull": "less damage", "torpedo": "more damage"}
const MAX_UPGRADE := 3
const UPGRADE_COST := 100
const ACHIEVEMENTS := {
	"first_victory": "First victory",
	"boss_hunter": "Boss hunter",
	"campaign_complete": "Campaign complete",
	"high_scorer": "High scorer"
}
const MAX_SCORES := 10

var screen: Node
var best_score := 0
var victories := 0
var completed: Array = []
var medals: Array = []
var achievements: Array = []
var high_scores: Array = []
var credits := 0
var upgrades := {"hull": 0, "torpedo": 0}
var selected_campaign := 0
var selected_mission := 0
var intros_seen := {}
var active_campaign := 0
var active_mission := 0
var save_warning := ""
var save_writable := true
var save_path := SAVE_PATH
var fleet: Dictionary
var music_level := 0.45
var effects_level := 0.7
var haptics := true
var high_detail := false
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
	if not fleet.has("medals") or not fleet["medals"] is Dictionary:
		push_error("Fleet archive has no medals.")
		_show_error("Fleet medal data is missing. Reinstall the game.")
		return
	for campaign in fleet["campaigns"]:
		if not (campaign.has("ranks") and campaign.has("cutscenes") and campaign.has("goals")) or campaign["fleet"].size() != fleet["missionIds"].size():
			push_error("Campaign %s lacks career data." % campaign.get("id", "?"))
			_show_error("Fleet campaign data is incomplete. Reinstall the game.")
			return
	_select_next()
	show_menu()

func _mission_key(campaign_index: int, mission_index: int) -> String:
	return "%s/%s" % [fleet["campaigns"][campaign_index]["id"], fleet["missionIds"][mission_index]]

func _completed_in(campaign_index: int) -> int:
	var count := 0
	for mission_index in range(fleet["missionIds"].size()):
		if completed.has(_mission_key(campaign_index, mission_index)):
			count += 1
	return count

func _rank(campaign_index: int) -> String:
	var ranks: Array = fleet["campaigns"][campaign_index]["ranks"]
	return ranks[mini(_completed_in(campaign_index), ranks.size() - 1)]

func _campaign_unlocked(campaign_index: int) -> bool:
	return campaign_index == 0 or (_campaign_unlocked(campaign_index - 1) and _completed_in(campaign_index - 1) == fleet["missionIds"].size())

func _mission_unlocked(campaign_index: int, mission_index: int) -> bool:
	return _campaign_unlocked(campaign_index) and (mission_index == 0 or completed.has(_mission_key(campaign_index, mission_index - 1)))

func _select_next() -> void:
	for campaign_index in range(fleet["campaigns"].size()):
		for mission_index in range(fleet["missionIds"].size()):
			if _mission_unlocked(campaign_index, mission_index) and not completed.has(_mission_key(campaign_index, mission_index)):
				selected_campaign = campaign_index
				selected_mission = mission_index
				return
	selected_campaign = fleet["campaigns"].size() - 1
	selected_mission = fleet["missionIds"].size() - 1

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
	var campaign: Dictionary = fleet["campaigns"][selected_campaign]
	var stage: Dictionary = campaign["fleet"][selected_mission]
	_menu_text("%d   /   %s   /   MISSION %d OF %d" % [stage["year"], campaign["name"], selected_mission + 1, fleet["missionIds"].size()], Vector2(74, 235), 18, Color("#ffbd65"))
	_menu_text(MISSION_TITLES[fleet["missionIds"][selected_mission]], Vector2(72, 262), 35, ivory)
	_menu_text(campaign["missions"][selected_mission], Vector2(74, 320), 22, pale)
	_menu_text("%s   vs   %s" % [stage["player"]["name"], stage["enemy"]["name"]], Vector2(74, 360), 20, mint)
	_menu_action("BEGIN PATROL     ›", start_patrol, Vector2(72, 419), 384, true)
	_menu_action("ARCHIVE", show_archive, Vector2(72, 501), 120, false)
	_menu_action("SETTINGS", show_settings, Vector2(200, 501), 120, false)
	_menu_action("CAMPAIGN", show_campaign, Vector2(328, 501), 128, false)
	_menu_action("REFIT", show_refit, Vector2(464, 501), 96, false)
	_menu_action("RECORD", show_record, Vector2(568, 501), 112, false)
	_menu_text("BEST SCORE   %06d      /      VICTORIES   %d      /      CREDITS   %d" % [best_score, victories, credits], Vector2(74, 590), 17, mint)
	_menu_text(stage["player"]["name"], Vector2(818, 558), 18, mint)
	_menu_text("%s %s" % [_rank(selected_campaign).to_upper(), campaign["commander"].to_upper()], Vector2(818, 586), 18, ivory)
	var hint := "WASD / Arrows   Steer       Space   Fire       P / Esc / Back   Pause"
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
		list.add_child(_label("%s  •  PLAYABLE" % stage["year"], 20))
		for role in ["player", "enemy", "boss"]:
			if not stage.has(role):
				continue
			var vessel: Dictionary = stage[role]
			list.add_child(_label("%s: %s — %s" % [role.to_upper(), vessel["name"], vessel["detail"]], 18))
			if role == "player" and fleet["handling"].has(vessel["name"]):
				var feel: Dictionary = fleet["handling"][vessel["name"]]
				list.add_child(_label("Handling: %s  Armor x%.2f  Torpedoes %d  Speed %d" % [feel["feel"], feel["durability"], feel["ammo"], stage["speed"]], 16))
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
	layout.add_child(_label("Graphics", 24))
	var detail_toggle := CheckButton.new()
	detail_toggle.name = "HighDetailToggle"
	detail_toggle.text = "HIGH DETAIL MODELS"
	detail_toggle.custom_minimum_size = Vector2(0, 56)
	detail_toggle.button_pressed = high_detail
	detail_toggle.toggled.connect(_set_high_detail)
	layout.add_child(detail_toggle)
	layout.add_child(_label("Denser hulls, plated and anechoic-tile shaders, and extra fittings. Use Low on slower devices.", 18))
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

func _set_high_detail(enabled: bool) -> void:
	high_detail = enabled
	MODELS.high_detail = enabled
	_save_progress()

func _feedback(kind: String) -> void:
	audio.play_effect(kind)
	if haptics and OS.get_name() == "Android" and (kind == "hit" or kind == "sink"):
		Input.vibrate_handheld(90 if kind == "hit" else 45)

func start_patrol() -> void:
	var campaign: Dictionary = fleet["campaigns"][selected_campaign]
	if selected_mission == 0 and not intros_seen.has(campaign["id"]) and _completed_in(selected_campaign) == 0:
		intros_seen[campaign["id"]] = true
		show_cutscene(campaign["cutscenes"]["intro"], _launch_patrol)
	else:
		_launch_patrol()

func show_cutscene(frames: Array, done: Callable, index: int = 0) -> void:
	if index >= frames.size():
		done.call()
		return
	var layout := _panel()
	layout.add_child(_label(frames[index]["title"], 42))
	var text := _label(frames[index]["text"], 26)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(text)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	layout.add_child(actions)
	var last := index == frames.size() - 1
	actions.add_child(_button("CONTINUE" if last else "NEXT", show_cutscene.bind(frames, done, index + 1)))
	if not last:
		actions.add_child(_button("SKIP", done))

func show_campaign(campaign_index: int = -1) -> void:
	if campaign_index < 0:
		campaign_index = selected_campaign
	var campaign: Dictionary = fleet["campaigns"][campaign_index]
	var layout := _panel()
	layout.add_child(_header("CAMPAIGN", "BACK", show_menu))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	layout.add_child(tabs)
	for index in range(fleet["campaigns"].size()):
		var unlocked := _campaign_unlocked(index)
		var tab := _button(fleet["campaigns"][index]["name"] if unlocked else "LOCKED", show_campaign.bind(index))
		tab.custom_minimum_size = Vector2(0, 52)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.disabled = index == campaign_index or not unlocked
		tabs.add_child(tab)
	layout.add_child(_label("%s  /  %s %s  •  %d of %d missions" % [campaign["years"], _rank(campaign_index), campaign["commander"], _completed_in(campaign_index), fleet["missionIds"].size()], 22))
	layout.add_child(_label(campaign["story"], 17))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for mission_index in range(fleet["missionIds"].size()):
		var stage: Dictionary = campaign["fleet"][mission_index]
		var done := completed.has(_mission_key(campaign_index, mission_index))
		var state := "COMPLETE" if done else ("AVAILABLE" if _mission_unlocked(campaign_index, mission_index) else "LOCKED")
		list.add_child(_label("%d. %s  •  %d  •  %s" % [mission_index + 1, MISSION_TITLES[fleet["missionIds"][mission_index]], stage["year"], state], 21))
		list.add_child(_label("%s  %s vs %s" % [campaign["missions"][mission_index], stage["player"]["name"], stage["enemy"]["name"]], 16))
		if _mission_unlocked(campaign_index, mission_index):
			var play := _button("REPLAY" if done else "PLAY", _play_mission.bind(campaign_index, mission_index))
			play.custom_minimum_size = Vector2(220, 48)
			play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			list.add_child(play)

func _play_mission(campaign_index: int, mission_index: int) -> void:
	selected_campaign = campaign_index
	selected_mission = mission_index
	start_patrol()

func _launch_patrol() -> void:
	var patrol := PATROL.new()
	var campaign: Dictionary = fleet["campaigns"][selected_campaign]
	var stage: Dictionary = campaign["fleet"][selected_mission]
	var mission_id: String = fleet["missionIds"][selected_mission]
	active_campaign = selected_campaign
	active_mission = selected_mission
	patrol.player_profile = fleet["profiles"][stage["player"]["name"]]
	patrol.enemy_profile = fleet["profiles"][stage["enemy"]["name"]]
	patrol.player_class = stage["player"]["name"]
	patrol.enemy_class = stage["enemy"]["name"]
	if stage.has("boss"):
		patrol.boss_profile = fleet["profiles"][stage["boss"]["name"]]
		patrol.boss_class = stage["boss"]["name"]
	patrol.era = campaign["id"]
	patrol.mission = mission_id
	patrol.goal = int(campaign["goals"][mission_id])
	patrol.goal_time = float(campaign["goals"]["escort"])
	patrol.speed_scale = float(stage["speed"]) / BASE_PLAYER_SPEED
	var handling: Dictionary = fleet["handling"].get(patrol.player_class, {})
	patrol.durability = float(handling.get("durability", 1.0))
	patrol.torpedo_capacity = int(handling.get("ammo", 24))
	patrol.torpedo_ammo = patrol.torpedo_capacity
	patrol.torpedo_speed = float(handling.get("torpedoSpeed", 1.0))
	patrol.agility = float(handling.get("agility", 0.0))
	patrol.damage_scale = DAMAGE_SCALE
	patrol.enemy_fire_scale = ENEMY_FIRE_SCALE
	patrol.spawn_scale = SPAWN_SCALE
	patrol.reload_time = patrol.TORPEDO_RELOAD * float(stage["reload"]) / BASE_RELOAD
	patrol.enemy_speed_scale = 1.0 + MISSION_PRESSURE * (selected_campaign * fleet["missionIds"].size() + selected_mission)
	patrol.torpedo_bonus = upgrades["torpedo"]
	patrol.armor = upgrades["hull"]
	patrol.bomber_stream = audio.sounds["bomber"]
	patrol.bomber_level = effects_level
	patrol.torpedo_stream = audio.sounds["torpedo_run"]
	patrol.effects_level = effects_level
	patrol.finished.connect(_patrol_finished)
	patrol.feedback.connect(_feedback)
	_replace_screen(patrol)

func _patrol_finished(success: bool, score: int, reason: String) -> void:
	best_score = maxi(best_score, score)
	var notes: Array[String] = []
	var outro: Array = []
	var campaign: Dictionary = fleet["campaigns"][active_campaign]
	var mission_id: String = fleet["missionIds"][active_mission]
	var patrol: Node = screen if screen is PATROL else null
	var damage_taken: int = patrol.damage_taken if patrol else 0
	var convoy: int = patrol.convoy if patrol else 0
	var boss_sunk: bool = patrol.boss_sunk if patrol else false
	var capsules: int = patrol.capsules_collected if patrol else 0
	high_scores.append({"score": score, "mission": _mission_key(active_campaign, active_mission), "when": Time.get_datetime_string_from_system()})
	high_scores.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	high_scores = high_scores.slice(0, MAX_SCORES)
	if score >= 1000:
		_award("high_scorer", notes)
	if boss_sunk:
		_award("boss_hunter", notes)
	if success:
		victories += 1
		var earned := 100 + score / 10
		credits += earned
		notes.append("Credits earned: %d." % earned)
		_award("first_victory", notes)
		var earned_medals := ["victory"]
		if damage_taken == 0:
			earned_medals.append("unscathed")
		if mission_id == "escort" and convoy == 3:
			earned_medals.append("protector")
		if boss_sunk:
			earned_medals.append("hunter")
		if mission_id == "volcanic" and capsules >= int(campaign["goals"]["volcanic"]):
			earned_medals.append("collector")
		for medal in earned_medals:
			var medal_key := "%s/%s" % [campaign["id"], medal]
			if not medals.has(medal_key):
				medals.append(medal_key)
				notes.append("MEDAL: %s." % fleet["medals"][medal])
		var key := _mission_key(active_campaign, active_mission)
		if not completed.has(key):
			var previous_rank := _rank(active_campaign)
			var previous_count := _completed_in(active_campaign)
			completed.append(key)
			if _rank(active_campaign) != previous_rank:
				notes.append("PROMOTED TO %s." % _rank(active_campaign).to_upper())
			if previous_count < fleet["missionIds"].size() and _completed_in(active_campaign) == fleet["missionIds"].size():
				outro = campaign["cutscenes"]["outro"]
				_award("campaign_complete", notes)
				if active_campaign + 1 < fleet["campaigns"].size():
					var next_campaign: Dictionary = fleet["campaigns"][active_campaign + 1]
					notes.append("%s unlocked: %s inherits the family log." % [next_campaign["name"], next_campaign["commander"]])
				else:
					notes.append("The Morgan family campaign is complete.")
	_save_progress()
	show_cutscene(outro, _show_results.bind(success, score, reason, notes))

func _award(id: String, notes: Array[String]) -> void:
	if not achievements.has(id):
		achievements.append(id)
		notes.append("ACHIEVEMENT: %s." % ACHIEVEMENTS[id])

func _upgrade_cost(id: String) -> int:
	return (upgrades[id] + 1) * UPGRADE_COST

func buy_upgrade(id: String) -> void:
	if not UPGRADES.has(id) or upgrades[id] >= MAX_UPGRADE or credits < _upgrade_cost(id):
		return
	credits -= _upgrade_cost(id)
	upgrades[id] += 1
	_save_progress()
	show_refit()

func show_refit() -> void:
	var layout := _panel()
	layout.add_child(_header("REFIT", "BACK", show_menu))
	layout.add_child(_label("Credits: %d. Refits carry across every patrol." % credits, 22))
	for id in UPGRADES:
		var maxed: bool = upgrades[id] >= MAX_UPGRADE
		var button := _button("%s  %d/%d  (%s)%s" % [id.to_upper(), upgrades[id], MAX_UPGRADE, UPGRADES[id], " — MAX" if maxed else " — %d CREDITS" % _upgrade_cost(id)], buy_upgrade.bind(id))
		button.disabled = maxed or credits < _upgrade_cost(id)
		button.custom_minimum_size = Vector2(0, 64)
		layout.add_child(button)

func show_record() -> void:
	var layout := _panel()
	layout.add_child(_header("SERVICE RECORD", "BACK", show_menu))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for index in range(fleet["campaigns"].size()):
		var campaign: Dictionary = fleet["campaigns"][index]
		if not _campaign_unlocked(index):
			list.add_child(_label("%s  •  LOCKED" % campaign["name"], 20))
			continue
		var names: Array[String] = []
		for medal in fleet["medals"]:
			if medals.has("%s/%s" % [campaign["id"], medal]):
				names.append(fleet["medals"][medal])
		list.add_child(_label("%s  •  %s %s  •  %d/%d missions  •  %s" % [campaign["name"], _rank(index), campaign["commander"], _completed_in(index), fleet["missionIds"].size(), ", ".join(names) if not names.is_empty() else "No medals yet"], 18))
	var earned: Array[String] = []
	for id in ACHIEVEMENTS:
		if achievements.has(id):
			earned.append(ACHIEVEMENTS[id])
	list.add_child(_label("Achievements: %s" % (", ".join(earned) if not earned.is_empty() else "None yet"), 18))
	list.add_child(_label("HIGH SCORES", 22))
	if high_scores.is_empty():
		list.add_child(_label("No patrols recorded.", 18))
	for entry in high_scores:
		list.add_child(_label("%06d  •  %s  •  %s" % [entry["score"], entry["mission"], entry["when"]], 17))

func _show_results(success: bool, score: int, reason: String, notes: Array[String]) -> void:
	var layout := _panel()
	layout.add_child(_label("MISSION COMPLETE" if success else "PATROL ENDED", 40))
	layout.add_child(_label(reason, 23))
	layout.add_child(_label("Score: %d    Best: %d" % [score, best_score], 22))
	for note in notes:
		layout.add_child(_label(note, 22))
	if not save_warning.is_empty():
		layout.add_child(_label(save_warning, 18))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	layout.add_child(actions)
	var next := _next_after(active_campaign, active_mission)
	if success and not next.is_empty():
		actions.add_child(_button("NEXT MISSION", _play_mission.bind(next[0], next[1])))
	actions.add_child(_button("RETRY", start_patrol))
	actions.add_child(_button("MAIN MENU", show_menu))

func _next_after(campaign_index: int, mission_index: int) -> Array:
	var next_mission := mission_index + 1
	var next_campaign := campaign_index
	if next_mission >= fleet["missionIds"].size():
		next_mission = 0
		next_campaign += 1
	if next_campaign >= fleet["campaigns"].size() or not _mission_unlocked(next_campaign, next_mission):
		return []
	return [next_campaign, next_mission]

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
	if config.get_value("settings", "high_detail", false) is bool:
		high_detail = config.get_value("settings", "high_detail", false)
		MODELS.high_detail = high_detail
	var saved_missions = config.get_value("service", "missions", [])
	if saved_missions is Array:
		completed.clear()
		for item in saved_missions.slice(0, 64):
			if item is String and not completed.has(item):
				completed.append(item)
	medals = _saved_strings(config.get_value("service", "medals", []))
	achievements = _saved_strings(config.get_value("service", "achievements", []))
	var saved_credits = config.get_value("career", "credits", 0)
	if saved_credits is int:
		credits = clampi(saved_credits, 0, 1000000000)
	var saved_upgrades = config.get_value("career", "upgrades", {})
	if saved_upgrades is Dictionary:
		for id in UPGRADES:
			if saved_upgrades.get(id, 0) is int:
				upgrades[id] = clampi(saved_upgrades[id], 0, MAX_UPGRADE)
	var saved_scores = config.get_value("career", "high_scores", [])
	high_scores.clear()
	if saved_scores is Array:
		for entry in saved_scores.slice(0, MAX_SCORES):
			if entry is Dictionary and entry.get("score") is int and entry.get("mission") is String and entry.get("when") is String:
				high_scores.append({"score": maxi(0, entry["score"]), "mission": entry["mission"].left(40), "when": entry["when"].left(40)})

func _saved_strings(value) -> Array:
	var result: Array = []
	if value is Array:
		for item in value.slice(0, 64):
			if item is String and not result.has(item):
				result.append(item)
	return result

func _save_progress() -> void:
	if not save_writable:
		return
	var config := ConfigFile.new()
	config.set_value("service", "medals", medals)
	config.set_value("service", "achievements", achievements)
	config.set_value("career", "credits", credits)
	config.set_value("career", "upgrades", upgrades)
	config.set_value("career", "high_scores", high_scores)
	config.set_value("escort", "best_score", best_score)
	config.set_value("escort", "victories", victories)
	config.set_value("service", "missions", completed)
	config.set_value("settings", "music", music_level)
	config.set_value("settings", "effects", effects_level)
	config.set_value("settings", "haptics", haptics)
	config.set_value("settings", "high_detail", high_detail)
	var result := config.save(save_path)
	if result != OK:
		save_warning = "Could not save native progress: %s" % error_string(result)
		push_warning(save_warning)
	else:
		save_warning = ""
