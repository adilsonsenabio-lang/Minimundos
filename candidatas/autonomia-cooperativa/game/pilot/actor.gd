extends CharacterBody3D

@export var actor_id: StringName
@export var stride := 0.85 # Metres travelled per complete walk cycle.
@export var cadence := 1.0
@onready var visual := $Visual
@export var terrain_path := NodePath("../Island/Terrain")
@onready var terrain := get_node(terrain_path)
var rng := RandomNumberGenerator.new()
var target := Vector3.ZERO
var state := &"idle"
var remaining := 0.0
var previous_rest := false

func _ready() -> void:
	rng.seed = actor_id.hash()
	remaining = rng.randf_range(0.4, 1.2)
	visual.play(state)

func start_walk() -> void:
	var angle := rng.randf_range(-PI, PI)
	var radius: float = sqrt(rng.randf()) * (float(terrain.radius) * terrain.clearing_ratio - 1.0)
	walk_to(Vector3(cos(angle), 0, sin(angle)) * radius)

func walk_to(destination: Vector3) -> void:
	target = destination
	state = &"walk"
	remaining = horizontal_offset().length() / walk_speed() + 1.5
	begin_stride()

func begin_stride() -> void:
	visual.play(state, cadence)

func step_motion(offset: Vector3, delta: float) -> Vector3:
	var motion := offset.normalized() * walk_speed()
	visual.rotation.y = rotate_toward(visual.rotation.y, atan2(motion.x, motion.z), 6.0 * delta)
	return motion

func walk_speed() -> float:
	return stride * cadence / visual.player.get_animation(visual.clips[&"walk"]).length

func horizontal_offset() -> Vector3:
	return Vector3(target.x - position.x, 0, target.z - position.z)

func arrival_distance() -> float:
	return 0.10

func _physics_process(delta: float) -> void:
	remaining -= delta
	var motion := Vector3.ZERO
	if state == &"walk":
		var offset := horizontal_offset()
		if remaining <= 0.0 or is_on_wall():
			start_walk()
		elif offset.length() < arrival_distance():
			arrived()
		else:
			motion = step_motion(offset, delta)
	elif remaining <= 0.0:
		start_walk()
	velocity.x = motion.x
	velocity.z = motion.z
	velocity.y = minf(velocity.y, 0.0) - 9.8 * delta
	move_and_slide()

func arrived() -> void:
	previous_rest = not previous_rest
	state = &"rest" if previous_rest else &"idle"
	remaining = rng.randf_range(2.0, 3.6)
	visual.play(state)
