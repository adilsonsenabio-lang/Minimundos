extends RefCounted
## A release only belongs to the presentation where its press began.
var generation := 0
var armed := {}
var bindings := {}

func reset() -> void:
	generation += 1
	armed.clear()
	for button: Button in bindings:
		button.button_down.disconnect(bindings[button][0])
		button.pressed.disconnect(bindings[button][1])
	bindings.clear()

func bind_button(button: Button, action: Callable) -> void:
	var down := arm.bind(button, generation)
	var release := commit.bind(button, generation, action)
	bindings[button] = [down, release]
	button.button_down.connect(down)
	button.pressed.connect(release)

func arm(button: Button, token: int) -> void:
	if generation == token and button.is_visible_in_tree() and not button.disabled:
		armed[button] = token

func commit(button: Button, token: int, action: Callable) -> void:
	if generation == token and armed.erase(button) and button.is_visible_in_tree() and not button.disabled:
		action.call()
