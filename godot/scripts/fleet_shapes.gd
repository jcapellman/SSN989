extends RefCounted

# Length and beam are approximate class dimensions in metres, not individual refits.
# Fits use the archive's service-year configuration rather than today's surviving boats.
const CLASSES := {
	"SARGO CLASS": [94.6, 8.2, "fleet", 1.0, 1.0, 2, 1],
	"GATO CLASS": [95.0, 8.3, "fleet", 0.92, 0.85, 2, 1],
	"BALAO CLASS": [95.0, 8.3, "fleet", 0.83, 0.76, 2, 2],
	"TENCH CLASS": [95.0, 8.3, "fleet", 0.78, 0.72, 2, 2],
	"TYPE VIIB": [66.5, 6.2, "uboat", 0.84, 1.0, 2, 1],
	"TYPE VIIC": [67.1, 6.2, "uboat", 0.9, 1.0, 2, 1],
	"TYPE VIIC/41": [67.1, 6.2, "uboat", 1.05, 0.88, 2, 2],
	"TYPE XXI": [76.7, 8.0, "streamlined", 1.0, 0.92, 2, 2],
	"S CLASS": [77.8, 6.4, "fleet", 0.9, 0.95, 2, 1],
	"WHISKEY CLASS": [76.0, 6.3, "streamlined", 0.92, 1.05, 2, 1],
	"NAUTILUS": [97.5, 8.5, "early_nuclear", 0.95, 1.1, 2, 0],
	"STURGEON CLASS": [89.0, 9.7, "nuclear", 0.92, 1.2, 1, 0],
	"LOS ANGELES CLASS": [110.3, 10.0, "nuclear", 0.8, 0.92, 1, 0],
	"VICTOR I CLASS": [92.5, 10.0, "nuclear", 0.86, 1.05, 1, 0],
	"VICTOR III CLASS": [106.0, 10.0, "nuclear", 0.86, 0.92, 1, 0],
	"SEAWOLF CLASS": [107.6, 12.2, "nuclear", 0.95, 0.95, 1, 0],
	"VIRGINIA CLASS": [114.9, 10.4, "nuclear", 0.88, 0.95, 1, 0],
	"VIRGINIA BLOCK III": [114.9, 10.4, "nuclear", 0.88, 0.88, 1, 0],
	"VIRGINIA BLOCK IV": [114.9, 10.4, "nuclear", 0.88, 0.88, 1, 0],
	"AKULA I CLASS": [110.0, 13.6, "nuclear", 0.9, 1.05, 1, 0],
	"IMPROVED AKULA": [113.3, 13.6, "nuclear", 0.97, 0.95, 1, 0],
	"YASEN CLASS": [139.2, 13.0, "nuclear", 0.97, 0.88, 1, 0],
	"YASEN-M CLASS": [130.0, 13.0, "nuclear", 0.92, 0.88, 1, 0],
	"ORCA FLIGHT I": [108.0, 13.0, "future", 0.9, 0.75, 2, 0],
	"ORCA FLIGHT II": [115.0, 14.0, "future", 1.0, 0.68, 2, 0],
	"ORCA FLIGHT III": [122.0, 16.0, "future", 1.1, 0.6, 2, 0],
	"SSN 989 ABYSSAL": [150.0, 25.0, "abyssal", 1.25, 0.7, 2, 0],
	"WRAITH I": [95.0, 12.0, "future", 0.65, 0.55, 2, 0],
	"WRAITH II": [105.0, 13.0, "future", 0.72, 0.55, 2, 0],
	"WRAITH III": [115.0, 15.0, "future", 0.8, 0.5, 2, 0],
	"WRAITH IV": [130.0, 18.0, "abyssal", 0.85, 0.5, 2, 0]
}

static func section_radius(t: float, family: String) -> float:
	if family == "fleet" or family == "uboat":
		return lerpf(0.035, 1.0, smoothstep(0.0, 0.14, t)) * lerpf(1.0, 0.04, smoothstep(0.72, 1.0, t))
	if family == "streamlined" or family == "early_nuclear":
		return lerpf(0.04, 1.0, smoothstep(0.0, 0.17, t)) * lerpf(1.0, 0.035, smoothstep(0.68, 1.0, t))
	return sqrt(maxf(0.002, 1.0 - pow(clampf((0.2 - t) / 0.2, 0.0, 1.0), 2.0))) * lerpf(1.0, 0.035, smoothstep(0.64, 1.0, t))

static func hull_section(width: float, family: String, start: float, end: float, detailed: bool = false) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 96 if detailed else 32
	var rings := 36 if detailed else 12
	for ring in range(rings + 1):
		var t := lerpf(start, end, float(ring) / rings)
		var radius := section_radius(t, family) * width
		for side in range(sides + 1):
			var angle := TAU * float(side) / sides
			var x := cos(angle) * radius
			var y := sin(angle) * radius
			if family == "fleet" or family == "uboat":
				y *= 1.15
				y = minf(y, width * 0.75)
			elif family == "future" or family == "abyssal":
				y *= 0.62
			surface.set_uv(Vector2(float(side) / sides, t))
			surface.add_vertex(Vector3(x, y, (t - 0.5) * 9.2))
	for ring in range(rings):
		for side in range(sides):
			var a := ring * (sides + 1) + side
			var b := a + sides + 1
			for index in [a, b, a + 1, a + 1, b, b + 1]:
				surface.add_index(index)
	for cap in range(2):
		var t := start if cap == 0 else end
		var radius := section_radius(t, family) * width
		var center_index := (rings + 1) * (sides + 1) + cap * (sides + 2)
		surface.set_uv(Vector2(0.5, t))
		surface.add_vertex(Vector3(0, 0, (t - 0.5) * 9.2))
		for side in range(sides + 1):
			var angle := TAU * float(side) / sides
			var y := sin(angle) * radius
			if family == "fleet" or family == "uboat":
				y = minf(y * 1.15, width * 0.75)
			elif family == "future" or family == "abyssal":
				y *= 0.62
			surface.set_uv(Vector2(float(side) / sides, t))
			surface.add_vertex(Vector3(cos(angle) * radius, y, (t - 0.5) * 9.2))
		for side in range(sides):
			var a := center_index + 1 + side
			for index in [center_index, a, a + 1] if cap == 0 else [center_index, a + 1, a]:
				surface.add_index(index)
	surface.generate_normals()
	return surface.commit()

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
