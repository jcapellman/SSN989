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

static func submarine(enemy: bool = false) -> Node3D:
	var boat := Node3D.new()
	var steel := Color("#647d7a") if not enemy else Color("#66706d")
	var dark := Color("#273e42") if not enemy else Color("#343c3d")
	var hull := CapsuleMesh.new()
	hull.radius = 0.85 if not enemy else 0.72
	hull.height = 8.6 if not enemy else 7.4
	hull.radial_segments = 16
	hull.rings = 6
	part(boat, hull, Vector3.ZERO, steel, Vector3(PI / 2.0, 0, 0))
	box(boat, Vector3(1.05, 0.75, 1.8), Vector3(0, 0.88, 0.1), dark)
	box(boat, Vector3(0.08, 0.75, 0.08), Vector3(0, 1.58, 0.15), steel)
	box(boat, Vector3(2.7, 0.12, 0.45), Vector3(0, -0.05, 3.2), dark)
	box(boat, Vector3(0.16, 1.45, 0.42), Vector3(0, 0.0, 3.1), dark)
	box(boat, Vector3(0.65, 0.18, 0.85), Vector3(0, 0.87, -2.0), dark)
	return boat

static func torpedo() -> Node3D:
	var node := Node3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.16
	mesh.height = 1.5
	mesh.radial_segments = 8
	mesh.rings = 4
	part(node, mesh, Vector3.ZERO, Color("#cfdfc8"), Vector3(PI / 2.0, 0, 0))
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
