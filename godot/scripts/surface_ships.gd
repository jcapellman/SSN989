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
	if not MODELS.authored(ship, spec["name"]):
		return ship
	var paint := (ship.get_node("HullSectionSurface") as MeshInstance3D).material_override as ShaderMaterial
	paint.set_shader_parameter("weathering", 0.35)
	if MODELS.high_detail:
		paint.set_shader_parameter("hull_radius", 0.25)
		# The underbody is a separate painted mesh, so the shader adds no second waterline.
		paint.set_shader_parameter("antifoul", Color(0, 0, 0, 0))
	return ship
