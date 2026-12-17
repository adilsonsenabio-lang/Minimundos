@tool
extends MeshInstance3D

@export_range(4.0, 32.0, 0.5) var radius: float = 10.0
@export_range(0.4, 0.85, 0.01) var clearing_ratio: float = 0.68
@export_range(12, 64, 1) var segments: int = 32
@export var terrain_material: StandardMaterial3D
@export var expanded := false

# From the meadow to the underside: meadow, shoulder, turf lip, soil, ledge, foot.
const TONES := ["94b866", "88ad63", "809e57", "b3867c", "a38da9", "817492"]
const STONE := Color("#ad9dab")
const Ground := preload("res://world/island_ground.gd")
# Centre angle, half-width in radians, and additional metres. The east face
# stays on its original profile so the lake and both falls retain their edge.
const SHELVES := [Vector3(1.47, 1.00, 5.6), Vector3(3.83, 1.19, 5.9)]
const ESCARPMENT_REACH := [1.0, 1.0, 0.95, 0.79, 0.47]

var paths: Ground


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
		# Mantém o leque físico original, inclusive ordem e altura das faces.
		_triangle(surface, Vector3.ZERO, left[0], right[0], Color(TONES[0]))
		for band in range(left.size() - 1):
			# Keep the original shoulder faces up to the turf, then join the
			# new shelf before building the escarpment beneath its outer edge.
			if expanded and band == 2:
				var profiles := _extend_profile(surface, left, right, a, b)
				left = profiles[0]
				right = profiles[1]
			var hue := Color(TONES[band])
			if band == 0:
				hue = _meadow_color(left[0])
			var tint := 0.052 * sin(3.0 * a + band) + 0.038 * cos(8.0 * a)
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
		if expanded:
			_extend_rim()
			_protect_solids()
	_facet_meadow()


func _meadow_color(p: Vector3) -> Color:
	var warm := smoothstep(-6.4, 3.0, (p.z - 0.46 * p.x) * 10.0 / radius)
	return Color("#80af6b").lerp(Color("#acc776"), warm)


# Retriangulação só da superfície visual plana, com o mesmo contorno.
func _facet_meadow() -> void:
	var coords := PackedVector2Array()
	for i in segments:
		var edge := _profile(TAU * i / segments)[0]
		coords.append(Vector2(edge.x,edge.z))
	for point: Vector2 in [Vector2(-0.58,-0.18), Vector2(-3.71,-1.95), Vector2(-4.4,1.61),
			Vector2(-2.8,3.88), Vector2(0.6,2.74), Vector2(2.53,4.37), Vector2(4.97,1.25),
			Vector2(2.82,-0.87), Vector2(4.34,-2.84), Vector2(0.57,-4.14), Vector2(-2.19,-4.63)]:
		coords.append(point * radius * clearing_ratio / 6.8)
	var ids := Geometry2D.triangulate_delaunay(coords)
	var visual := SurfaceTool.new()
	visual.begin(Mesh.PRIMITIVE_TRIANGLES)
	visual.set_smooth_group(-1)
	visual.set_material(terrain_material)
	var arrays := mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in range(0,pts.size(),3):
		if pts[i] != Vector3.ZERO:
			_triangle(visual,pts[i],pts[i+1],pts[i+2],colors[i])
	for i in range(0,ids.size(),3):
		var a := coords[ids[i]]
		var b := coords[ids[i+1]]
		var c := coords[ids[i+2]]
		var tint := 0.053 * sin(5.2*a.x + 1.7*b.y - c.x)
		var order := [a,b,c] if (b-a).cross(c-a)>0.0 else [a,c,b]
		for point: Vector2 in order:
			var p := Vector3(point.x,0.0,point.y)
			visual.set_color(_meadow_color(p).lightened(tint))
			visual.add_vertex(p)
	visual.generate_normals()
	mesh = visual.commit()


# Only the dense cores of the seven banks, the lake rocks and the wooden
# platform. Project the actual transformed vertices, including each GLB scale.
# Low leaves, small tufts, spray and petals remain permeable.
func _protect_solids() -> void:
	var first := $"../FirstLife"
	var protection := first.get_node("Protection") as StaticBody3D
	for i in range(1, 8):
		_solid_footprint(first.get_node("Bank%d" % i), protection, 3)
	_solid_footprint(first.get_node("LakeAndFalls"), protection, 3)
	_solid_footprint(first.get_node("Lookout"), protection, 1)
	_solid_footprint(first.get_node("BlossomTree"), protection, 1)


func _solid_footprint(source: Node3D, protection: StaticBody3D, surfaces: int) -> void:
	var model := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var local := protection.global_transform.affine_inverse() * model.global_transform
	var footprint := PackedVector2Array()
	for index in surfaces:
		var vertices: PackedVector3Array = model.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var p := local * vertex
			footprint.append(Vector2(p.x, p.z))
	var points := PackedVector3Array()
	for point in Geometry2D.convex_hull(footprint):
		points.append(Vector3(point.x, -0.45, point.y))
		points.append(Vector3(point.x, 2.8, point.y))
	var hull := ConvexPolygonShape3D.new()
	hull.margin = 0.005
	hull.points = points
	var collider := CollisionShape3D.new()
	collider.name = "Solid" + source.name
	collider.shape = hull
	protection.add_child(collider)


func ground_paths() -> Ground:
	if paths == null:
		var protection := $"../FirstLife/Protection"
		paths = Ground.new()
		paths.build(get_world_3d().direct_space_state, $TerrainBody, $"../FirstLife/Puddle".global_position,
				get_parent().get_node("MiniLife/Acacia").body, protection)
	return paths


func _shelf_width(angle: float) -> float:
	var width := 0.0
	for shelf: Vector3 in SHELVES:
		var distance := absf(wrapf(angle - shelf.x, -PI, PI))
		width += shelf.z * (1.0 - smoothstep(shelf.y - 0.49, shelf.y, distance))
	return width


func _extend_profile(surface: SurfaceTool, left: PackedVector3Array, right: PackedVector3Array,
		a: float, b: float) -> Array[PackedVector3Array]:
	var left_width := _shelf_width(a)
	var right_width := _shelf_width(b)
	if maxf(left_width, right_width) <= 0.0:
		return [left, right]
	var left_join := left[2]
	var right_join := right[2]
	var left_out := Vector3(cos(a), 0.0, sin(a))
	var right_out := Vector3(cos(b), 0.0, sin(b))
	for band in range(2, left.size()):
		var reach: float = ESCARPMENT_REACH[band - 2]
		left[band] += left_out * left_width * reach
		right[band] += right_out * right_width * reach
	var left_mid := _shelf_middle(left_join, left[2], a, left_width)
	var right_mid := _shelf_middle(right_join, right[2], b, right_width)
	var turf := Color(TONES[1]).lerp(Color("#74a879"),0.56 * maxf(0.0,-sin(a)))
	turf = turf.lightened(0.052 * sin(7.0*a))
	if left_width > 0.0:
		_triangle(surface, left_join, left_mid, right_mid, turf.lightened(0.05))
		_triangle(surface, left_mid, left[2], right[2], turf)
	if right_width > 0.0:
		_triangle(surface, left_join, right_mid, right_join, turf.darkened(0.038))
		_triangle(surface, left_mid, right[2], right_mid, turf.lightened(0.05))
	return [left, right]


func _shelf_middle(join: Vector3, edge: Vector3, angle: float, width: float) -> Vector3:
	return join.lerp(edge, 0.46) + Vector3.UP * minf(width * 0.047, 0.26) * sin(3.0 * angle + 0.6)


func _extend_rim() -> void:
	var protection := $"../FirstLife/Protection"
	for index in range(24):
		var old := protection.get_node("Rim%d" % (index + 1)) as CollisionShape3D
		var half_span := PI / 24.0
		var angle := PI / 2.0 - index * PI / 12.0
		if maxf(_shelf_width(angle - half_span), _shelf_width(angle + half_span)) == 0.0:
			continue
		old.disabled = true
		var previous := _rim_point(angle + half_span, angle, old.position)
		for part in range(1, 5):
			var next := _rim_point(angle + half_span - part * half_span / 2.0, angle, old.position)
			var span := next - previous
			var barrier := CollisionShape3D.new()
			barrier.name = "RimExpanded%d_%d" % [index, part]
			var shape := BoxShape3D.new()
			shape.size = Vector3(span.length() + 0.19, 2.4, 0.24)
			barrier.shape = shape
			barrier.position = (previous + next) * 0.5
			barrier.rotation.y = atan2(-span.z, span.x)
			protection.add_child(barrier)
			previous = next


func _rim_point(angle: float, centre: float, rim: Vector3) -> Vector3:
	var reach := Vector2(rim.x, rim.z).length() / cos(angle - centre) + _shelf_width(angle)
	return Vector3(cos(angle) * reach, rim.y, sin(angle) * reach)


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
		var face := STONE.lightened(0.12 * sin(i + a))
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
