extends RefCounted

# Fixed XZ grid shared by the game and the P1/P2 survey. Coordinates are cell centres.
const CELL := 0.25
const LIMIT := 18.0
const SIDE := 144
const MAX_GRADE := 0.50
const PUDDLE_RADIUS := 1.55
const CLEARANCE := 0.04
const STEPS := [Vector2i.RIGHT, Vector2i.DOWN]

var physical_count := 0
var heights := {}
var graph := AStar2D.new()


func build(space: PhysicsDirectSpaceState3D, terrain: StaticBody3D, puddle: Vector3,
		body: CylinderShape3D, protection: StaticBody3D) -> void:
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.exclude = [protection.get_rid()]
	var clearance := PhysicsShapeQueryParameters3D.new()
	var probe := CylinderShape3D.new()
	probe.radius = body.radius + CLEARANCE
	probe.height = body.height
	clearance.shape = probe
	clearance.collision_mask = 1
	clearance.exclude = [protection.get_rid()]
	var obstacle := PhysicsShapeQueryParameters3D.new()
	# A smoothed segment can graze the far corner of a valid cell.
	# Include the half-diagonal in the solid probe, not in the slope test.
	var solid_probe := CylinderShape3D.new()
	solid_probe.radius = body.radius + CELL * sqrt(0.5) + 0.012
	solid_probe.height = body.height
	obstacle.shape = solid_probe
	obstacle.collision_mask = 1
	obstacle.exclude = [terrain.get_rid()]
	var lift := probe.radius * MAX_GRADE + CLEARANCE
	var puddle_xz := Vector2(puddle.x, puddle.z)
	var elevations := {}
	var candidates := {}

	for z in SIDE:
		for x in SIDE:
			var cell := Vector2i(x, z)
			var point := centre(cell)
			ray.from = Vector3(point.x, 12.0, point.y)
			ray.to = Vector3(point.x, -12.0, point.y)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.collider != terrain:
				continue
			physical_count += 1
			var floor_point: Vector3 = hit.position
			elevations[cell] = floor_point.y
			if hit.normal.y < 1.0 / sqrt(1.0 + MAX_GRADE * MAX_GRADE) \
					or point.distance_to(puddle_xz) < PUDDLE_RADIUS + probe.radius:
				continue
			clearance.transform.origin = floor_point + Vector3.UP * (probe.height * 0.5 + lift)
			if not space.intersect_shape(clearance, 1).is_empty():
				continue
			obstacle.transform.origin = floor_point + Vector3.UP * (probe.height * 0.5 + CLEARANCE)
			if not space.intersect_shape(obstacle, 1).is_empty():
				continue
			candidates[cell] = floor_point.y

	# Check the ground under the whole footprint, including the low sides of
	# outcrops that the raised headroom probe can pass above.
	var footprint := {}
	var reach := probe.radius + CELL * sqrt(0.5)
	var span := ceili(reach / CELL)
	for z in range(-span, span + 1):
		for x in range(-span, span + 1):
			var offset := Vector2i(x, z)
			var distance := Vector2(offset).length() * CELL
			if distance <= reach:
				footprint[offset] = distance * MAX_GRADE + 0.09
	for cell: Vector2i in candidates:
		var height: float = candidates[cell]
		var supported := true
		for offset: Vector2i in footprint:
			var nearby := cell + offset
			if not elevations.has(nearby) or absf(float(elevations[nearby]) - height) > footprint[offset]:
				supported = false
				break
		if supported:
			heights[cell] = height
			graph.add_point(id(cell), centre(cell))

	for cell: Vector2i in heights:
		for direction: Vector2i in STEPS:
			var adjacent := cell + direction
			if heights.has(adjacent) and absf(heights[cell] - heights[adjacent]) <= CELL * MAX_GRADE + 0.001:
				graph.connect_points(id(cell), id(adjacent))


func component(start: Vector3) -> Dictionary:
	var seed := cell_at(start)
	if not heights.has(seed):
		return {}
	var reached := {id(seed): true}
	var queue := PackedInt64Array([id(seed)])
	var cursor := 0
	while cursor < queue.size():
		for next in graph.get_point_connections(queue[cursor]):
			if not reached.has(next):
				reached[next] = true
				queue.append(next)
		cursor += 1
	return reached


func lane(start: Vector3, goal: Vector3) -> bool:
	var previous := cell_at(start)
	if not heights.has(previous):
		return false
	var last := cell_at(goal)
	var grid_start := (Vector2(start.x, start.z) + Vector2(LIMIT, LIMIT)) / CELL
	var delta := Vector2(goal.x - start.x, goal.z - start.z) / CELL
	var direction := Vector2i(signi(last.x - previous.x), signi(last.y - previous.y))
	while previous != last:
		var crossing_x := INF
		var crossing_z := INF
		if previous.x != last.x:
			crossing_x = (previous.x + int(direction.x > 0) - grid_start.x) / delta.x
		if previous.y != last.y:
			crossing_z = (previous.y + int(direction.y > 0) - grid_start.y) / delta.y
		var next := previous
		if crossing_x <= crossing_z + 0.00001:
			next.x += direction.x
		if crossing_z <= crossing_x + 0.00001:
			next.y += direction.y
		if not heights.has(next):
			return false
		if next.x != previous.x and next.y != previous.y:
			var side_a := Vector2i(next.x, previous.y)
			var side_b := Vector2i(previous.x, next.y)
			if not _adjacent(previous, side_a) or not _adjacent(side_a, next) \
					or not _adjacent(previous, side_b) or not _adjacent(side_b, next):
				return false
		elif not _adjacent(previous, next):
			return false
		previous = next
	return true


func route(start: Vector3, goal: Vector3, obstacles: Array[Vector3] = []) -> PackedVector3Array:
	if not start.is_finite() or not goal.is_finite():
		return []
	if route_lane(start, goal, obstacles):
		return [goal]
	var first := cell_at(start)
	var last := cell_at(goal)
	if not heights.has(first) or not heights.has(last):
		return []
	var disabled := PackedInt64Array()
	# A trip can avoid current bodies without baking them into the P2 terrain.
	# Each circle stores its XZ centre and its clearance radius in Y.
	for circle: Vector3 in obstacles:
		var middle := cell_at(circle)
		var span := ceili(circle.y / CELL) + 1
		for z in range(middle.y - span, middle.y + span + 1):
			for x in range(middle.x - span, middle.x + span + 1):
				var cell := Vector2i(x, z)
				if cell == first or not heights.has(cell) or graph.is_point_disabled(id(cell)):
					continue
				if centre(cell).distance_to(Vector2(circle.x, circle.z)) < circle.y:
					graph.set_point_disabled(id(cell))
					disabled.append(id(cell))
	var path := graph.get_point_path(id(first), id(last)) if not graph.is_point_disabled(id(last)) else PackedVector2Array()
	for point: int in disabled:
		graph.set_point_disabled(point, false)
	if path.is_empty():
		return []
	var result := PackedVector3Array()
	var anchor := start
	var previous := Vector3(path[0].x, 0.0, path[0].y)
	for point in path:
		var next := Vector3(point.x, 0.0, point.y)
		if not route_lane(anchor, next, obstacles):
			if (not route_lane(anchor, previous, obstacles)
					or not route_lane(previous, next, obstacles)):
				return []
			result.append(previous)
			anchor = previous
		previous = next
	if not route_lane(anchor, goal, obstacles):
		if not route_lane(anchor, previous, obstacles) or not route_lane(previous, goal, obstacles):
			return []
		result.append(previous)
	result.append(goal)
	return result


func route_lane(start: Vector3, goal: Vector3, obstacles: Array[Vector3]) -> bool:
	if not lane(start, goal):
		return false
	var from := Vector2(start.x, start.z)
	var to := Vector2(goal.x, goal.z)
	for circle: Vector3 in obstacles:
		var centre_xz := Vector2(circle.x, circle.z)
		# An actor already inside the extra margin can step directly away.
		if from.distance_to(centre_xz) < circle.y and (from - centre_xz).dot(to - from) >= 0.0:
			continue
		var nearest := Geometry2D.get_closest_point_to_segment(centre_xz, from, to)
		if nearest.distance_to(centre_xz) < circle.y:
			return false
	return true


func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return heights.has(b) and graph.are_points_connected(id(a), id(b))


static func centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL - Vector2(LIMIT, LIMIT)


static func cell_at(point: Vector3) -> Vector2i:
	return Vector2i(floori((point.x + LIMIT) / CELL), floori((point.z + LIMIT) / CELL))


static func id(cell: Vector2i) -> int:
	return cell.y * SIDE + cell.x
