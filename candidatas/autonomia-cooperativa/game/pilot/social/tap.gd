extends Node

signal tapped(point: Vector2)
const SLOP := 9.0
var fingers := {}
var mouse_down := false
var invitation_ui: CanvasLayer
var candidate := false
@export var reset_control := NodePath("../Island/Interface/ResetCamera")
@export var modal_control: NodePath
@export var local_overlay: NodePath
var start := Vector2.ZERO

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		fingers.clear()
		mouse_down = false
		candidate = false

# Observe before the camera handles touch. A press on camera UI belongs to the UI.
func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if fingers.has(event.index):
				return
			fingers[event.index] = true
			start = event.position
			candidate = fingers.size() == 1 and not mouse_down and outside_controls(start)
		elif fingers.erase(event.index):
			if not event.canceled and fingers.is_empty():
				release_at(event.position)
			candidate = false
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		if event.position.distance_to(start) > SLOP:
			candidate = false
	elif event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			candidate = false
		elif event.pressed:
			start = event.position
			mouse_down = true
			candidate = fingers.is_empty() and event.button_mask == MOUSE_BUTTON_MASK_LEFT and outside_controls(start)
		elif mouse_down:
			mouse_down = false
			if not event.canceled:
				release_at(event.position)
			candidate = false
	elif event is InputEventGesture:
		candidate = false

func outside_controls(point: Vector2) -> bool:
	if is_instance_valid(invitation_ui) and (invitation_ui.open_now() or invitation_ui.contains_point(point)):
		return false
	if not modal_control.is_empty():
		var modal := get_node_or_null(modal_control) as Control
		if modal and modal.is_visible_in_tree():
			return false
	if not local_overlay.is_empty():
		var panel := get_node_or_null(local_overlay) as Control
		if panel and panel.is_visible_in_tree() and panel.get_global_rect().has_point(point):
			return false
	return not get_node(reset_control).get_global_rect().has_point(point)

func release_at(point: Vector2) -> void:
	if candidate and point.distance_to(start) <= SLOP and outside_controls(point):
		tapped.emit(point)
