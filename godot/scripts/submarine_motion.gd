extends Node3D

var throttle := 1.0
var propulsion_paused := false
var propellers: Array[Node3D] = []
var wakes: Array[CPUParticles3D] = []

func _ready() -> void:
	for child in get_children():
		if child.name.begins_with("Propeller"):
			propellers.append(child)
		elif child is CPUParticles3D:
			wakes.append(child)
	set_propulsion(throttle, propulsion_paused)

func set_propulsion(power: float, paused: bool = false) -> void:
	throttle = clampf(power, 0.0, 1.0)
	propulsion_paused = paused
	for wake in wakes:
		wake.emitting = throttle > 0
		wake.speed_scale = 0.0 if paused else maxf(0.3, throttle)

func _process(delta: float) -> void:
	if propulsion_paused:
		return
	for index in range(propellers.size()):
		propellers[index].rotate_z(TAU * 2.5 * throttle * delta * (1 if index % 2 == 0 else -1))
