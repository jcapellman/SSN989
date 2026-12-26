extends RefCounted

const SUNBEAM = preload("res://art/sunbeam.gdshader")

static func create(parent: Node3D) -> CPUParticles3D:
	var beam_mesh := QuadMesh.new()
	beam_mesh.size = Vector2(5.5, 20.0)
	var beam_material := ShaderMaterial.new()
	beam_material.shader = SUNBEAM
	for i in range(5):
		var beam := MeshInstance3D.new()
		beam.name = "Sunbeam%d" % i
		beam.mesh = beam_mesh
		beam.material_override = beam_material
		beam.position = Vector3(-17.0 + i * 10.0, -0.7, -6.5)
		beam.rotation.z = -0.16
		parent.add_child(beam)
	var particles := CPUParticles3D.new()
	particles.name = "SuspendedParticles"
	particles.amount = 100
	particles.lifetime = 12.0
	particles.preprocess = 12.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(23, 9.0, 2.0)
	particles.position = Vector3(0, -0.5, -2.0)
	particles.direction = Vector3(0.3, 1.0, 0.0)
	particles.spread = 35.0
	particles.gravity = Vector3(0, 0.01, 0)
	particles.initial_velocity_min = 0.03
	particles.initial_velocity_max = 0.12
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 6
	mesh.rings = 3
	particles.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.82, 0.75, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particles.material_override = mat
	parent.add_child(particles)
	return particles
