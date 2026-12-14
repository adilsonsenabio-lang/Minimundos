extends "res://pilot/lab/life_actor.gd"

@export_range(0.0, 1.0) var company := 0.55
var partnered := false
var blocked := false

func _physics_process(delta: float) -> void:
	if not partnered:
		company = minf(1.0, company + delta * 0.035)
	super(delta)

func available() -> bool:
	return state != &"rest" and brain.fatigue < 0.67

func start_walk() -> void:
	if partnered:
		blocked = true
		wait_here()
	else:
		super()

func arrived() -> void:
	if partnered:
		wait_here()
	else:
		super()

func wait_here() -> void:
	state = &"idle"
	remaining = INF
	visual.play(state)

func face(other: Node3D, delta: float) -> void:
	var offset := other.position - position
	visual.rotation.y = rotate_toward(visual.rotation.y, atan2(offset.x, offset.z), 6.0 * delta)

func release_partner() -> void:
	partnered = false
	blocked = false
	remaining = 0.0
	state = &"idle"
	start_walk()
