extends RefCounted

# Length and beam are approximate class dimensions in metres, not individual refits.
# Each entry is length, beam, family and shaft count; tools/ship_models holds the hull lines.
const CLASSES := {
	"SARGO CLASS": [94.6, 8.2, "fleet", 2],
	"GATO CLASS": [95.0, 8.3, "fleet", 2],
	"BALAO CLASS": [95.0, 8.3, "fleet", 2],
	"TENCH CLASS": [95.0, 8.3, "fleet", 2],
	"TYPE VIIB": [66.5, 6.2, "uboat", 2],
	"TYPE VIIC": [67.1, 6.2, "uboat", 2],
	"TYPE VIIC/41": [67.1, 6.2, "uboat", 2],
	"TYPE XXI": [76.7, 6.6, "streamlined", 2],
	"S CLASS": [77.8, 6.4, "fleet", 2],
	"WHISKEY CLASS": [76.0, 6.3, "streamlined", 2],
	"NAUTILUS": [97.5, 8.5, "early_nuclear", 2],
	"STURGEON CLASS": [89.0, 9.7, "nuclear", 1],
	"LOS ANGELES CLASS": [110.3, 10.0, "nuclear", 1],
	"VICTOR I CLASS": [92.5, 10.0, "nuclear", 1],
	"VICTOR III CLASS": [106.0, 10.0, "nuclear", 1],
	"SEAWOLF CLASS": [107.6, 12.2, "nuclear", 1],
	"VIRGINIA CLASS": [114.9, 10.4, "nuclear", 1],
	"VIRGINIA BLOCK III": [114.9, 10.4, "nuclear", 1],
	"VIRGINIA BLOCK IV": [114.9, 10.4, "nuclear", 1],
	"AKULA I CLASS": [110.0, 13.6, "nuclear", 1],
	"IMPROVED AKULA": [110.3, 13.6, "nuclear", 1],
	"YASEN CLASS": [139.2, 13.0, "nuclear", 1],
	"YASEN-M CLASS": [130.0, 13.0, "nuclear", 1],
	"ORCA FLIGHT I": [108.0, 13.0, "future", 2],
	"ORCA FLIGHT II": [115.0, 14.0, "future", 2],
	"ORCA FLIGHT III": [122.0, 16.0, "future", 2],
	"SSN 989 ABYSSAL": [150.0, 25.0, "abyssal", 2],
	"WRAITH I": [95.0, 12.0, "future", 2],
	"WRAITH II": [105.0, 13.0, "future", 2],
	"WRAITH III": [115.0, 15.0, "future", 2],
	"WRAITH IV": [130.0, 18.0, "abyssal", 2]
}

static func fin(span: float, chord: float, sweep: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := [
		Vector3(0, -0.05, -chord / 2), Vector3(span, -0.03, sweep),
		Vector3(span, -0.03, sweep + chord * 0.45), Vector3(0, -0.05, chord / 2),
		Vector3(0, 0.05, -chord / 2), Vector3(span, 0.03, sweep),
		Vector3(span, 0.03, sweep + chord * 0.45), Vector3(0, 0.05, chord / 2)
	]
	for triangle in [[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [3, 7, 6], [3, 6, 2], [1, 2, 6], [1, 6, 5], [0, 4, 7], [0, 7, 3]]:
		for index in triangle:
			surface.add_vertex(points[index])
	surface.generate_normals()
	return surface.commit()
