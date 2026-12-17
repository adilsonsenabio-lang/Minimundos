extends RefCounted

const IslandActor := preload("res://world/island_actor.gd")
const INPUT_WINDOW := 20.0
const BALL_CLEARANCE := 0.045
const MIN_RETURN := 0.10

var life: Node
var button: Button
var actor: IslandActor
var request_id := 0
var toy := ""
var deadline := 0.0
var pressed := false
var returning := false
var autonomous_revisit := false
var ring_triggered := false
var fetching := false
var slide_start: Transform3D
var pickup: Vector3
var elapsed := 0.0
var muzzle: BoneAttachment3D
var ground_pose: Transform3D
var safe_drop: Transform3D
var sweep := PhysicsShapeQueryParameters3D.new()
const REVISIT_INPUT_WINDOW := 2.0
var start_gap := 0.0

func _init(runtime: Node, action_button: Button) -> void:
	life = runtime
	button = action_button
	button.visibility_changed.connect(func():
		if button.is_visible_in_tree():
			button.grab_focus()
	)
	life.interaction_finished.connect(on_terminal)

func active() -> bool:
	return request_id != 0 or autonomous_revisit

func begin(id: String, visitor: IslandActor, serial: int) -> void:
	toy = id
	actor = visitor
	request_id = serial
	life.acacia_invites.actions.bind_button(button, queue_action)
	button.text = "Devolver a bola" if toy == "ball" else "Deslizar a argola"

func begin_revisit(visitor: IslandActor) -> void:
	begin("ring", visitor, 0)
	autonomous_revisit = true

func queue_action() -> void:
	if active() and button.visible:
		pressed = true

func take_action() -> bool:
	var queued := pressed
	pressed = false
	return queued

func clear() -> void:
	if fetching:
		release_ring()
	life.acacia_invites.actions.reset()
	if deadline > 0.0 and toy == "ball" and actor.state == &"idle" and actor.activity.is_empty() and not actor.partnered:
		actor.remaining = IslandActor.RETRY_DELAY
	actor = null
	autonomous_revisit = false
	request_id = 0
	toy = ""
	deadline = 0.0
	pressed = false
	returning = false
	ring_triggered = false
	button.hide()

func on_terminal(event: Dictionary) -> void:
	if autonomous_revisit:
		if event.get("id") == "ring" and event.get("actor") == actor.actor_id and event.get("origin") == "autonomous":
			clear()
		return
	if not active() or event.request_id != request_id or event.id != toy or event.actor != actor.actor_id or event.origin != "player":
		return
	if toy == "ball" and event.outcome == "completed" and event.cause == "ball_contact" and ready_for_ball():
		deadline = INF
		actor.remaining = INF
	else:
		clear()

func ready_for_ball() -> bool:
	return actor.state == &"idle" and actor.activity.is_empty() and actor.available() and not actor.partnered

func holds_ball_turn(visitor: IslandActor) -> bool:
	return toy == "ball" and deadline > 0.0 and actor == visitor

func cancel_ball() -> bool:
	if not holds_ball_turn(actor):
		return false
	if returning:
		life.ball_motion = Vector3.ZERO
	clear()
	return true

func update_ball(path_clear: bool) -> void:
	if toy != "ball" or deadline == 0.0:
		return
	if not ready_for_ball():
		cancel_ball()
		return
	if returning:
		if not path_clear:
			life.show_message("A devolução foi interrompida.")
			clear()
		elif life.ball_motion.is_zero_approx():
			var gain := start_gap - ball_gap()
			if gain >= MIN_RETURN:
				life.record_shared_play(actor.actor_id, "ball", request_id)
			clear()
			if gain >= MIN_RETURN:
				life.show_message("Bola devolvida!")
		return
	if life.active_seconds >= deadline:
		life.show_message("O tempo para devolver a bola terminou.")
		clear()
		return
	if not life.ball_motion.is_zero_approx():
		return
	var offset := IslandActor.flat(actor.position - life.ball.position)
	var space: float = offset.length() - actor.body.radius - life.BALL_RADIUS - BALL_CLEARANCE
	var step := offset.limit_length(clampf(space, 0.0, 1.50))
	if step.length() <= MIN_RETURN + 0.01 or not life.ball_step_safe(step):
		life.show_message("Sem espaço para devolver a bola.")
		clear()
		return
	button.visible = not life.invite_picker.visible
	if button.visible and is_inf(deadline):
		deadline = life.active_seconds + INPUT_WINDOW
	if not take_action() or not button.visible:
		return
	# Leave room for the final discrete physics step at the configured tick rate.
	var tick := 1.0 / Engine.physics_ticks_per_second
	var friction: float = life.BALL_DECELERATION
	var speed := sqrt(2.0 * friction * step.length() + pow(friction * tick, 2)) - friction * tick
	start_gap = offset.length()
	life.ball_motion = step.normalized() * speed
	actor.remaining = speed / friction + IslandActor.RETRY_DELAY
	returning = true
	button.hide()

func ball_gap() -> float:
	return IslandActor.flat(actor.position - life.ball.position).length()

func waits_for_ring() -> bool:
	return toy == "ring" and life.observer == actor and life.observing and not life.playing and not life.visiting_flowers

func update_ring(delta: float) -> void:
	if actor.blocked or actor.is_on_wall():
		life.end_visit("caminho ocupado")
	elif not actor.available():
		life.end_visit("pausa para descansar")
	else:
		if deadline == 0.0:
			deadline = life.active_seconds + (REVISIT_INPUT_WINDOW if autonomous_revisit else INPUT_WINDOW)
		if life.active_seconds >= deadline:
			if autonomous_revisit:
				take_action()
				button.hide()
				life.begin_slide()
			else:
				life.end_visit("tempo de resposta")
			return
		actor.face(life.ring, delta)
		button.visible = not life.invite_picker.visible
		if take_action() and button.visible:
			button.hide()
			life.begin_slide(true)
			ring_triggered = life.playing and not autonomous_revisit
			if life.playing:
				fetching = true
				slide_start = life.ring.transform
				ground_pose = slide_start
				elapsed = 0.0
				life.ring_deadline = 6.0
				var away := IslandActor.flat(life.ring.position - actor.position).normalized()
				# When facing away from the viewer, approach the landing point
				# directly so the muzzle stays in profile during pickup.
				var camera := actor.get_viewport().get_camera_3d()
				if camera and away.dot(camera.global_basis.z) < -0.7:
					away = IslandActor.flat(life.slide_goal - actor.position).normalized()
				pickup = life.slide_goal - away * 0.90

# Keep the original body, its pick area and all twelve segments together.
# Head rest origin in Favo.glb is (0, .47, .19), lip near (0, .51, .51).
const LIP := Vector3(0, 0.035, 0.337)
const RIM := Vector3(0, 0.055, -0.30)
const SLIDE_TIME := 0.46

func held_pose() -> Transform3D:
	var head := muzzle.global_transform
	var lip := head * LIP
	# Pivot at the lip. The far rim must clear the grass even at full dip.
	var clearance: float = lip.y - life.home.y - RIM.y
	var pitch := asin(clampf(clearance / (life.OUTER_RADIUS - RIM.z), 0.0, sin(0.39)))
	var yaw := atan2(head.basis.z.x, head.basis.z.z)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	return Transform3D(basis, lip - basis * RIM)

func grasp() -> void:
	var rig := actor.pose.get_skeleton()
	if not is_instance_valid(muzzle):
		muzzle = BoneAttachment3D.new()
		muzzle.name = "Focinho"
		rig.add_child(muzzle)
		muzzle.bone_name = "Head"
	# Only the carrier is exempt. Sweep a conservative footprint from the
	# floor through the lifted ring, including each step of the turn.
	var envelope := CylinderShape3D.new()
	envelope.radius = life.OUTER_RADIUS + life.SWEEP_MARGIN
	envelope.height = 1.0
	sweep.shape = envelope
	sweep.collision_mask = life.ring_query.collision_mask
	sweep.exclude = [life.ring.get_rid(), actor.get_rid()]
	actor.add_collision_exception_with(life.ring)
	actor.pose.carrying = true
	life.ring_result = "coleta"
	ground_pose = life.ring.transform
	safe_drop = ground_pose
	elapsed = 0.0

func release_ring(delivered := false) -> void:
	if actor.pose.carrying:
		actor.remove_collision_exception_with(life.ring)
		actor.pose.carrying = false
		actor.pose.dip = 0.0
		life.ring.transform = ground_pose if delivered else safe_drop
	fetching = false

func clear_path(start: Vector3, goal: Vector3) -> bool:
	if not actor.dry_lane(start, goal, sweep.shape.radius):
		return false
	sweep.transform = Transform3D(Basis.IDENTITY, IslandActor.flat(start) + Vector3.UP * 0.52)
	sweep.motion = IslandActor.flat(goal - start)
	var space := actor.get_world_3d().direct_space_state
	return space.intersect_shape(sweep, 1).is_empty() and space.cast_motion(sweep)[0] == 1.0

func move_held(pose: Transform3D) -> bool:
	# Interpolating between two different yaw angles can dip the outer edge.
	var slope := Vector2(pose.basis.x.y, pose.basis.z.y).length()
	pose.origin.y = maxf(pose.origin.y, life.home.y + life.OUTER_RADIUS * slope)
	if not clear_path(life.ring.position, pose.origin):
		life.end_visit("caminho ocupado")
		return false
	life.ring.global_transform = pose
	return true

func follow_muzzle() -> void:
	# Called after the carrier steps and turns, in the same physics tick.
	if not move_held(held_pose()):
		return
	# Esc may arrive between ticks. Keep a checked resting place clear of
	# the carrier, even when he has walked back over the pickup point.
	var forward := IslandActor.flat(life.ring.position - actor.position).normalized()
	var floor_point: Vector3 = IslandActor.flat(actor.position) + Vector3.UP * life.home.y
	for angle: float in [0.0, 0.35, -0.35, 0.70, -0.70]:
		var drop := floor_point + forward.rotated(Vector3.UP, angle) * 0.87
		if drop.distance_to(life.home) <= life.HOME_RADIUS and clear_path(life.ring.position, drop):
			safe_drop = Transform3D(Basis(Vector3.UP, actor.visual.rotation.y), drop)
			break

func return_route() -> bool:
	var home: Vector3 = life.home
	var back := IslandActor.flat(slide_start.origin - life.slide_goal).normalized()
	for angle: float in [0.0, 0.65, -0.65, 1.2, -1.2, PI]:
		var drop := home + back.rotated(Vector3.UP, angle) * 0.54
		var offset := IslandActor.flat(drop - actor.position)
		var stop := drop - offset.normalized() * 0.92
		if drop.distance_to(slide_start.origin) < 0.35 or offset.length() < 1.22:
			continue
		if actor.lane_clear(actor.position, stop) and clear_path(life.ring.position, drop):
			life.slide_goal = drop
			actor.walk_to(stop)
			return true
	return false

func advance_fetch(delta: float) -> void:
	life.ring_deadline -= delta
	if actor.blocked or actor.is_on_wall():
		life.end_visit("caminho ocupado")
		return
	if not actor.available() or life.ring_deadline <= 0.0:
		life.end_visit("pausa para descansar" if not actor.available() else "prazo esgotado")
		return
	elapsed += delta
	match life.ring_result:
		"deslocamento":
			# A rolling ball can move before the physics space refreshes its
			# broad phase. Check its live footprint as well as the full sweep.
			var ball := IslandActor.flat(life.ball.position)
			var nearest := Geometry3D.get_closest_point_to_segment(ball,
					IslandActor.flat(life.ring.position), IslandActor.flat(life.slide_goal))
			if ball.distance_to(nearest) <= life.BALL_RADIUS + life.OUTER_RADIUS + life.SWEEP_MARGIN \
					or not life.lanes_clear(life.slide_goal - life.ring.position, Vector3.ZERO):
				life.end_visit("caminho ocupado")
				return
			var t := 1.0 - pow(1.0 - minf(1.0, elapsed / SLIDE_TIME), 2)
			life.ring.position = slide_start.origin.lerp(life.slide_goal, t)
			life.ring.basis = slide_start.basis.rotated(Vector3.UP, 2.55 * t)
			if t >= 1.0:
				life.ring_result = "busca"
				actor.walk_to(pickup)
		"busca":
			if actor.state != &"idle":
				return
			actor.face(life.ring, delta)
			var offset := IslandActor.flat(life.ring.position - actor.position)
			if absf(angle_difference(actor.visual.rotation.y, atan2(offset.x, offset.z))) < 0.02:
				grasp()
		"coleta":
			actor.pose.dip = sin(PI * minf(1.0, elapsed / 0.50))
			if elapsed < 0.20 or not move_held(ground_pose.interpolate_with(held_pose(), smoothstep(0.20, 0.36, elapsed))):
				return
			if elapsed >= 0.52:
				if not return_route():
					life.end_visit("caminho ocupado")
					return
				life.ring_result = "transporte"
		"transporte":
			if actor.state == &"idle":
				ground_pose = Transform3D(Basis(Vector3.UP, actor.visual.rotation.y), life.slide_goal)
				life.ring_result = "devolução"
				elapsed = 0.0
		"devolução":
			actor.pose.dip = sin(PI * minf(1.0, elapsed / 0.45))
			if not move_held(held_pose().interpolate_with(ground_pose, smoothstep(0.12, 0.34, elapsed))):
				return
			if elapsed >= 0.45:
				release_ring(true)
				life.ring_result = "pausa final"
				life.ring_deadline = life.SETTLE_TIME
