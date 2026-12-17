extends "res://pilot/memory/actor.gd"

# The original core still bounds toy and close-range interaction sweeps.
const WALK_RADIUS := 5.8
const PUDDLE_RADIUS := 1.55
const CLEARANCE := 0.04
const RETRY_DELAY := 0.35

@onready var body: CylinderShape3D = $CollisionShape3D.shape
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var puddle: Vector3 = get_node("../../FirstLife/Puddle").position
@onready var life := get_parent()

var destination := Vector3.ZERO
var detour: PackedVector3Array
var retries := 0
var activity := ""
var activity_origin := "autonomous"
var rest_duration := 0.0
var interaction_time := 0.0
var slope_body: CapsuleShape3D
var exploring := false
var view_stop := {}
var departure := Vector3.ZERO
var reaction := {}
var seed_interest := preload("res://ai/seed_interest.gd").new()
var invited_walk := false
var gait := preload("res://world/locomotion.gd").new()
var pace := 0.0
var sprint_left := 0.0
var turning := false
var pose := preload("res://world/expressive_pose.gd").new()

func _ready() -> void:
	super()
	var rigs := visual.find_children("*", "Skeleton3D", true, false)
	rigs[0].add_child(pose)
	preload("res://pilot/character_sockets.gd").install(rigs[0] as Skeleton3D)

func invitation_route(goal: Vector3) -> PackedVector3Array:
	goal = flat(goal)
	if not goal.is_finite() or not dry(goal, body.radius):
		return []
	if not _peripheral_lane(position, goal):
		var local := route_to(goal)
		if not local.is_empty():
			return local
	life.exploration.survey(self)
	return life.exploration.plan(self, position, goal)

func end_approach() -> void:
	if invited_walk:
		invited_walk = false
		brain.walk_effort = 1.0


# A short burst is budgeted once per eligible trip, never per waypoint.
func begin_stride() -> void:
	pass # The physical displacement after sliding drives the clip.

func playful() -> bool:
	return (activity == "ball" or (life.observer == self and not life.visiting_flowers and not life.playing)) and available() and brain.fatigue < 0.50 and life.active_seconds >= life.refusal_until

func step_motion(offset: Vector3, delta: float) -> Vector3:
	var heading := atan2(offset.x, offset.z)
	visual.rotation.y = rotate_toward(visual.rotation.y, heading, 4.9 * delta)
	var turn := absf(angle_difference(visual.rotation.y, heading))
	turning = turn > 0.25
	var cruise := walk_speed()
	if activity == "seeds":
		cruise *= 1.36 if seed_interest.decision.status == "investigar" else 0.92
	if not playful():
		sprint_left = 0.0
	if turn < 0.35 and sprint_left > 0.0:
		cruise *= 1.94 if actor_id == &"pet" else 1.73
		sprint_left = maxf(0.0, sprint_left - delta)
	# Reserve stopping distance before a tight turn or the interaction radius.
	var left := offset.length() - arrival_distance()
	var limit := sqrt(2.0 * 3.7 * maxf(left, 0.0))
	var speed := minf(cruise, maxf(0.12, limit)) * (1.0 - smoothstep(0.10, 0.60, turn))
	pace = move_toward(pace, speed, (4.1 if pace > speed else 3.1) * delta)
	return offset.normalized() * minf(pace, offset.length() / delta)

func _physics_process(delta: float) -> void:
	seed_interest.advance(self, delta)
	var before := position
	turning = false
	if terrain.expanded:
		_update_slope_body()
	# Continue through a bend as soon as the next segment has full clearance.
	if state == &"walk" and not detour.is_empty() and horizontal_offset().length() < 0.40 and can_round_corner(detour[0]):
		follow_route(detour)
	if state == &"walk" and horizontal_offset().length() >= arrival_distance():
		var ahead := position + horizontal_offset().limit_length(0.32)
		if not lane_clear(position, ahead):
			start_walk()
	super(delta)
	if state in [&"observe", &"nudge"]:
		life.update_environment(self, delta)
	var moved := flat(position - before).length() / delta
	# Slope projection reduces horizontal travel. Feeding that loss back into
	# acceleration compounds it every tick and can stall a supported climb.
	if state not in [&"walk", &"nudge"]:
		pace = 0.0
	gait.present(self, moved, delta)
	update_reaction(delta)
	if actor_id == &"pet":
		pose.update_tail(self, delta)
		if pose.carrying and life.ring_result == "transporte":
			life.character_play.follow_muzzle()

# A short, interruptible look after a factual arrival. Idle time also gives
# the native chooser its ordinary next turn, regardless of network state.
func can_react() -> bool:
	if not available() or partnered:
		return false
	return not life.foreground_owned() or (life.acacia_invites.open_now() and life.acacia_invites.invited != self)

func look_back(intent: String, focus: Vector3) -> void:
	if not can_react():
		return
	var seconds := 1.15 if actor_id == &"pet" else 1.38
	if not view_stop.is_empty():
		seconds += 0.8
	remaining = seconds
	reaction = {"intent": intent, "focus": focus, "duration": seconds}

func update_reaction(delta: float) -> void:
	pose.gaze_pitch = 0.0
	pose.gaze_roll = 0.0
	if reaction.is_empty():
		return
	if state != &"idle" or activity not in ["", "seeds"] or not can_react():
		reaction.clear()
		return
	var t := clampf(1.0 - remaining / float(reaction.duration), 0.0, 1.0)
	var envelope := sin(PI * t)
	var focus: Vector3 = life.ball.position if reaction.intent == "brincar" else reaction.focus
	var heading := flat((departure if t > 0.68 and activity != "seeds" else focus) - position)
	if heading.length_squared() > 0.01:
		visual.rotation.y = rotate_toward(visual.rotation.y, atan2(heading.x, heading.z), 4.0 * delta)
	var pet := actor_id == &"pet"
	if reaction.intent == "investigar":
		pose.gaze_pitch = envelope * (0.36 + 0.14 * sin(t * TAU * 2.0) if pet else 0.23)
	else:
		pose.gaze_pitch = -envelope * (0.19 if pet else 0.13)
	pose.gaze_roll = envelope * (0.28 if pet else -0.12)

func can_round_corner(point: Vector3) -> bool:
	if not lane_clear(position, point):
		return false
	if not _peripheral_lane(position, point) and not exploring:
		return true
	# Allow for lateral drift from gravity on a slope. Keep the cell centre
	# when a shorter line would run right along a non-walkable boundary.
	var side := flat(point - position).normalized().cross(Vector3.UP) * 0.11
	var ground = terrain.ground_paths()
	return ground.lane(position + side, point + side) and ground.lane(position - side, point - side)

func _update_slope_body() -> void:
	var outside := flat(position).length_squared() > WALK_RADIUS * WALK_RADIUS
	if outside:
		if slope_body == null:
			# Rounded feet cross the triangle joins on sloped ground. Preserve
			# the original body dimensions and the cylinder in the toy area.
			slope_body = CapsuleShape3D.new()
			slope_body.radius = body.radius
			slope_body.height = body.height
		if body_collision.shape != slope_body:
			body_collision.shape = slope_body
	elif body_collision.shape != body:
		body_collision.shape = body

func start_walk() -> void:
	if state == &"rest":
		completed_individual("rest")
		finish_individual("completed", "completed")
	elif state == &"walk":
		var route: PackedVector3Array = life.exploration.plan(self, position, destination) if exploring else (invitation_route(destination) if invited_walk else route_to(destination))
		if invited_walk and activity == "explore" and retries > 0:
			if route.is_empty():
				life.exploration.survey(self)
				route = life.exploration.detour_from(self, destination)
			if life.needs_break(self, life.route_duration(self, route)):
				route.clear()
		if retries > 0 and not route.is_empty():
			retries -= 1
			follow_route(route)
			return
		if partnered:
			super()
			return
		if exploring:
			life.exploration.blocked(self)
			return
		finish_individual("cancelled", "blocked")
		state = &"idle"
		remaining = RETRY_DELAY
		visual.play(state)
		return
	state = &"idle"
	reaction.clear()
	life.decide(self)

func walk_to(goal: Vector3) -> void:
	sprint_left = 0.0
	if playful() and flat(goal - position).length() > 1.25:
		sprint_left = 1.95 if actor_id == &"pet" else 2.15
	var route := invitation_route(goal) if invited_walk else route_to(goal)
	if invited_walk:
		brain.walk_effort = life.exploration.WALK_EFFORT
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
	# A ball or another visitor can cross the last approach after a long walk.
	retries = 3 if invited_walk and activity == "explore" else 1
	destination = route[-1]
	follow_route(route)

func follow_route(route: PackedVector3Array) -> void:
	detour = route
	var next := detour[0]
	detour.remove_at(0)
	super.walk_to(next)
	remaining += 0.65

func arrival_distance() -> float:
	if not detour.is_empty():
		return 0.025
	return 0.045

func arrived() -> void:
	if not detour.is_empty():
		if lane_clear(position, detour[0]):
			follow_route(detour)
		else:
			start_walk()
		return
	end_approach()
	if exploring:
		life.exploration.arrived(self)
	elif partnered:
		super()
	elif activity == "seeds":
		seed_interest.arrive(self)
	elif activity == "rest":
		begin_rest()
	elif activity in life.ENVIRONMENT:
		state = &"nudge" if activity == "ball" else &"observe"
		interaction_time = 1.35 if activity == "ball" else 1.4
		remaining = INF
		if state == &"observe":
			visual.play(&"idle")
	else:
		completed_individual("explore")
		state = &"idle"
		remaining = 0.45
		if not view_stop.is_empty():
			life.exploration.remember_stop(self, view_stop.key)
			look_back(view_stop.intent, view_stop.focus)
		visual.play(state)
		# A short look at the falls. Idle remains interruptible by any request.
		if activity_origin == "player" and life.ilha_viva and available():
			remaining = 3.2
		finish_individual("completed", "completed")

func start_individual(id: String, point: Vector3, duration: float, origin: String) -> void:
	finish_individual("cancelled", "other_context")
	invited_walk = origin == "player" and life.islandwide_player_invites
	departure = flat(position)
	activity = id
	activity_origin = origin
	rest_duration = duration
	if id == "rest" and flat(point - position).length() <= 0.10:
		begin_rest()
	else:
		walk_to(point)

func begin_rest() -> void:
	end_approach()
	state = &"rest"
	remaining = rest_duration
	visual.play(state)

func finish_individual(outcome: String, cause: String) -> void:
	if activity.is_empty():
		return
	end_approach()
	var finished := activity
	if finished == "seeds":
		seed_interest.watching = false
		reaction.clear()
	view_stop = {}
	activity = ""
	if exploring:
		life.exploration.interrupt(self, cause)
	life.publish(finished, self, activity_origin, outcome, cause)

func end_environment(outcome: String, cause: String) -> void:
	if outcome == "completed":
		brain.memory.completed(activity)
	state = &"idle"
	remaining = RETRY_DELAY
	visual.play(state)
	if outcome == "completed" and activity_origin == "autonomous" and life.ilha_viva:
		look_back("brincar" if activity == "ball" else "investigar", life.ball.position if activity == "ball" else puddle)
	finish_individual(outcome, cause)

func release_partner() -> void:
	end_approach()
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
	# The lookout route can leave and re-enter the clearing around the ball.
	# Keep the same navigation and clearance checks across the seam.
	if terrain.expanded and (exploring or _peripheral_lane(start, goal)):
		return terrain.ground_paths().route_lane(start, goal, life.exploration.nearby_bodies(self))
	if not dry_lane(start, goal, body.radius):
		return false
	var from := Transform3D(global_basis, flat(start) + Vector3.UP * CLEARANCE)
	return not test_move(from, flat(goal - start), null, 0.006, true)

func route_to(goal: Vector3) -> PackedVector3Array:
	if not goal.is_finite():
		return []
	goal = flat(goal)
	if terrain.expanded and _peripheral_lane(position, goal):
		return terrain.ground_paths().route(position, goal, life.exploration.nearby_bodies(self))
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
	if terrain.expanded:
		return terrain.ground_paths().route(position, goal, life.exploration.nearby_bodies(self))
	return []

func _peripheral_lane(start: Vector3, goal: Vector3) -> bool:
	return maxf(flat(start).length_squared(), flat(goal).length_squared()) > WALK_RADIUS * WALK_RADIUS

static func flat(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)
