extends "res://pilot/ring/ring_lab.gd"

const PLAY_PROFILE := "user://minilife_ring_play_v2"
const PAUSE_TIME := 1.1
const SETTLE_TIME := 0.35
const HOME_RADIUS := 0.8
const SWEEP_MARGIN := 0.015

@export_range(0.4, 0.8, 0.05) var slide_distance := 0.65

var home: Vector3
var slide_goal: Vector3
var playing := false
var ring_query := PhysicsShapeQueryParameters3D.new()

func _init() -> void:
	folder = PLAY_PROFILE

func _ready() -> void:
	# Reuse the original mesh, label, and twelve collision nodes on one moving body.
	var original := ring
	var body := AnimatableBody3D.new()
	body.name = original.name
	body.transform = original.transform
	body.collision_layer = proxy.collision_layer
	body.collision_mask = proxy.collision_mask
	body.sync_to_physics = false
	original.replace_by(body)
	for segment in proxy.get_children():
		segment.reparent(body, false)
	proxy.free()
	original.free()
	ring = body
	proxy = body
	home = ring.position
	# A solid envelope also excludes an actor or rock occupying the hole.
	var envelope := CylinderShape3D.new()
	envelope.radius = OUTER_RADIUS + SWEEP_MARGIN
	envelope.height = 0.11
	ring_query.shape = envelope
	ring_query.collision_mask = body.collision_mask
	ring_query.exclude = [body.get_rid()]
	super()

func eligibility(actor: Actor) -> String:
	if observer == actor and playing:
		return "acompanhando a argola"
	return super(actor)

func update_visit(delta: float) -> void:
	if not observing:
		super(delta)
		if observing:
			ring_deadline = PAUSE_TIME
		return
	if observer.blocked or observer.is_on_wall():
		end_visit("caminho ocupado")
		return
	if not observer.available():
		end_visit("pausa para descansar")
		return
	ring_deadline -= delta
	if not playing:
		observer.face(ring, delta)
		if ring_deadline <= 0.0:
			begin_slide()
		return
	if ring_result == "pausa final":
		observer.face(ring, delta)
		if ring_deadline <= 0.0:
			end_visit("concluída")
		return
	if ring_deadline <= 0.0:
		end_visit("prazo esgotado")
		return
	var motion := slide_goal - ring.position
	if motion.is_zero_approx() and observer.state == &"idle":
		ring_result = "pausa final"
		ring_deadline = SETTLE_TIME
		return
	var follower_motion := observer.horizontal_offset() if observer.state == &"walk" else Vector3.ZERO
	if not lanes_clear(motion, follower_motion):
		end_visit("caminho ocupado")
		return
	ring.position = ring.position.move_toward(slide_goal, observer.walk_speed() * delta)

func begin_slide(delay_follower := false) -> void:
	var outward := (ring.position - observer.position).slide(Vector3.UP).normalized()
	var side := outward.cross(Vector3.UP)
	# For a player's throw, try the lane that opens out from the dog's
	# silhouette first. Keep both lateral options and all native sweeps.
	if delay_follower:
		var camera := get_viewport().get_camera_3d()
		if camera and outward.dot(camera.global_basis.x) * side.dot(camera.global_basis.x) < 0.0:
			side = -side
	var toward_home := (home - ring.position).normalized()
	for direction: Vector3 in [toward_home, side, -side, outward]:
		var motion := direction * slide_distance
		if motion.is_zero_approx() or (ring.position + motion).distance_to(home) > HOME_RADIUS:
			continue
		if not lanes_clear(motion, motion):
			continue
		slide_goal = ring.position + motion
		if not delay_follower:
			observer.walk_to(observer.position + motion)
		playing = true
		ring_result = "deslocamento"
		ring_deadline = slide_distance / observer.walk_speed() + 1.5
		return
	end_visit("caminho ocupado")

func lanes_clear(ring_motion: Vector3, actor_motion: Vector3) -> bool:
	# The inherited clearing is a flat disk. Keep each whole footprint inside it.
	var shape: CylinderShape3D = observer.get_node("CollisionShape3D").shape
	for point in [ring.position, ring.position + ring_motion]:
		if not inside_clearing(observer, point + point.normalized() * OUTER_RADIUS):
			return false
	for point in [observer.position, observer.position + actor_motion]:
		var flat: Vector3 = point.slide(Vector3.UP)
		if not inside_clearing(observer, flat + flat.normalized() * shape.radius):
			return false
	# Lift the tests slightly above the floor and check both initial occupancy and the sweep.
	var actor_start := observer.global_transform.translated(Vector3.UP * 0.035)
	if observer.test_move(actor_start, actor_motion, null, SWEEP_MARGIN, true):
		return false
	var space := get_world_3d().direct_space_state
	ring_query.transform = Transform3D(Basis.IDENTITY, ring.global_position + Vector3.UP * 0.08)
	if not space.intersect_shape(ring_query, 1).is_empty():
		return false
	ring_query.motion = ring_motion
	return space.cast_motion(ring_query)[0] == 1.0

func end_visit(outcome: String) -> void:
	playing = false
	super(outcome)
