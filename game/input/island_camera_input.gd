extends Node

const IslandCamera = preload("res://world/island_camera.gd")
const MIN_PINCH_DISTANCE: float = 8.0

@export var camera: IslandCamera

var touches: Dictionary[int, Vector2] = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		touches.clear()


func _unhandled_input(event: InputEvent) -> void:
	var handled := false
	if event.is_action_pressed(&"camera_reset"):
		camera.reset_view()
		handled = true
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			touches[event.index] = event.position
		else:
			touches.erase(event.index)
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
		var indices: Array[int] = touches.keys()
		var other: int = indices[1] if indices[0] == event.index else indices[0]
		var anchor: Vector2 = touches[other]
		var old_distance := maxf(previous.distance_to(anchor), MIN_PINCH_DISTANCE)
		var new_distance := maxf(event.position.distance_to(anchor), MIN_PINCH_DISTANCE)
		camera.zoom(old_distance / new_distance)
		camera.pan((event.position - previous) * 0.5)
	return true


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
