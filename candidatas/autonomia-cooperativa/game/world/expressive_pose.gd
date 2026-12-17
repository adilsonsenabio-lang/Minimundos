extends SkeletonModifier3D
## Add to the imported animation for this frame only. Skeleton3D restores the
## animated pose after modifiers run. No bone tracks, clips or AI state change.
var gaze_pitch := 0.0
var gaze_roll := 0.0
var running := 0.0
var ask := 0.0
var attention := 0.0
var tail := 0.0
var tail_time := 0.0
var wagging := false
var joy_serial := 0
var glance := 0.0
var beckon := 0.0
var recall := 0.0
var notice := 0.0
var follow_ring := 0.0
var carrying := false
var dip := 0.0
var bounce := 0.0
var petal_pitch := 0.0
var petal_yaw := 0.0
var petal_gesture := 0.0

func turn(rig: Skeleton3D, bone: String, axis: Vector3, angle: float) -> void:
	if is_zero_approx(angle):
		return
	var index := rig.find_bone(bone)
	if index >= 0:
		rig.set_bone_pose_rotation(index, Quaternion(axis, angle) * rig.get_bone_pose_rotation(index))

func update_tail(actor: CharacterBody3D, delta: float) -> void:
	var life: Node = actor.life
	var mood: Dictionary = life.emotions[actor.actor_id].snapshot()
	var serial: int = mood.event.get("serial", 0)
	if serial != joy_serial:
		joy_serial = serial
		tail_time = 0.0
	tail = 0.0
	wagging = false
	bounce = 0.0
	var following: bool = life.observer == actor and life.observing and not life.visiting_flowers and actor.available() and not carrying
	follow_ring = move_toward(follow_ring, 1.0 if following else 0.0, delta * 5.0)
	if mood.emotion != "Alegria" or mood.intensity <= 0.0 or serial <= 0:
		return
	tail_time += delta
	if not actor.available() or actor.brain.fatigue >= 0.50 or actor.activity != "" or actor.partnered \
			or life.active_seconds < life.refusal_until or (life.acacia_invites and life.acacia_invites.open_now()):
		return
	var envelope := smoothstep(0.0, 0.08, tail_time) * (1.0 - smoothstep(1.25, 2.2, tail_time))
	wagging = envelope > 0.0
	tail = 0.64 * envelope * sin(tail_time * TAU * 2.9)
	if mood.event.get("shared_ring", false) and actor.state == &"idle" and tail_time < 1.35:
		# Turn back once, then settle on the same feet. Never move the collider.
		var camera := actor.get_viewport().get_camera_3d()
		var direction := camera.global_basis.z
		actor.visual.rotation.y = rotate_toward(actor.visual.rotation.y, atan2(direction.x, direction.z), 6.5 * delta)
		bounce = sin(PI * clampf((tail_time - 0.38) / 0.55, 0.0, 1.0))

func _process_modification() -> void:
	var rig := get_skeleton()
	# The three authored clips all oscillate the tail, even during sleep.
	# Use the rig's local rest rotations and admit only the event-driven wag.
	var base := rig.find_bone("Tail")
	var tip := rig.find_bone("TailTip")
	if base >= 0 and tip >= 0:
		rig.set_bone_pose_rotation(base, Quaternion(Vector3.UP, tail) * rig.get_bone_rest(base).basis.get_rotation_quaternion())
		rig.set_bone_pose_rotation(tip, Quaternion(Vector3.BACK, -0.38 * tail) * rig.get_bone_rest(tip).basis.get_rotation_quaternion())
	turn(rig, "Chest", Vector3.RIGHT, running * 0.19)
	turn(rig, "Body", Vector3.RIGHT, running * 0.095)
	turn(rig, "Head", Vector3.RIGHT, -running * 0.10 - attention * 0.26 + gaze_pitch)
	turn(rig, "Head", Vector3.BACK, gaze_roll)
	turn(rig, "Head", Vector3.UP, petal_yaw)
	turn(rig, "Head", Vector3.RIGHT, petal_pitch)
	turn(rig, "Arm.R", Vector3.RIGHT, -ask * 1.15)
	turn(rig, "Arm.R", Vector3.BACK, -ask * 1.22)
	turn(rig, "Forearm.R", Vector3.RIGHT, ask * 0.48)
	turn(rig, "Chest", Vector3.RIGHT, follow_ring * 0.18 - bounce * 0.23)
	var call_weight := beckon + bounce + (petal_gesture if base >= 0 else 0.0)
	var point_weight := notice + (petal_gesture if base < 0 else 0.0)
	turn(rig, "Head", Vector3.RIGHT, glance * 0.34 + follow_ring * 0.23 + dip * 0.48 - call_weight * 0.26)
	turn(rig, "Head", Vector3.BACK, bounce * 0.29)
	turn(rig, "Ear.R", Vector3.BACK, -call_weight * 0.60)
	turn(rig, "Ear.L", Vector3.BACK, call_weight * 0.60)
	turn(rig, "Head", Vector3.BACK, recall * 0.26 - point_weight * 0.18)
	turn(rig, "Arm.R", Vector3.RIGHT, -recall * 0.95)
	turn(rig, "Arm.R", Vector3.BACK, -recall * 0.86)
	turn(rig, "Arm.L", Vector3.RIGHT, -point_weight * 1.18)
	turn(rig, "Arm.L", Vector3.BACK, point_weight * 0.5)
