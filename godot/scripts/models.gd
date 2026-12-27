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

# Ship and aircraft meshes are authored by tools/ship_models and stored as GLB files.
static func model_path(vessel_name: String) -> String:
	var slug := ""
	for character in vessel_name.to_lower():
		if character in "abcdefghijklmnopqrstuvwxyz0123456789":
			slug += character
		elif not slug.ends_with("_"):
			slug += "_"
	return "res://models/%s_%s.glb" % [slug, "high" if high_detail else "low"]

static func authored(parent: Node3D, vessel_name: String) -> bool:
	var scene := load(model_path(vessel_name)) as PackedScene
	if scene == null:
		push_error("No authored model for %s" % vessel_name)
		return false
	var source := scene.instantiate()
	for piece: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var original := piece.mesh.surface_get_material(0) as BaseMaterial3D
		var finish := ShaderMaterial.new()
		if piece.name.begins_with("HullSection"):
			finish.shader = HULL_HIGH_SHADER if high_detail else HULL_SHADER
		else:
			finish.shader = FITTING_HIGH_SHADER if high_detail else FITTING_SHADER
			finish.set_shader_parameter("glow", original.emission if original.emission_enabled else Color.BLACK)
		finish.set_shader_parameter("paint", original.albedo_color)
		finish.set_shader_parameter("steel_detail", STEEL_DETAIL)
		piece.material_override = finish
		piece.owner = null
		piece.get_parent().remove_child(piece)
		parent.add_child(piece)
	source.free()
	return true

static func submarine(vessel_name: String) -> MOTION:
	var cache_key := vessel_name + str(high_detail)
	if model_cache.has(cache_key):
		return model_cache[cache_key].instantiate()
	var boat := MOTION.new()
	if not SHAPES.CLASSES.has(vessel_name) or not authored(boat, vessel_name):
		push_error("No detailed model configuration for %s" % vessel_name)
		return boat
	var configuration: Array = SHAPES.CLASSES[vessel_name]
	var family: String = configuration[2]
	var historical := family == "fleet" or family == "uboat"
	# All hulls fit the same arcade length; beam/length ratios preserve class silhouettes.
	var radius := float(configuration[1]) / float(configuration[0]) * 9.2 * 0.5
	boat.set_meta("class_name", vessel_name)
	boat.set_meta("family", family)
	boat.set_meta("length_metres", configuration[0])
	for child in boat.get_children():
		if child.name.begins_with("HullSection"):
			var paint := (child as MeshInstance3D).material_override as ShaderMaterial
			paint.set_shader_parameter("weathering", 0.5 if historical else 0.08)
			if high_detail:
				paint.set_shader_parameter("tiles", 1.0 if family == "nuclear" else 0.0)
				paint.set_shader_parameter("hull_radius", radius)
				paint.set_shader_parameter("waterline", -radius * 0.2)
				paint.set_shader_parameter("antifoul", Color("#3b1712") if historical else Color("#0b1318"))
		elif child.name.begins_with("Propeller"):
			_bubble_wake(boat, child.position + Vector3(0, 0, 0.23))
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

static func _propulsor(boat: Node3D, at: Vector3, color: Color, blade_count: int = 5) -> void:
	var shaft := _cylinder(boat, 0.035, 0.55, at, color)
	shaft.rotation.x = PI / 2
	var rotor := Node3D.new()
	rotor.name = "Propeller%d" % boat.get_child_count()
	rotor.position = at + Vector3(0, 0, 0.12)
	boat.add_child(rotor)
	var blades := blade_count + (2 if high_detail else 0)
	if high_detail:
		var hub := SphereMesh.new()
		hub.radius = 0.05
		hub.height = 0.1
		part(rotor, hub, Vector3(0, 0, 0.03), Color("#9c9970"))
	for blade in range(blades):
		var fin := part(rotor, SHAPES.fin(0.3, 0.15, 0.06), Vector3.ZERO, Color("#9c9970"))
		fin.rotation = Vector3(0.25, 0, TAU * blade / blades)
	_batch_fittings(rotor)
	_bubble_wake(boat, at + Vector3(0, 0, 0.35))

static func _bubble_wake(boat: Node3D, at: Vector3) -> void:
	var wake := CPUParticles3D.new()
	wake.name = "BubbleWake%d" % boat.get_child_count()
	wake.position = at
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

static func _batch_fittings(boat: Node3D) -> void:
	# Combine fittings by material to limit draw calls.
	var groups: Dictionary = {}
	var materials: Dictionary = {}
	for child in boat.get_children():
		if not child is MeshInstance3D:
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
	_propulsor(node, Vector3(0, 0, 0.85), Color("#788a84"), 6 if hostile else 5)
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

static func bomber() -> MOTION:
	var plane := MOTION.new()
	authored(plane, "HE 111 H-6")
	# Authored nose-forward along -Z, but it always crosses the patrol towards -X.
	plane.rotation.y = PI / 2
	return plane

static func bomb() -> Node3D:
	var node := Node3D.new()
	_cylinder(node, 0.16, 0.75, Vector3.ZERO, Color("#999060"))
	box(node, Vector3(0.45, 0.2, 0.05), Vector3(0, 0.38, 0), Color("#e0c77c"))
	box(node, Vector3(0.05, 0.2, 0.45), Vector3(0, 0.38, 0), Color("#e0c77c"))
	return node

## Height of the tallest mesh above the model's origin.
static func top(model: Node3D) -> float:
	var highest := 0.0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var to_model := Transform3D.IDENTITY
		var node: Node3D = mesh
		while node != model:
			to_model = node.transform * to_model
			node = node.get_parent()
		highest = maxf(highest, (to_model * mesh.get_aabb()).end.y)
	return highest
