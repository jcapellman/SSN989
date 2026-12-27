extends RefCounted

const MODELS = preload("res://scripts/models.gd")

const ERAS := {
	"ww2": {
		"name": "M1935 MINESWEEPER",
		"detail": "German M1935 minesweeper, representative early-war fit with guns, funnel and stern depth-charge equipment.",
		"length": 68.1, "beam": 8.7
	},
	"coldwar": {
		"name": "KRIVAK I FRIGATE",
		"detail": "Soviet Project 1135, a representative 1970s anti-submarine frigate; not in service at the start of the Cold War.",
		"length": 123.5, "beam": 14.1
	},
	"modern": {
		"name": "UDALOY I DESTROYER",
		"detail": "Project 1155 anti-submarine destroyer, with forward guns, missile launchers and an aft helicopter hangar.",
		"length": 163.0, "beam": 19.3
	},
	"future": {
		"name": "WRAITH ESCORT",
		"detail": "A fictional future anti-submarine escort, not a historical vessel.",
		"length": 150.0, "beam": 19.0
	}
}

static func create(era: String) -> Node3D:
	var ship := Node3D.new()
	if not ERAS.has(era):
		push_error("No surface ship configuration for era: %s" % era)
		return ship
	var spec: Dictionary = ERAS[era]
	ship.name = "SurfaceShip"
	ship.set_meta("era", era)
	ship.set_meta("vessel_name", spec["name"])
	var steel := Color("#899a98") if era == "ww2" else Color("#768987")
	var dark := Color("#344f52")
	var deck := Color("#485b58")
	var beam := float(spec["beam"]) / float(spec["length"]) * 13.0
	var hull := MODELS.part(ship, _hull_mesh(beam), Vector3.ZERO, steel)
	hull.name = "HullSectionSurface"
	if MODELS.high_detail:
		var paint := ShaderMaterial.new()
		paint.shader = MODELS.HULL_HIGH_SHADER
		paint.set_shader_parameter("paint", steel)
		paint.set_shader_parameter("weathering", 0.35)
		paint.set_shader_parameter("steel_detail", MODELS.STEEL_DETAIL)
		paint.set_shader_parameter("planar", 1.0)
		paint.set_shader_parameter("waterline", -0.04)
		paint.set_shader_parameter("antifoul", Color("#3b1712"))
		hull.material_override = paint
	MODELS.box(ship, Vector3(10.8, 0.06, beam * 0.86), Vector3(0, 0.31, 0), deck)
	_hull_details(ship, beam, dark)
	if MODELS.high_detail:
		_high_details(ship, beam, dark, steel)
	if era == "ww2":
		_ww2(ship, beam, steel, dark)
	elif era == "coldwar":
		_coldwar(ship, beam, steel, dark)
	elif era == "modern":
		_modern(ship, beam, steel, dark)
	else:
		_future(ship, beam, steel, dark)
	_railings(ship, beam, steel)
	MODELS._batch_fittings(ship)
	return ship

static func _hull_mesh(beam: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations := [
		[-6.5, 0.03, 0.48, -0.04], [-5.7, 0.48, 0.4, -0.2],
		[-4.6, 0.82, 0.32, -0.3], [-3.4, 1.0, 0.3, -0.3],
		[3.8, 1.0, 0.3, -0.3], [5.4, 0.85, 0.3, -0.25],
		[6.3, 0.48, 0.3, -0.17], [6.5, 0.12, 0.3, -0.05]
	]
	for i in range(stations.size() - 1):
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		var p := [
			Vector3(a[0], a[3], beam * a[1] * 0.38),
			Vector3(b[0], b[3], beam * b[1] * 0.38),
			Vector3(a[0], a[2], beam * a[1] * 0.5),
			Vector3(b[0], b[2], beam * b[1] * 0.5),
			Vector3(a[0], a[3], -beam * a[1] * 0.38),
			Vector3(b[0], b[3], -beam * b[1] * 0.38),
			Vector3(a[0], a[2], -beam * a[1] * 0.5),
			Vector3(b[0], b[2], -beam * b[1] * 0.5)
		]
		for index in [0, 2, 1, 1, 2, 3, 4, 5, 6, 5, 7, 6, 2, 6, 3, 3, 6, 7, 0, 1, 4, 1, 5, 4]:
			surface.set_uv(Vector2((p[index].x + 6.5) / 13.0, (p[index].y + 0.3) / 0.6))
			surface.add_vertex(p[index])
	surface.generate_normals()
	return surface.commit()

static func _sloped_block(ship: Node3D, at: Vector3, size: Vector3, slope: float, color: Color) -> void:
	var s := size * 0.5
	var p := [
		Vector3(-s.x, -s.y, s.z), Vector3(s.x, -s.y, s.z),
		Vector3(-s.x + slope, s.y, s.z), Vector3(s.x - slope, s.y, s.z),
		Vector3(-s.x, -s.y, -s.z), Vector3(s.x, -s.y, -s.z),
		Vector3(-s.x + slope, s.y, -s.z), Vector3(s.x - slope, s.y, -s.z)
	]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in [0, 2, 1, 1, 2, 3, 4, 5, 6, 5, 7, 6, 2, 6, 3, 3, 6, 7, 0, 4, 2, 2, 4, 6, 1, 3, 5, 3, 7, 5]:
		tool.add_vertex(p[index])
	tool.generate_normals()
	tool.index()
	MODELS.part(ship, tool.commit(), at, color)

static func _windows(ship: Node3D, x0: float, count: int, y: float, z: float, dark: Color) -> void:
	for side in [-1, 1]:
		for i in range(count):
			MODELS.box(ship, Vector3(0.12, 0.09, 0.02), Vector3(x0 + i * 0.2, y, side * z), dark)

static func _high_details(ship: Node3D, beam: float, dark: Color, steel: Color) -> void:
	for side in [-1, 1]:
		for i in range(28):
			MODELS.box(ship, Vector3(0.05, 0.035, 0.012), Vector3(-5.2 + i * 0.38, 0.19, side * beam * 0.49), dark)
		for i in range(10):
			MODELS.box(ship, Vector3(0.05, 0.06, 0.05), Vector3(-5.0 + i * 1.1, 0.37, side * beam * 0.4), steel)
		for i in range(8):
			MODELS.box(ship, Vector3(0.012, 0.09, 0.012), Vector3(-5.6 + i * 1.55, 0.04, side * beam * 0.5), dark)
	MODELS.box(ship, Vector3(0.18, 0.08, 0.12), Vector3(-6.2, 0.22, 0), dark)
	var anchor := MODELS.part(ship, CylinderMesh.new(), Vector3(5.9, 0.16, beam * 0.45), steel)
	(anchor.mesh as CylinderMesh).top_radius = 0.03
	(anchor.mesh as CylinderMesh).bottom_radius = 0.03
	(anchor.mesh as CylinderMesh).height = 0.14

static func _hull_details(ship: Node3D, beam: float, dark: Color) -> void:
	for side in [-1, 1]:
		MODELS.box(ship, Vector3(7.0, 0.025, 0.02), Vector3(0, -0.08, side * beam * 0.48), dark)
		for i in range(13):
			MODELS.box(ship, Vector3(0.04, 0.04, 0.02), Vector3(-3.0 + i * 0.5, 0.14, side * beam * 0.5), dark)

static func _gun(ship: Node3D, x: float, y: float, steel: Color, dark: Color, twin: bool = false, forward: bool = true) -> void:
	_sloped_block(ship, Vector3(x, y, 0), Vector3(0.65, 0.3, 0.55), 0.12, steel)
	for z in ([-0.14, 0.14] if twin else [0.0]):
		MODELS.box(ship, Vector3(0.85, 0.045, 0.045), Vector3(x + (-0.55 if forward else 0.55), y + 0.06, z), dark)

static func _mast(ship: Node3D, x: float, base: float, height: float, steel: Color, radar: bool = false) -> void:
	MODELS.box(ship, Vector3(0.08, height, 0.08), Vector3(x, base + height / 2, 0), steel)
	MODELS.box(ship, Vector3(0.85, 0.05, 0.05), Vector3(x, base + height * 0.72, 0), steel)
	for side in [-1, 1]:
		var brace := MODELS.box(ship, Vector3(0.035, height * 0.6, 0.035), Vector3(x + side * 0.12, base + height * 0.3, 0), steel)
		brace.rotation.z = side * 0.3
	if radar:
		MODELS.box(ship, Vector3(0.65, 0.18, 0.05), Vector3(x, base + height, 0), steel)

static func _ww2(ship: Node3D, beam: float, steel: Color, dark: Color) -> void:
	_gun(ship, -4.7, 0.48, steel, dark)
	_gun(ship, 4.2, 0.48, steel, dark)
	_sloped_block(ship, Vector3(-1.9, 0.62, 0), Vector3(2.2, 0.6, beam * 0.7), 0.12, steel)
	_sloped_block(ship, Vector3(-2.2, 1.08, 0), Vector3(1.0, 0.35, beam * 0.65), 0.12, steel)
	_windows(ship, -2.5, 4, 1.12, beam * 0.33, dark)
	_sloped_block(ship, Vector3(0.25, 0.78, 0), Vector3(0.65, 0.85, 0.55), 0.06, steel)
	MODELS.box(ship, Vector3(0.68, 0.1, 0.58), Vector3(0.25, 1.23, 0), dark)
	_mast(ship, -1.4, 0.9, 1.15, steel)
	_mast(ship, 2.4, 0.35, 1.25, steel)
	for side in [-1, 1]:
		var lifeboat := CapsuleMesh.new()
		lifeboat.radius = 0.09
		lifeboat.height = 0.9
		lifeboat.radial_segments = 8
		lifeboat.rings = 4
		MODELS.part(ship, lifeboat, Vector3(1.1, 0.58, side * beam * 0.4), dark, Vector3(0, 0, PI / 2))
		for x in [0.8, 1.4]:
			MODELS.box(ship, Vector3(0.06, 0.18, 0.08), Vector3(x, 0.41, side * beam * 0.4), steel)
	for i in range(4):
		var charge := MODELS._cylinder(ship, 0.1, 0.3, Vector3(5.1 + i * 0.25, 0.43, beam * 0.3), dark)
		charge.rotation.x = PI / 2

static func _coldwar(ship: Node3D, beam: float, steel: Color, dark: Color) -> void:
	_sloped_block(ship, Vector3(-0.9, 0.68, 0), Vector3(3.0, 0.7, beam * 0.76), 0.25, steel)
	_sloped_block(ship, Vector3(-1.9, 1.15, 0), Vector3(1.2, 0.3, beam * 0.68), 0.15, steel)
	_windows(ship, -2.2, 4, 1.15, beam * 0.35, dark)
	MODELS.box(ship, Vector3(0.8, 0.55, beam * 0.45), Vector3(1.0, 0.75, 0), dark)
	_mast(ship, -0.2, 1.0, 1.05, steel, true)
	for z in [-0.28, 0.28]:
		for y in [0.51, 0.69]:
			var tube := MODELS.box(ship, Vector3(1.3, 0.13, 0.13), Vector3(-4.3, y, z), dark)
			tube.rotation.z = -0.18
	_gun(ship, 3.3, 0.5, steel, dark, true, false)
	_gun(ship, 5.0, 0.5, steel, dark, true, false)

static func _modern(ship: Node3D, beam: float, steel: Color, dark: Color) -> void:
	_gun(ship, -5.0, 0.5, steel, dark)
	_sloped_block(ship, Vector3(-3.8, 0.42, 0), Vector3(0.9, 0.2, 0.7), 0.05, steel)
	_gun(ship, -3.8, 0.65, steel, dark)
	_sloped_block(ship, Vector3(-0.8, 0.75, 0), Vector3(2.8, 0.85, beam * 0.7), 0.2, steel)
	_sloped_block(ship, Vector3(-1.45, 1.33, 0), Vector3(1.4, 0.35, beam * 0.62), 0.15, steel)
	_windows(ship, -1.9, 5, 1.35, beam * 0.32, dark)
	for x in [0.7, 2.0]:
		MODELS.box(ship, Vector3(0.55, 0.68, 0.55), Vector3(x, 0.69, 0), dark)
	_mast(ship, -0.35, 1.15, 1.05, steel, true)
	for z in [-0.45, 0.45]:
		var launcher := MODELS.box(ship, Vector3(1.5, 0.42, 0.25), Vector3(0.0, 0.7, z), dark)
		launcher.rotation.z = -0.23
	_sloped_block(ship, Vector3(3.1, 0.66, 0), Vector3(2.0, 0.65, beam * 0.7), 0.08, steel)
	for side in [-1, 1]:
		MODELS.box(ship, Vector3(0.75, 0.4, 0.02), Vector3(3.2, 0.67, side * beam * 0.36), dark)
	MODELS.box(ship, Vector3(1.6, 0.025, beam * 0.65), Vector3(5.2, 0.35, 0), Color("#c3c6aa"))

static func _future(ship: Node3D, beam: float, steel: Color, dark: Color) -> void:
	_sloped_block(ship, Vector3(-0.4, 0.64, 0), Vector3(4.0, 0.6, beam * 0.72), 0.4, dark)
	_sloped_block(ship, Vector3(-1.2, 1.14, 0), Vector3(1.8, 0.6, beam * 0.55), 0.3, steel)
	_windows(ship, -1.6, 5, 1.2, beam * 0.28, dark)
	_mast(ship, 0.0, 0.92, 1.08, steel, true)
	for i in range(4):
		MODELS.box(ship, Vector3(0.4, 0.08, 0.5), Vector3(-4.6 + i * 0.5, 0.39, 0), steel)
	MODELS.box(ship, Vector3(2.4, 0.45, beam * 0.72), Vector3(3.2, 0.57, 0), steel)
	MODELS.box(ship, Vector3(1.4, 0.025, beam * 0.6), Vector3(5.2, 0.35, 0), Color("#92c9bc"))

static func _railings(ship: Node3D, beam: float, steel: Color) -> void:
	for side in [-1, 1]:
		for i in range(17):
			var x := -4.8 + i * 0.6
			MODELS.box(ship, Vector3(0.025, 0.18, 0.025), Vector3(x, 0.41, side * beam * 0.43), steel)
		MODELS.box(ship, Vector3(9.6, 0.025, 0.025), Vector3(0, 0.5, side * beam * 0.43), steel)
