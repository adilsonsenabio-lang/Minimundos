extends RefCounted

const Action := preload("res://ai/action_candidate.gd")
const Snapshot := preload("res://ai/world_snapshot.gd")
const SPEED := 2.4

signal finished(action: Action, completed: bool)

var active: Action
var position := Vector2.ZERO
var phase := "livre"
var elapsed := 0.0


func start(action: Action, world: Snapshot) -> bool:
	if active != null or action == null or not action.eligible(world):
		return false
	active = action
	phase = "caminhando"
	elapsed = 0.0
	return true


func cancel() -> void:
	if active != null:
		_end(false)


func step(delta: float, world: Snapshot) -> void:
	if active == null or world.paused or delta <= 0.0:
		return
	if not active.eligible(world):
		cancel()
		return
	var goal: Vector2 = world.positions[active.id]
	var travel_time := position.distance_to(goal) / SPEED
	position = position.move_toward(goal, SPEED * delta)
	if travel_time > delta:
		phase = "caminhando"
		return
	phase = "interagindo"
	elapsed += maxf(0.0, delta - travel_time)
	if elapsed >= active.duration:
		_end(true)


func _end(completed: bool) -> void:
	var previous := active
	active = null
	phase = "livre"
	elapsed = 0.0
	finished.emit(previous, completed)
