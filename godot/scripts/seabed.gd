extends RefCounted

const GROUND_SHADER = preload("res://art/seabed.gdshader")
const SAND_DETAIL = preload("res://art/sand_detail.svg")
const MODELS = preload("res://scripts/models.gd")

static func tile(variant: int = 0) -> Node3D:
	var root := Node3D.new()
	root.set_meta("variant", variant)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(104):
		var x0 := -13.0 + i * 0.25
		var x1 := x0 + 0.25
		var y0 := height(x0, variant)
		var y1 := height(x1, variant)
		var points := [Vector3(x0, y0, 1), Vector3(x1, y1, 1), Vector3(x0, -13, 1), Vector3(x1, -13, 1), Vector3(x0, y0, -7), Vector3(x1, y1, -7)]
		var indices := [0, 1, 2, 1, 3, 2, 0, 4, 1, 1, 4, 5]
		for vertex in range(indices.size()):
			var index: int = indices[vertex]
			var v: float = (points[index].y + 13) / 4.0 if vertex < 6 else (points[index].z + 7) / 8.0
			mesh.set_uv(Vector2((points[index].x + 13) / 26.0, v))
			mesh.add_vertex(points[index])
	mesh.generate_normals()
	var ground := MeshInstance3D.new()
	ground.mesh = mesh.commit()
	var sand := ShaderMaterial.new()
	sand.shader = GROUND_SHADER
	sand.set_shader_parameter("sand_detail", SAND_DETAIL)
	ground.material_override = sand
	root.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	var stones := SphereMesh.new()
	stones.radius = 0.5
	stones.height = 1.0
	stones.radial_segments = 8
	stones.rings = 4
	_instances(root, stones, 70, rng, Color("#68786b"), false, variant)
	var kelp := BoxMesh.new()
	kelp.size = Vector3(0.09, 1.0, 0.06)
	_instances(root, kelp, 48, rng, Color("#3f6553"), true, variant)
	for i in range(7):
		var x := -11.0 + i * 3.5
		var rock := MODELS.part(root, stones, Vector3(x, height(x, variant), -2.5), Color("#3c5655"))
		rock.scale = Vector3(rng.randf_range(1.5, 3.0), rng.randf_range(0.8, 1.5), 1.8)
		rock.rotation.z = rng.randf_range(-0.3, 0.3)
	var wreck := Node3D.new()
	wreck.position = Vector3(7, height(7, variant) + 0.2, -3)
	wreck.rotation.z = -0.13
	root.add_child(wreck)
	MODELS.box(wreck, Vector3(4.5, 0.17, 1.5), Vector3.ZERO, Color("#48443c"))
	for frame in range(6):
		MODELS.box(wreck, Vector3(0.07, 0.7 + frame * 0.05, 0.07), Vector3(-2 + frame * 0.7, 0.4, 0.65), Color("#645346"))
	return root

static func height(x: float, variant: int = 0) -> float:
	var t := (x + 13.0) / 26.0
	var ridge := 1.0 - absf(fposmod(t * 7.0 + variant * 0.19, 1.0) * 2.0 - 1.0)
	var crags := 1.0 - absf(fposmod(t * 19.0 + variant * 0.31, 1.0) * 2.0 - 1.0)
	var edge := sin(PI * t)
	return -10.3 + edge * (0.65 * ridge + 0.25 * crags - 0.32 + 0.25 * sin(TAU * (t * 2.0 + variant * 0.23)))

static func _instances(root: Node3D, mesh: Mesh, count: int, rng: RandomNumberGenerator, color: Color, plant: bool, variant: int) -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = count
	for i in range(count):
		var x := rng.randf_range(-12.8, 12.8)
		var size := rng.randf_range(0.3, 1.3) if plant else rng.randf_range(0.07, 0.4)
		var basis := Basis(Vector3.FORWARD, rng.randf_range(-0.3, 0.3))
		basis = basis.scaled(Vector3(1, size, 1) if plant else Vector3(size * 1.3, size * 0.6, size))
		instances.set_instance_transform(i, Transform3D(basis, Vector3(x, height(x, variant) + size * (0.5 if plant else 0.05), rng.randf_range(-4.0, 0.5))))
	var visible := MultiMeshInstance3D.new()
	visible.multimesh = instances
	visible.material_override = MODELS.material(color)
	root.add_child(visible)
