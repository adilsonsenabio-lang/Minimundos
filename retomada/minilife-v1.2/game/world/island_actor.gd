extends "res://pilot/memory/actor.gd"

# A dry, convex part of the authored terrain. Every permitted route fits the full body.
const WALK_RADIUS := 5.8
const PUDDLE_RADIUS := 1.55
const CLEARANCE := 0.04
const RETRY_DELAY := 0.35

@onready var body: CylinderShape3D = $CollisionShape3D.shape
@onready var puddle: Vector3 = get_node("../../FirstLife/Puddle").position
@onready var life := get_parent()

var destination := Vector3.ZERO
var detour: PackedVector3Array
var retries := 0
var activity := ""
var activity_origin := "autonomous"
var rest_duration := 0.0
var interaction_time := 0.0

func _physics_process(delta: float) -> void:
	if state == &"walk" and not lane_clear(position, position + horizontal_offset().limit_length(0.25)):
		start_walk()
	super(delta)
	if state in [&"observe", &"nudge"]:
		life.update_environment(self, delta)

func start_walk() -> void:
	if state == &"rest":
		completed_individual("rest")
		finish_individual("completed", "completed")
	elif state == &"walk":
		var route := route_to(destination)
		if retries > 0 and not route.is_empty():
			retries -= 1
			follow_route(route)
			return
		if partnered:
			super()
			return
		finish_individual("cancelled", "blocked")
		state = &"idle"
		remaining = RETRY_DELAY
		visual.play(state)
		return
	state = &"idle"
	life.decide(self)

func walk_to(goal: Vector3) -> void:
	var route := route_to(goal)
	if route.is_empty():
		if partnered:
			blocked = true
			wait_here()
		else:
			finish_individual("cancelled", "blocked")
			state = &"idle"
			remaining = RETRY_DELAY
			visual.play(state)
		return
	retries = 1
	destination = route[-1]
	follow_route(route)

func follow_route(route: PackedVector3Array) -> void:
	detour = route
	var next := detour[0]
	detour.remove_at(0)
	super.walk_to(next)

func arrived() -> void:
	if not detour.is_empty():
		if lane_clear(position, detour[0]):
			follow_route(detour)
		else:
			start_walk()
		return
	if partnered:
		super()
	elif activity == "rest":
		begin_rest()
	elif activity in life.ENVIRONMENT:
		state = &"nudge" if activity == "ball" else &"observe"
		interaction_time = 0.8 if activity == "ball" else 1.4
		remaining = INF
		if state == &"observe":
			visual.play(&"idle")
	else:
		completed_individual("explore")
		finish_individual("completed", "completed")
		state = &"idle"
		remaining = rng.randf_range(0.25, 0.65)
		visual.play(state)

func start_individual(id: String, point: Vector3, duration: float, origin: String) -> void:
	finish_individual("cancelled", "other_context")
	activity = id
	activity_origin = origin
	rest_duration = duration
	if id == "rest" and flat(point - position).length() <= 0.10:
		begin_rest()
	else:
		walk_to(point)

func begin_rest() -> void:
	state = &"rest"
	remaining = rest_duration
	visual.play(state)

func finish_individual(outcome: String, cause: String) -> void:
	if activity.is_empty():
		return
	var finished := activity
	activity = ""
	life.publish(finished, self, activity_origin, outcome, cause)

func end_environment(outcome: String, cause: String) -> void:
	if outcome == "completed":
		brain.memory.completed(activity)
	state = &"idle"
	remaining = RETRY_DELAY
	visual.play(state)
	finish_individual(outcome, cause)

func release_partner() -> void:
	partnered = false
	blocked = false
	state = &"idle"
	remaining = RETRY_DELAY
	visual.play(state)

func dry(point: Vector3, radius: float) -> bool:
	var flat_point := flat(point)
	var apothem: float = terrain.radius * terrain.clearing_ratio * cos(PI / terrain.segments)
	return flat_point.is_finite() and flat_point.length() <= minf(WALK_RADIUS, apothem - radius - CLEARANCE) \
			and flat_point.distance_to(flat(puddle)) >= PUDDLE_RADIUS + radius + CLEARANCE

func dry_lane(start: Vector3, goal: Vector3, radius: float) -> bool:
	if not dry(start, radius) or not dry(goal, radius):
		return false
	var nearest := Geometry3D.get_closest_point_to_segment(flat(puddle), flat(start), flat(goal))
	return nearest.distance_to(flat(puddle)) >= PUDDLE_RADIUS + radius + CLEARANCE

func lane_clear(start: Vector3, goal: Vector3) -> bool:
	if not dry_lane(start, goal, body.radius):
		return false
	var from := Transform3D(global_basis, flat(start) + Vector3.UP * CLEARANCE)
	return not test_move(from, flat(goal - start), null, 0.006, true)

func route_to(goal: Vector3) -> PackedVector3Array:
	goal = flat(goal)
	if not dry(goal, body.radius):
		return []
	if lane_clear(position, goal):
		return [goal]
	var offset := goal - flat(position)
	var lateral := offset.normalized().cross(Vector3.UP)
	var middle := flat(position) + offset * 0.5
	for width in [1.35, -1.35, 2.2, -2.2]:
		var via := middle + lateral * float(width)
		if lane_clear(position, via) and lane_clear(via, goal):
			return [via, goal]
	return []

static func flat(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)
