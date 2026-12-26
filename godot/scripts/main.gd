extends Node

const PATROL = preload("res://scripts/patrol.gd")
const SAVE_PATH := "user://ssn989-native.cfg"

var screen: Node
var best_score := 0
var victories := 0
var save_warning := ""
var save_writable := true
var save_path := SAVE_PATH
var fleet: Dictionary

func _ready() -> void:
	_load_progress()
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

func show_menu() -> void:
	var layout := _panel()
	layout.add_child(_label("SSN 989  /  SILENT RUNNING", 40))
	layout.add_child(_label("NATIVE 3D PROTOTYPE", 20))
	layout.add_child(_label("1939: Sargo-class escort  •  Captain Elias Morgan\nProtect the convoy for 55 seconds. Intercept incoming Type VIIB U-boats.", 22))
	layout.add_child(_label("Best score: %d    Escort victories: %d" % [best_score, victories], 20))
	if not save_warning.is_empty():
		layout.add_child(_label(save_warning, 18))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	layout.add_child(actions)
	actions.add_child(_button("BEGIN PATROL", start_patrol))
	actions.add_child(_button("FLEET ARCHIVE", show_archive))
	layout.add_child(_label("This prototype contains the first WWII mission only. The other campaigns are available to browse in the archive.", 18))
	layout.add_child(_label("Touch: steer left, hold FIRE right. Desktop: WASD / arrows and Space. Q: sonar. F: silent running. P: pause.", 18))

func show_archive() -> void:
	var layout := _panel()
	var header := HBoxContainer.new()
	header.add_child(_label("FLEET ARCHIVE", 32))
	header.add_spacer(false)
	header.add_child(_button("BACK", show_menu))
	layout.add_child(header)
	layout.add_child(_label("Historical classes are real; missions and matchups are alternate history. Post-modern vessels are fictional. Only the 1939 escort is playable in this prototype.", 17))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	for campaign in fleet["campaigns"]:
		list.add_child(_label("%s  /  %s  —  %s" % [campaign["name"], campaign["years"], campaign["commander"]], 26))
		for stage in campaign["fleet"]:
			var availability := "PLAYABLE" if campaign["id"] == "ww2" and stage["year"] == 1939 else "ARCHIVE ONLY"
			list.add_child(_label("%s  •  %s" % [stage["year"], availability], 20))
			for role in ["player", "enemy", "boss"]:
				if not stage.has(role):
					continue
				var vessel: Dictionary = stage[role]
				list.add_child(_label("%s: %s — %s" % [role.to_upper(), vessel["name"], vessel["detail"]], 18))
				if vessel.has("source"):
					var link := LinkButton.new()
					link.text = "Historical source: %s" % vessel["source"]
					link.uri = vessel["source"]
					link.add_theme_font_size_override("font_size", 15)
					list.add_child(link)

func start_patrol() -> void:
	var patrol := PATROL.new()
	patrol.finished.connect(_patrol_finished)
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

func _save_progress() -> void:
	if not save_writable:
		return
	var config := ConfigFile.new()
	config.set_value("escort", "best_score", best_score)
	config.set_value("escort", "victories", victories)
	var result := config.save(save_path)
	if result != OK:
		save_warning = "Could not save native progress: %s" % error_string(result)
		push_warning(save_warning)
	else:
		save_warning = ""
