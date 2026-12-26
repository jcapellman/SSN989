extends RefCounted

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

static func submarine(profile: Dictionary, enemy: bool = false) -> Node3D:
	var boat := Node3D.new()
	var family: String = profile["family"]
	var historical := family == "fleet" or family == "uboat"
	var future := family == "future"
	var steel := Color("#647d7a") if not enemy else Color("#66706d")
	if future:
		steel = Color("#405e69") if not enemy else Color("#515568")
	var dark := Color("#273e42") if not enemy else Color("#343c3d")
	var light := Color("#a2b9ae")
	var radius := 0.72 if family == "uboat" else (0.9 if historical else 0.97)
	var hull := CapsuleMesh.new()
	hull.radius = radius
	hull.height = 8.4 if family == "uboat" else 9.2
	hull.radial_segments = 20
	hull.rings = 8
	part(boat, hull, Vector3.ZERO, steel, Vector3(PI / 2.0, 0, 0))
	var sail_length := float(profile["sailWidth"]) * 0.095
	var sail_height := float(profile["sailHeight"]) * 0.065
	var sail_z := (50.0 - float(profile["sailX"])) * 0.06
	box(boat, Vector3(radius * 1.2, sail_height, sail_length), Vector3(0, radius + sail_height * 0.4, sail_z), dark)
	box(boat, Vector3(0.08, 0.55, 0.08), Vector3(0, radius + sail_height + 0.22, sail_z - 0.15), light)
	box(boat, Vector3(2.5, 0.12, 0.46), Vector3(0, -0.05, 3.45), dark)
	box(boat, Vector3(0.16, 1.55, 0.44), Vector3(0, 0, 3.45), dark)
	if historical:
		box(boat, Vector3(radius * 1.15, 0.12, 6.6), Vector3(0, radius * 0.9, 0), dark)
		var vents := int(profile.get("vents", 0))
		for i in range(vents):
			var z := -2.5 + float(i) * 5.0 / maxf(1, vents - 1)
			box(boat, Vector3(radius * 1.85, 0.08, 0.14), Vector3(0, 0.35, z), dark)
		if profile.has("gun"):
			box(boat, Vector3(0.35, 0.25, 0.55), Vector3(0, radius + 0.14, -2.25), dark)
			box(boat, Vector3(0.09, 0.09, 0.75), Vector3(0, radius + 0.3, -2.8), light)
		if profile.get("platform", false):
			box(boat, Vector3(1.4, 0.12, 0.8), Vector3(0, radius + 0.45, sail_z + 1.1), light)
	elif family == "streamlined":
		box(boat, Vector3(radius * 1.0, 0.1, 5.8), Vector3(0, radius * 0.92, 0), dark)
	if profile.get("sailPlanes", false):
		box(boat, Vector3(2.5, 0.1, 0.4), Vector3(0, radius + sail_height * 0.8, sail_z), dark)
	if profile.get("bowPlanes", false):
		box(boat, Vector3(2.4, 0.1, 0.4), Vector3(0, 0.0, -2.9), dark)
	if profile.get("tailPod", false):
		box(boat, Vector3(0.35, 0.35, 1.3), Vector3(0, 0.9, 3.35), steel)
	if profile.get("pumpjet", false):
		var nozzle := CylinderMesh.new()
		nozzle.top_radius = 0.42
		nozzle.bottom_radius = 0.42
		nozzle.height = 0.65
		nozzle.radial_segments = 12
		part(boat, nozzle, Vector3(0, 0, 4.45), dark, Vector3(PI / 2.0, 0, 0))
	else:
		box(boat, Vector3(1.15, 0.13, 0.13), Vector3(0, 0, 4.5), light)
		box(boat, Vector3(0.13, 1.15, 0.13), Vector3(0, 0, 4.5), light)
	if profile.get("bowPanel", false):
		box(boat, Vector3(radius * 1.85, 0.12, 0.12), Vector3(0, 0, -3.1), light)
	if profile.get("markings", false):
		box(boat, Vector3(radius * 1.9, 0.08, 0.8), Vector3(0, 0.25, -1.5), light)
	if profile.get("glow", false):
		var glow := box(boat, Vector3(radius * 1.95, 0.09, 2.0), Vector3(0, -0.2, -0.5), Color("#5cebdc"))
		var glow_material := glow.material_override as StandardMaterial3D
		glow_material.emission_enabled = true
		glow_material.emission = Color("#5cebdc")
	if future:
		box(boat, Vector3(2.8, 0.12, 0.8), Vector3(0, 0, 1.9), dark)
	return boat

static func torpedo(hostile: bool = false) -> Node3D:
	var node := Node3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.25 if hostile else 0.16
	mesh.height = 1.5
	mesh.radial_segments = 8
	mesh.rings = 4
	var body := part(node, mesh, Vector3.ZERO, Color("#ffb05a") if hostile else Color("#cfdfc8"), Vector3(PI / 2.0, 0, 0))
	if hostile:
		var glow := body.material_override as StandardMaterial3D
		glow.emission_enabled = true
		glow.emission = Color("#ff772d")
	return node

static func explosion() -> Node3D:
	var node := Node3D.new()
	for color in [Color("#fff6b8"), Color("#ff9b35"), Color("#d34f29")]:
		var mesh := SphereMesh.new()
		mesh.radius = 0.65
		mesh.height = 1.3
		mesh.radial_segments = 12
		mesh.rings = 6
		var blast := part(node, mesh, Vector3.ZERO, color)
		var glow := blast.material_override as StandardMaterial3D
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blast.scale = Vector3.ONE * (1.0 + 0.45 * node.get_child_count())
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
