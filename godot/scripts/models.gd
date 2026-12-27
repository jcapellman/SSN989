extends RefCounted

const SHAPES = preload("res://scripts/fleet_shapes.gd")
const HULL_SHADER = preload("res://art/hull_weathering.gdshader")
const FITTING_SHADER = preload("res://art/fitting_detail.gdshader")
const STEEL_DETAIL = preload("res://art/steel_detail.svg")
const HULL_HIGH_SHADER = preload("res://art/hull_high.gdshader")
const FITTING_HIGH_SHADER = preload("res://art/fitting_high.gdshader")
const MOTION = preload("res://scripts/submarine_motion.gd")
static var model_cache: Dictionary = {}
static var high_detail := false

static func material(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	return result

static func part(parent: Node3D, mesh: Mesh, position: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.rotation = rotation
	instance.material_override = material(color)
	parent.add_child(instance)
	return instance

static func box(parent: Node3D, size: Vector3, position: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, position, color)

static func submarine(profile: Dictionary, enemy: bool, vessel_name: String) -> MOTION:
	var cache_key := vessel_name + str(enemy) + str(high_detail)
	if model_cache.has(cache_key):
		return model_cache[cache_key].instantiate()
	var boat := MOTION.new()
	if not SHAPES.CLASSES.has(vessel_name):
		push_error("No detailed model configuration for %s" % vessel_name)
		return boat
	var configuration: Array = SHAPES.CLASSES[vessel_name]
	var family: String = configuration[2]
	var historical := family == "fleet" or family == "uboat"
	var future := family == "future" or family == "abyssal"
	var steel := Color("#738a8c") if historical else Color("#1b2933")
	if family == "streamlined":
		steel = Color("#566b70")
	if future:
		steel = Color("#335465") if not enemy else Color("#423b58")
	var dark := Color("#213039") if historical else Color("#101d26")
	var light := Color("#a4b6b1") if historical else Color("#465965")
	# All hulls fit the same arcade length; beam/length ratios preserve class silhouettes.
	var radius := float(configuration[1]) / float(configuration[0]) * 9.2 * 0.5
	boat.set_meta("class_name", vessel_name)
	boat.set_meta("family", family)
	boat.set_meta("length_metres", configuration[0])
	for section in range(4):
		var hull := SHAPES.hull_section(radius, family, float(section) / 4, float(section + 1) / 4, high_detail)
		var piece := part(boat, hull, Vector3.ZERO, steel)
		piece.name = "HullSection%d" % section
		var paint := ShaderMaterial.new()
		paint.shader = HULL_HIGH_SHADER if high_detail else HULL_SHADER
		paint.set_shader_parameter("paint", steel)
		paint.set_shader_parameter("weathering", 0.5 if historical else 0.08)
		paint.set_shader_parameter("steel_detail", STEEL_DETAIL)
		if high_detail:
			paint.set_shader_parameter("tiles", 0.0 if historical or future else 1.0)
			paint.set_shader_parameter("hull_radius", radius)
			paint.set_shader_parameter("waterline", -radius * 0.2)
			paint.set_shader_parameter("antifoul", Color("#3b1712") if historical else Color("#0b1318"))
		piece.material_override = paint
	var sail_length := float(configuration[3]) * (1.8 if historical else 1.65)
	var sail_height := float(configuration[4]) * (0.8 if historical else 0.92)
	var sail_z := (50.0 - float(profile["sailX"])) * 0.06
	var top := radius * (0.75 if historical else (0.62 if future else 1.0))
	var sail := part(boat, SHAPES.hull_section(radius * 0.56, "streamlined", 0, 1, high_detail), Vector3(0, top + sail_height * 0.5, sail_z), steel)
	sail.scale = Vector3(1, sail_height / (radius * 1.12), sail_length / 9.2)
	sail.name = "ConningTower"
	if historical:
		box(boat, Vector3(radius * 1.3, 0.08, sail_length), Vector3(0, top + sail_height, sail_z), dark)
		_railings(boat, sail_z - sail_length / 2, sail_z + sail_length / 2, radius * 0.58, top + sail_height, light, 7)
	else:
		for side in [-1, 1]:
			for i in range(4):
				box(boat, Vector3(0.02, 0.08, 0.16), Vector3(side * radius * 0.55, top + sail_height * 0.7, sail_z - 0.5 + i * 0.25), dark)
	for mast in range(3 if historical else 4):
		var mast_height := 0.42 + (0.45 if mast == 0 else 0.1 * mast)
		_cylinder(boat, 0.026, mast_height, Vector3(0, top + sail_height + mast_height / 2, sail_z - 0.35 + mast * 0.22), light)
		box(boat, Vector3(0.05, 0.05, 0.13), Vector3(0, top + sail_height + mast_height, sail_z - 0.42 + mast * 0.22), dark)
	for side in [-1, 1]:
		var plane := part(boat, SHAPES.fin(1.05 if not future else 1.8, 0.55, 0.3), Vector3(0, 0, 3.5), steel)
		plane.rotation.z = PI if side < 0 else 0.0
	for side in [-1, 1]:
		var rudder := part(boat, SHAPES.fin(0.85, 0.5, 0.2), Vector3(0, 0, 3.5), dark)
		rudder.rotation.z = side * PI / 2
	if historical:
		box(boat, Vector3(radius * 1.65, 0.1, 7.0), Vector3(0, top, -0.15), dark)
		_railings(boat, -3.3, 3.1, radius * 0.77, top + 0.06, light, 19)
		var vents := int(profile.get("vents", 0))
		for side in [-1, 1]:
			for i in range(vents * 2):
				var z := -2.8 + float(i) * 5.4 / maxf(1, vents * 2 - 1)
				box(boat, Vector3(0.018, 0.07, 0.11), Vector3(side * radius * 0.95, top * 0.45, z), dark)
		for i in range(14):
			box(boat, Vector3(radius * 1.55, 0.012, 0.02), Vector3(0, top + 0.06, -3.0 + i * 0.42), light.darkened(0.3))
		if profile.has("gun"):
			_deck_gun(boat, Vector3(0, top + 0.12, -2.2), light)
		if profile.get("platform", false):
			box(boat, Vector3(radius * 1.9, 0.08, 0.9), Vector3(0, top + 0.45, sail_z + 1.05), steel)
		for mount in range(int(configuration[6])):
			_deck_gun(boat, Vector3(0, top + sail_height * 0.8, sail_z + 0.65 + mount * 0.42), light, 0.5)
	elif family == "streamlined" or family == "early_nuclear":
		box(boat, Vector3(radius * 1.15, 0.08, 6.5), Vector3(0, top, 0), steel)
		for side in [-1, 1]:
			for i in range(16):
				box(boat, Vector3(0.02, 0.055, 0.16), Vector3(side * radius * 0.85, radius * 0.4, -2.5 + i * 0.32), dark)
	var sail_planes := vessel_name == "STURGEON CLASS" or vessel_name == "LOS ANGELES CLASS"
	for side in [-1, 1]:
		var plane := part(boat, SHAPES.fin(0.95, 0.45, 0.18), Vector3(0, top + sail_height * 0.7, sail_z) if sail_planes else Vector3(0, -0.03, -2.9), steel)
		plane.rotation.z = PI if side < 0 else 0.0
	if profile.get("tailPod", false):
		var pod := part(boat, SHAPES.hull_section(0.13, "nuclear", 0, 1), Vector3(0, radius + 0.3, 3.3), steel)
		pod.scale.z = 0.17
	var shafts := int(configuration[5])
	for shaft in range(shafts):
		var x := (float(shaft) - float(shafts - 1) / 2) * radius * 1.1
		_propulsor(boat, Vector3(x, -0.08, 4.3), profile.get("pumpjet", false), light)
	for hatch in range(3):
		_cylinder(boat, 0.11, 0.04, Vector3(0, top + 0.075, -2.9 + hatch * 2.2), light)
	# Tube shutters and lifting eyes read on both beam views in the archive.
	for side in [-1, 1]:
		for tube in range(3 if historical else 2):
			box(boat, Vector3(0.012, 0.065, 0.17), Vector3(side * radius * 0.64, -0.07 - tube * 0.08, -3.8 + tube * 0.09), dark)
		for eye in range(5):
			box(boat, Vector3(0.02, 0.035, 0.08), Vector3(side * radius * 0.3, top + 0.04, -2.8 + eye * 1.25), light)
	if family == "nuclear":
		_missile_hatches(boat, vessel_name, radius, top, dark, light)
	if family == "streamlined":
		for i in range(3):
			box(boat, Vector3(radius * 1.25, 0.035, 0.08), Vector3(0, top + 0.055, -3.0 + i * 0.3), dark)
	if profile.get("markings", false):
		for side in [-1, 1]:
			box(boat, Vector3(0.012, 0.12, 0.05), Vector3(side * radius * 0.55, top + sail_height * 0.55, sail_z - 0.3), light)
	if future:
		_future_modules(boat, radius, family == "abyssal", enemy)
	if high_detail:
		_high_details(boat, vessel_name, family, radius, top, sail_z, sail_length, sail_height, steel, dark, light)
	_batch_fittings(boat)
	for piece: MeshInstance3D in boat.find_children("*", "MeshInstance3D", true, false):
		if piece.name.begins_with("HullSection"):
			continue
		var original := piece.material_override as StandardMaterial3D
		var finish := ShaderMaterial.new()
		finish.shader = FITTING_HIGH_SHADER if high_detail else FITTING_SHADER
		finish.set_shader_parameter("paint", original.albedo_color)
		finish.set_shader_parameter("glow", original.emission if original.emission_enabled else Color.BLACK)
		finish.set_shader_parameter("steel_detail", STEEL_DETAIL)
		piece.material_override = finish
	for child in boat.find_children("*", "", true, false):
		child.owner = boat
	var scene := PackedScene.new()
	var packed := scene.pack(boat)
	if packed != OK:
		push_error("Unable to cache model %s: %s" % [vessel_name, error_string(packed)])
	else:
		model_cache[cache_key] = scene
	return boat

static func _cylinder(boat: Node3D, radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	return part(boat, mesh, at, color)

static func _railings(boat: Node3D, start: float, end: float, width: float, y: float, color: Color, count: int) -> void:
	for side in [-1, 1]:
		for i in range(count):
			box(boat, Vector3(0.025, 0.22, 0.025), Vector3(side * width, y + 0.11, lerpf(start, end, float(i) / (count - 1))), color)
		for level in [0.12, 0.22]:
			box(boat, Vector3(0.022, 0.022, end - start), Vector3(side * width, y + level, (start + end) / 2), color)

static func _deck_gun(boat: Node3D, at: Vector3, color: Color, size: float = 1.0) -> void:
	_cylinder(boat, 0.13 * size, 0.22 * size, at, color)
	box(boat, Vector3(0.25, 0.16, 0.3) * size, at + Vector3(0, 0.15, 0), color.darkened(0.25))
	var barrel := _cylinder(boat, 0.028 * size, 0.65 * size, at + Vector3(0, 0.2, -0.34 * size), color)
	barrel.rotation.x = PI / 2
	box(boat, Vector3(0.4, 0.18, 0.03) * size, at + Vector3(0, 0.17, -0.07), color)

static func _propulsor(boat: Node3D, at: Vector3, pumpjet: bool, color: Color, blade_count: int = 5) -> void:
	var shaft := _cylinder(boat, 0.035, 0.55, at, color)
	shaft.rotation.x = PI / 2
	var rotor := Node3D.new()
	rotor.name = "Propeller%d" % boat.get_child_count()
	rotor.position = at + Vector3(0, 0, 0.12)
	boat.add_child(rotor)
	var blades := (7 if pumpjet else blade_count) + (2 if high_detail else 0)
	if high_detail:
		var hub := SphereMesh.new()
		hub.radius = 0.05
		hub.height = 0.1
		part(rotor, hub, Vector3(0, 0, 0.03), Color("#9c9970"))
	for blade in range(blades):
		var fin := part(rotor, SHAPES.fin(0.3, 0.15, 0.06), Vector3.ZERO, Color("#9c9970"))
		fin.rotation = Vector3(0.25, 0, TAU * blade / blades)
	_batch_fittings(rotor)
	if pumpjet:
		var shroud := TorusMesh.new()
		shroud.inner_radius = 0.32
		shroud.outer_radius = 0.4
		shroud.rings = 24
		shroud.ring_segments = 12
		part(boat, shroud, at + Vector3(0, 0, 0.12), color, Vector3(PI / 2, 0, 0))
	var wake := CPUParticles3D.new()
	wake.name = "BubbleWake%d" % boat.get_child_count()
	wake.position = at + Vector3(0, 0, 0.35)
	wake.amount = 24
	wake.lifetime = 2.4
	wake.local_coords = false
	wake.direction = Vector3(0, 0.2, 1)
	wake.spread = 12.0
	wake.gravity = Vector3(0, 0.6, 0)
	wake.initial_velocity_min = 1.2
	wake.initial_velocity_max = 2.2
	wake.scale_amount_min = 0.4
	wake.scale_amount_max = 1.1
	var bubble := SphereMesh.new()
	bubble.radius = 0.07
	bubble.height = 0.14
	bubble.radial_segments = 8
	bubble.rings = 4
	wake.mesh = bubble
	var foam := material(Color(0.7, 0.9, 1.0, 0.45))
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.vertex_color_use_as_albedo = true
	wake.material_override = foam
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color.WHITE)
	wake.color_ramp = fade
	boat.add_child(wake)

static func _missile_hatches(boat: Node3D, vessel_name: String, radius: float, top: float, dark: Color, edge: Color) -> void:
	if vessel_name.begins_with("VIRGINIA") or vessel_name == "LOS ANGELES CLASS":
		var large_tubes := vessel_name == "VIRGINIA BLOCK III" or vessel_name == "VIRGINIA BLOCK IV"
		for tube in range(2 if large_tubes else 12):
			var x := 0.0 if large_tubes else (0.12 if tube % 2 == 0 else -0.12)
			var z := -2.9 + tube * 0.48 if large_tubes else -3.0 + floorf(float(tube) / 2) * 0.19
			_cylinder(boat, 0.2 if large_tubes else 0.065, 0.04, Vector3(x, top + 0.035, z), edge)
			_cylinder(boat, 0.18 if large_tubes else 0.05, 0.045, Vector3(x, top + 0.05, z), dark)
	elif vessel_name.begins_with("YASEN"):
		for side in [-1, 1]:
			for i in range(4):
				box(boat, Vector3(0.2, 0.05, 0.4), Vector3(side * radius * 0.6, top * 0.85, 0.5 + i * 0.48), edge)
				box(boat, Vector3(0.16, 0.06, 0.35), Vector3(side * radius * 0.6, top * 0.85 + 0.015, 0.5 + i * 0.48), dark)

static func _high_details(boat: Node3D, vessel_name: String, family: String, radius: float, top: float, sail_z: float, sail_length: float, sail_height: float, steel: Color, dark: Color, light: Color) -> void:
	var historical := family == "fleet" or family == "uboat"
	var sail_top := top + sail_height
	# Bow sonar and tube closures read at the nose of every hull.
	var dome := SphereMesh.new()
	dome.radius = radius * 0.34
	dome.height = radius * 0.68
	dome.radial_segments = 24
	dome.rings = 12
	if not historical:
		part(boat, dome, Vector3(0, -radius * 0.05, -4.4 + radius * 0.3), steel.darkened(0.15)).scale.z = 1.5
	for tube in range(6 if not historical else 4):
		var angle := TAU * float(tube) / (6 if not historical else 4) + PI / 4
		_cylinder(boat, 0.035, 0.02, Vector3(cos(angle) * radius * 0.2, sin(angle) * radius * 0.2, -4.57), dark).rotation.x = PI / 2
	# Limber holes and flood slots along the waterline of both flanks.
	for side in [-1, 1]:
		for i in range(30):
			var z := -3.4 + float(i) * 0.22
			box(boat, Vector3(0.012, 0.025, 0.07), Vector3(side * radius * 0.93, -radius * 0.28, z), dark)
	# Two periscopes with heads, plus a navigation light and flag staff.
	for index in range(2):
		var shaft_height := 0.55 + 0.12 * index
		_cylinder(boat, 0.016, shaft_height, Vector3(0, sail_top + shaft_height / 2, sail_z + 0.1 + index * 0.18), light)
		var head := _cylinder(boat, 0.03, 0.07, Vector3(0, sail_top + shaft_height, sail_z + 0.1 + index * 0.18), dark)
		head.rotation.x = PI / 2
	_cylinder(boat, 0.01, 0.4, Vector3(0, top + 0.2, 3.5), light)
	# Sail hatches, access ladder rungs and a sail fairing ring.
	for hatch in range(2):
		_cylinder(boat, 0.09, 0.03, Vector3(0, sail_top + 0.02, sail_z - 0.3 + hatch * 0.6), light)
	for side in [-1, 1]:
		for rung in range(6):
			box(boat, Vector3(0.012, 0.012, 0.05), Vector3(side * radius * 0.3, top + rung * sail_height / 6.0, sail_z - sail_length * 0.46), light)
	if historical:
		# Bow planes, anchor, SJ radar dish and cleats.
		for side in [-1, 1]:
			box(boat, Vector3(0.35, 0.03, 0.14), Vector3(side * (radius + 0.1), top * 0.2, -3.9), steel)
			for i in range(12):
				box(boat, Vector3(0.03, 0.04, 0.03), Vector3(side * radius * 0.78, top + 0.02, -3.2 + i * 0.52), light)
		var dish := SphereMesh.new()
		dish.radius = 0.12
		dish.height = 0.12
		dish.radial_segments = 16
		dish.rings = 4
		part(boat, dish, Vector3(0, sail_top + 0.78, sail_z - 0.22), light)
		box(boat, Vector3(0.1, 0.1, 0.06), Vector3(radius * 0.2, top + 0.05, -4.0), dark)
		for i in range(16):
			box(boat, Vector3(radius * 1.5, 0.008, 0.012), Vector3(0, top + 0.07, -3.2 + i * 0.4), dark)
	else:
		# Towed-array fairing on the fin, ESM masts and anechoic sail shoulders.
		_cylinder(boat, 0.04, 1.4, Vector3(0, radius * 0.5, 3.4), dark).rotation.x = PI / 2
		for i in range(3):
			_cylinder(boat, 0.012, 0.3 + 0.06 * i, Vector3(radius * (0.1 - 0.1 * i), sail_top + 0.15, sail_z + 0.35), light)
		for side in [-1, 1]:
			box(boat, Vector3(0.03, sail_height * 0.7, sail_length * 0.8), Vector3(side * radius * 0.52, top + sail_height * 0.4, sail_z), steel.darkened(0.1))
	if family == "future" or family == "abyssal":
		for i in range(8):
			var panel := box(boat, Vector3(radius * 1.4, 0.012, 0.05), Vector3(0, radius * 0.6, -3.0 + i * 0.75), Color("#55eadd") if not vessel_name.begins_with("WRAITH") else Color("#bd72ff"))
			(panel.material_override as StandardMaterial3D).emission_enabled = true
			(panel.material_override as StandardMaterial3D).emission = (panel.material_override as StandardMaterial3D).albedo_color

static func _future_modules(boat: Node3D, radius: float, abyssal: bool, enemy: bool) -> void:
	var color := Color("#bd72ff") if enemy else Color("#55eadd")
	for side in [-1, 1]:
		var wing := part(boat, SHAPES.fin(2.0 if abyssal else 1.2, 1.2, 0.9), Vector3(0, -0.05, 1.0), Color("#172c3c"))
		wing.rotation.z = PI if side < 0 else 0.0
		for i in range(4 if abyssal else 2):
			box(boat, Vector3(0.22, 0.15, 0.65), Vector3(side * (radius + 0.15), 0.05, -1.5 + i * 0.7), Color("#223849"))
		var strip := box(boat, Vector3(0.025, 0.04, 3.0), Vector3(side * radius * 0.93, -0.1, -0.6), color)
		(strip.material_override as StandardMaterial3D).emission_enabled = true
		(strip.material_override as StandardMaterial3D).emission = color
	if abyssal:
		var ring := TorusMesh.new()
		ring.inner_radius = radius * 0.98
		ring.outer_radius = radius * 1.08
		ring.rings = 32
		ring.ring_segments = 12
		var reactor := part(boat, ring, Vector3(0, 0, 1.0), color, Vector3(PI / 2, 0, 0))
		(reactor.material_override as StandardMaterial3D).emission_enabled = true
		(reactor.material_override as StandardMaterial3D).emission = color

static func _batch_fittings(boat: Node3D) -> void:
	# Keep hull sections separate for breakup; combine fittings by material to limit draw calls.
	var groups: Dictionary = {}
	var materials: Dictionary = {}
	for child in boat.get_children():
		if not child is MeshInstance3D or child.name.begins_with("HullSection"):
			continue
		var mat := child.material_override as StandardMaterial3D
		var key := str(mat.albedo_color) + str(mat.emission_enabled) + str(mat.emission)
		if not groups.has(key):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = tool
			materials[key] = mat
		groups[key].append_from(child.mesh, 0, child.transform)
		boat.remove_child(child)
		child.free()
	for key in groups:
		var fitted := MeshInstance3D.new()
		fitted.name = "Fittings%d" % boat.get_child_count()
		fitted.mesh = groups[key].commit()
		fitted.material_override = materials[key]
		boat.add_child(fitted)

static func torpedo(hostile: bool = false) -> MOTION:
	var node := MOTION.new()
	node.scale = Vector3.ONE * (0.55 if hostile else 0.34)
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.20
	mesh.height = 1.8
	mesh.radial_segments = 16
	mesh.rings = 8
	part(node, mesh, Vector3.ZERO, Color("#68777b") if hostile else Color("#98a6a0"), Vector3(PI / 2.0, 0, 0))
	for z in [-0.48, 0.45]:
		var band := TorusMesh.new()
		band.inner_radius = 0.19
		band.outer_radius = 0.21
		band.rings = 16
		band.ring_segments = 6
		part(node, band, Vector3(0, 0, z), Color("#66777a"), Vector3(PI / 2, 0, 0))
	for side in [-1, 1]:
		box(node, Vector3(0.18, 0.035, 0.35), Vector3(side * 0.22, 0, 0.65), Color("#718382"))
		box(node, Vector3(0.035, 0.18, 0.35), Vector3(0, side * 0.22, 0.65), Color("#718382"))
	_propulsor(node, Vector3(0, 0, 0.85), false, Color("#788a84"), 6 if hostile else 5)
	var first_rotor := node.find_children("Propeller*", "Node3D", false, false)[0] as Node3D
	var second_rotor := first_rotor.duplicate() as Node3D
	second_rotor.name = "PropellerContra"
	second_rotor.position.z += 0.18
	node.add_child(second_rotor)
	for child in node.get_children():
		if child.name.begins_with("Propeller"):
			child.scale = Vector3.ONE * 0.45
		elif child is CPUParticles3D:
			child.amount = 16
			child.lifetime = 1.3
			child.scale_amount_min = 0.25
			child.scale_amount_max = 0.55
	return node

static func explosion() -> Node3D:
	var node := Node3D.new()
	var burst := Sprite3D.new()
	burst.texture = preload("res://art/explosion.svg")
	burst.hframes = 8
	burst.pixel_size = 0.026
	burst.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	burst.shaded = false
	burst.no_depth_test = false
	burst.position.z = 1.1
	node.add_child(burst)
	return node

static func charge() -> Node3D:
	var node := Node3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.34
	mesh.height = 0.68
	mesh.radial_segments = 10
	mesh.rings = 6
	part(node, mesh, Vector3.ZERO, Color("#b98866"))
	return node

static func bomber() -> Node3D:
	var plane := Node3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.2
	body.height = 3.5
	body.radial_segments = 12
	body.rings = 6
	part(plane, body, Vector3.ZERO, Color("#6c7564"), Vector3(0, 0, PI / 2))
	box(plane, Vector3(1.0, 0.08, 4.2), Vector3(0.15, 0, 0), Color("#485648")).rotation.x = 0.3
	box(plane, Vector3(0.6, 0.06, 1.7), Vector3(1.2, 0.08, 0), Color("#485648"))
	box(plane, Vector3(0.55, 0.5, 0.05), Vector3(1.2, 0.3, 0), Color("#485648"))
	box(plane, Vector3(0.65, 0.15, 0.3), Vector3(-0.45, 0.24, 0), Color("#92bdc6"))
	return plane

static func bomb() -> Node3D:
	var node := Node3D.new()
	_cylinder(node, 0.16, 0.75, Vector3.ZERO, Color("#999060"))
	box(node, Vector3(0.45, 0.2, 0.05), Vector3(0, 0.38, 0), Color("#e0c77c"))
	box(node, Vector3(0.05, 0.2, 0.45), Vector3(0, 0.38, 0), Color("#e0c77c"))
	return node
