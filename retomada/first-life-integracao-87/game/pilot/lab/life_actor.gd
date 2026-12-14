extends "res://pilot/actor.gd"

const Brain := preload("res://pilot/lab/brain.gd")
@onready var brain := Brain.new(actor_id)

func _physics_process(delta: float) -> void:
	brain.advance(state, delta)
	super(delta)

func start_walk() -> void:
	if state == &"rest":
		completed_individual("rest")
	var here := Vector2(position.x, position.z)
	var radius := minf(Brain.Snapshot.RADIUS, terrain.radius * terrain.clearing_ratio - 1.0)
	var point := Vector2.from_angle(rng.randf_range(-PI, PI)) * sqrt(rng.randf()) * radius
	var destination := here.move_toward(point, Brain.Snapshot.SIGHT - 0.1)
	var choice := brain.choose(here, destination)
	if choice == null:
		state = &"idle"
		remaining = 0.5
		visual.play(state)
	elif choice.id == "rest":
		state = &"rest"
		remaining = choice.duration
		visual.play(state)
	else:
		walk_to(Vector3(destination.x, 0.0, destination.y))

func arrived() -> void:
	completed_individual("explore")
	start_walk()

func completed_individual(activity: String) -> void:
	brain.memory.completed(activity)
