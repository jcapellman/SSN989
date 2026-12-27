extends Control

var steering := Vector2.ZERO
var firing := false
var stick_id := -1
var fire_id := -1
var stick_origin := Vector2.ZERO
var stick_position := Vector2.ZERO
var hud_controls: Array[Control] = []

func reserve_control(control: Control) -> void:
	hud_controls.append(control)

func reset_controls() -> void:
	stick_id = -1
	fire_id = -1
	steering = Vector2.ZERO
	firing = false
	queue_redraw()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(true)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			for control in hud_controls:
				if is_instance_valid(control) and control.is_visible_in_tree() and control.get_global_rect().has_point(touch.position):
					return
			if touch.position.x < size.x * 0.4 and touch.position.y > size.y * 0.48 and stick_id < 0:
				stick_id = touch.index
				stick_origin = touch.position
				stick_position = touch.position
			elif touch.position.distance_to(_fire_center()) < 95.0 and fire_id < 0:
				fire_id = touch.index
				firing = true
		else:
			if touch.index == stick_id:
				stick_id = -1
				steering = Vector2.ZERO
			if touch.index == fire_id:
				fire_id = -1
				firing = false
		queue_redraw()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == stick_id:
			var offset := (drag.position - stick_origin).limit_length(64.0)
			stick_position = stick_origin + offset
			steering = offset / 64.0
			queue_redraw()

func _fire_center() -> Vector2:
	return Vector2(size.x - 100, size.y - 100)

func _draw() -> void:
	var center := stick_origin if stick_id >= 0 else Vector2(115, size.y - 105)
	var knob := stick_position if stick_id >= 0 else center
	draw_circle(center, 64, Color(0.1, 0.25, 0.25, 0.55))
	draw_arc(center, 64, 0, TAU, 48, Color(0.7, 0.88, 0.78, 0.65), 2)
	draw_circle(knob, 23, Color(0.7, 0.88, 0.78, 0.65))
	var fire_center := _fire_center()
	draw_circle(fire_center, 58, Color(0.25, 0.36, 0.19, 0.7))
	draw_arc(fire_center, 58, 0, TAU, 48, Color(0.82, 0.94, 0.45), 3)
	draw_string(ThemeDB.fallback_font, fire_center + Vector2(-22, 6), "FIRE", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
