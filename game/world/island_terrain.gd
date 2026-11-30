@tool
extends MeshInstance3D

@export_range(4.0, 32.0, 0.5) var radius: float = 10.0
@export_range(0.4, 0.85, 0.01) var clearing_ratio: float = 0.68
@export_range(12, 64, 1) var segments: int = 32
@export var terrain_material: StandardMaterial3D


func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	surface.set_material(terrain_material)
	for index: int in range(segments):
		var angle: float = TAU * index / segments
		var next_angle: float = TAU * (index + 1) / segments
		var inner := Vector3(cos(angle), 0.0, sin(angle)) * radius * clearing_ratio
		var next_inner := Vector3(cos(next_angle), 0.0, sin(next_angle)) * radius * clearing_ratio
		var edge := _rim(angle)
		var next_edge := _rim(next_angle)
		var base := Vector3(edge.x * 0.78, -radius * 0.21, edge.z * 0.78)
		var next_base := Vector3(next_edge.x * 0.78, base.y, next_edge.z * 0.78)
		var grass := Color("#87ba69")
		var rim := grass.lerp(Color("#69944f"), 0.22 + 0.1 * (index % 3))
		var earth := Color("#76594f").lightened(0.045 * (index % 4))

		_triangle(surface, Vector3.ZERO, inner, next_inner, grass)
		_triangle(surface, inner, edge, next_edge, rim)
		_triangle(surface, inner, next_edge, next_inner, grass.lerp(rim, 0.65))
		_triangle(surface, edge, base, next_base, earth.darkened(0.12))
		_triangle(surface, edge, next_base, next_edge, earth)
		_triangle(surface, Vector3(0.0, base.y, 0.0), next_base, base, earth)
	surface.generate_normals()
	mesh = surface.commit()

	if not Engine.is_editor_hint():
		$TerrainBody/CollisionShape3D.shape = mesh.create_trimesh_shape()


func _rim(angle: float) -> Vector3:
	var rim_radius: float = radius * (1.0 - 0.035 * (1.0 + cos(5.0 * angle)))
	return Vector3(cos(angle) * rim_radius, 0.18 * sin(3.0 * angle), sin(angle) * rim_radius)


func _triangle(
	surface: SurfaceTool, first: Vector3, second: Vector3, third: Vector3, color: Color
) -> void:
	surface.set_color(color)
	surface.add_vertex(first)
	surface.add_vertex(second)
	surface.add_vertex(third)
