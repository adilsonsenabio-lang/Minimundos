@tool
extends MeshInstance3D

@export_range(4.0, 32.0, 0.5) var radius: float = 10.0
@export_range(0.4, 0.85, 0.01) var clearing_ratio: float = 0.68
@export_range(12, 64, 1) var segments: int = 32
@export var terrain_material: StandardMaterial3D

# From the meadow to the underside: meadow, shoulder, turf lip, soil, ledge, foot.
const TONES := ["74aa78", "80a674", "789969", "af8374", "a18c9e", "817991"]
const STONE := Color("#ad9dab")


func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	surface.set_material(terrain_material)
	for i in range(segments):
		var a := TAU * i / segments
		var b := TAU * ((i + 1) % segments) / segments
		var left := _profile(a)
		var right := _profile(b)
		# Continuous meadow tint across the fan avoids visible radial spokes.
		surface.set_color(Color("#84af75"))
		surface.add_vertex(Vector3.ZERO)
		for point in [left[0], right[0]]:
			var warmth: float = 0.5 + 0.5 * cos(atan2(point.z, point.x) - 1.2)
			surface.set_color(Color(TONES[0]).lerp(Color("#92b477"), warmth))
			surface.add_vertex(point)
		for band in range(left.size() - 1):
			var hue := Color(TONES[band])
			var tint := 0.045 * sin(3.0 * a + band) + 0.025 * cos(8.0 * a)
			_triangle(surface, left[band], left[band + 1], right[band + 1], hue.lightened(tint))
			_triangle(surface, left[band], right[band + 1], right[band], hue.lightened(tint + 0.025))
		_triangle(surface, Vector3(0, -0.4 * radius, 0), right[-1], left[-1], Color(TONES[-1]))

	# Split crowns of weathered stone, growing out of the outer shoulder.
	for group in [Vector3(-0.95, 1.0, 0.21), Vector3(-2.25, 0.72, 0.19), Vector3(1.05, 0.38, 0.16)]:
		for i in range(3):
			var angle: float = group.x + (i - 1) * group.z
			var strength: float = group.y * [0.64, 1.0, 0.48][i]
			_outcrop(surface, angle, strength, i)

	surface.generate_normals()
	mesh = surface.commit()
	if not Engine.is_editor_hint():
		$TerrainBody/CollisionShape3D.shape = mesh.create_trimesh_shape()


func _point(angle: float, reach: float, height: float) -> Vector3:
	return radius * Vector3(cos(angle) * reach, height, sin(angle) * reach)


func _profile(a: float) -> PackedVector3Array:
	var edge := 0.974 + 0.016 * sin(3.0 * a) + 0.01 * cos(7.0 * a)
	var ridge := 0.027 + 0.096 * pow(0.5 + 0.5 * cos(a + 1.0), 3) + 0.018 * sin(4.0 * a)
	var fracture := sin(5.0 * a + 0.8) + 0.55 * cos(9.0 * a)
	return PackedVector3Array([
		_point(a, clearing_ratio, 0),
		_point(a + 0.038, lerpf(clearing_ratio, edge, 0.54), ridge * 0.82),
		_point(a, edge, ridge),
		_point(a - 0.012, edge + 0.009, ridge - 0.044 - 0.009 * fracture),
		_point(a + 0.025, edge - 0.035, -0.087 + 0.017 * fracture),
		_point(a - 0.034, edge - 0.074 + 0.028 * fracture, -0.19 + 0.025 * fracture),
		_point(a + 0.052, 0.69 + 0.04 * fracture, -0.31 + 0.028 * sin(3.0 * a))
	])


func _outcrop(surface: SurfaceTool, a: float, strength: float, seed_index: int) -> void:
	var center := _point(a, lerpf(clearing_ratio, 0.97, 0.55), 0.0)
	var tangent := Vector3(-sin(a), 0, cos(a))
	var outward := Vector3(cos(a), 0, sin(a))
	var width := radius * (0.07 + 0.063 * strength)
	var depth := minf(width * 0.82, radius * (0.97 - clearing_ratio) * 0.46)
	var height := radius * (0.068 + 0.245 * strength)
	var foot := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var crown := PackedVector3Array()
	for i in range(7):
		var t := TAU * i / 7 + seed_index * 0.51
		var offset := (tangent * cos(t) * width - outward * sin(t) * depth) * (1 + 0.12 * sin(3 * t + a))
		foot.append(center + offset)
		shoulder.append(center + offset * 0.92 + Vector3.UP * height * (0.55 + 0.13 * cos(t)))
		crown.append(center + offset * 0.55 + tangent * width * 0.17 + Vector3.UP * height * (0.85 + 0.15 * sin(t + seed_index)))
	var summit := center + tangent * width * 0.21 + Vector3.UP * height * 1.04
	for i in range(7):
		var j := (i + 1) % 7
		var face := STONE.lightened(0.055 * sin(i + a))
		_triangle(surface, foot[i], shoulder[j], shoulder[i], face.darkened(0.07))
		_triangle(surface, foot[i], foot[j], shoulder[j], face.darkened(0.12))
		_triangle(surface, shoulder[i], crown[j], crown[i], face)
		_triangle(surface, shoulder[i], shoulder[j], crown[j], face.lightened(0.03))
		_triangle(surface, summit, crown[i], crown[j], Color("#c8bea7"))


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
