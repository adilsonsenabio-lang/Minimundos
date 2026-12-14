extends Node

const IslandCamera = preload("res://world/island_camera.gd")
const MIN_PINCH_DISTANCE: float = 8.0

@export var camera: IslandCamera

var touches: Dictionary[int, Vector2] = {}
var pair_start_distance: float
var pair_start_size: float
var pair_start_center: Vector2
var pair_start_focus: Vector3
var pair_pending: bool = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		touches.clear()
		pair_pending = false


func _process(_delta: float) -> void:
	_flush_pair()


func reset_view() -> void:
	camera.reset_view()
	_begin_pair()


func _unhandled_input(event: InputEvent) -> void:
	var handled := false
	if event.is_action_pressed(&"camera_reset"):
		reset_view()
		handled = true
	elif event is InputEventScreenTouch:
		_track_touch(event)
		handled = true
	elif event is InputEventScreenDrag:
		handled = _drag_touch(event)
	elif touches.is_empty() and event.device != InputEvent.DEVICE_ID_EMULATION:
		handled = _handle_mouse(event)
	if handled:
		get_viewport().set_input_as_handled()


func _drag_touch(event: InputEventScreenDrag) -> bool:
	if not touches.has(event.index):
		return false
	var previous: Vector2 = touches[event.index]
	touches[event.index] = event.position
	if touches.size() == 1:
		camera.orbit(event.position - previous)
	elif touches.size() == 2:
		pair_pending = true
	return true


func _track_touch(event: InputEventScreenTouch) -> void:
	var pressed := event.pressed and not event.canceled
	if pressed == touches.has(event.index):
		return
	if not event.canceled:
		_flush_pair()
	if pressed:
		touches[event.index] = event.position
	else:
		touches.erase(event.index)
	_begin_pair()


func _begin_pair() -> void:
	pair_pending = false
	if touches.size() != 2:
		return
	var points: Array[Vector2] = touches.values()
	pair_start_center = (points[0] + points[1]) * 0.5
	pair_start_focus = camera.focus
	pair_start_distance = _pinch_distance(points)
	pair_start_size = camera.size


func _pinch_distance(points: Array[Vector2]) -> float:
	return maxf(points[0].distance_to(points[1]), MIN_PINCH_DISTANCE)


func _flush_pair() -> void:
	if not pair_pending:
		return
	pair_pending = false
	var points: Array[Vector2] = touches.values()
	var center := (points[0] + points[1]) * 0.5
	# Anchor both transforms to the start of the pair, independent of intermediate frames.
	camera.set_zoom_size(pair_start_size * pair_start_distance / _pinch_distance(points))
	camera.pan_from(center - pair_start_center, pair_start_focus, pair_start_size)


func _handle_mouse(event: InputEvent) -> bool:
	if event.is_action_pressed(&"camera_zoom_in"):
		camera.zoom(1.0 / 1.16)
	elif event.is_action_pressed(&"camera_zoom_out"):
		camera.zoom(1.16)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		camera.pan(event.relative)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		camera.orbit(event.relative)
	else:
		return false
	return true
