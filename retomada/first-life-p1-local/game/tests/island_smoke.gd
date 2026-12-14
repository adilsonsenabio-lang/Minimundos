extends SceneTree

const IslandCamera = preload("res://world/island_camera.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(scene_path) != OK:
		printerr("Falha ao carregar a cena principal.")
		quit(1)
		return
	await scene_changed
	var camera := root.get_camera_3d() as IslandCamera
	var terrain := current_scene.get_node_or_null("Terrain") as MeshInstance3D
	if camera == null or terrain == null or terrain.mesh == null:
		printerr("Cena principal sem câmera ativa ou malha de terreno.")
		quit(1)
		return

	_check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "Câmera ortográfica")
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	for point: Vector3 in [Vector3.ZERO, Vector3(5.0, 0.0, 0.0), Vector3(0.0, 0.0, -5.0)]:
		var hit := _ray(space, point)
		_check(not hit.is_empty() and is_zero_approx(hit.get("position", Vector3.UP).y),
			"Clareira plana em %s" % point)
	_check(_ray(space, Vector3.RIGHT * (camera.island_radius + 1.0)).is_empty(),
		"Colisão termina no contorno")

	var initial_yaw: float = camera.yaw
	var initial_pitch: float = camera.pitch
	var initial_size: float = camera.size

	_mouse_drag(Vector2(50.0, 10000.0), MOUSE_BUTTON_MASK_RIGHT)
	_check(not is_equal_approx(camera.yaw, initial_yaw), "Órbita com botão direito")
	_check(is_equal_approx(camera.pitch, deg_to_rad(78.0)), "Limite superior de inclinação")
	_mouse_drag(Vector2(0.0, -10000.0), MOUSE_BUTTON_MASK_RIGHT)
	_check(is_equal_approx(camera.pitch, deg_to_rad(20.0)), "Limite inferior de inclinação")
	_mouse_drag(Vector2(10000.0, 0.0), MOUSE_BUTTON_MASK_MIDDLE)
	_check(is_equal_approx(camera.focus.length(), camera.island_radius * 0.62),
		"Pan com botão do meio e limite radial")
	for step: int in range(30):
		_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(is_equal_approx(camera.size, camera.island_radius * 0.72), "Limite de aproximação")
	for step: int in range(50):
		_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(camera.size > initial_size, "Roda afasta a câmera")
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	var far_size: float = camera.size
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(is_equal_approx(camera.size, far_size), "Limite de afastamento")

	var reset := InputEventKey.new()
	reset.physical_keycode = KEY_R
	reset.pressed = true
	root.push_input(reset)
	_check(camera.focus.is_zero_approx() and is_equal_approx(camera.size, initial_size)
		and is_equal_approx(camera.yaw, initial_yaw) and is_equal_approx(camera.pitch, initial_pitch),
		"Restaura o ponto de vista inicial")

	_touch(0, Vector2(300.0, 280.0), true)
	_drag(0, Vector2(320.0, 280.0))
	var touch_yaw: float = camera.yaw
	_check(not is_equal_approx(touch_yaw, initial_yaw), "Arrasto com um dedo orbita")
	_touch(1, Vector2(420.0, 280.0), true)
	_mouse_drag(Vector2(60.0, 20.0), MOUSE_BUTTON_MASK_RIGHT)
	_drag(1, Vector2(470.0, 290.0))
	await _next_gesture_frame()
	_check(camera.size < initial_size and not camera.focus.is_zero_approx(), "Pinça e pan")
	_check(is_equal_approx(camera.yaw, touch_yaw), "Pinça e mouse concorrente não orbitam")
	_touch(1, Vector2(470.0, 290.0), false)
	_drag(0, Vector2(321.0, 280.0))
	_check(is_equal_approx(camera.yaw, touch_yaw - 0.007), "Retorno à órbita sem salto")
	_touch(0, Vector2(321.0, 280.0), false)
	_drag(0, Vector2(390.0, 280.0))
	_check(is_equal_approx(camera.yaw, touch_yaw - 0.007), "Arrasto após soltar é ignorado")

	var reset_button := current_scene.get_node("Interface/ResetCamera") as Button
	reset_button.pressed.emit()
	_check(camera.focus.is_zero_approx() and is_equal_approx(camera.size, initial_size),
		"Botão visível restaura a câmera")

	await _verify_two_finger_translation(camera, reset_button)
	await _verify_pan_event_order(camera)

	if failures == 0:
		print("M1: terreno, colisão e câmera verificados com entrada sintética.")
	quit(0 if failures == 0 else 1)


func _verify_two_finger_translation(camera: IslandCamera, reset_button: Button) -> void:
	var left := Vector2(300.0, 280.0)
	for zoom_factor: float in [0.001, 1.0, 1000.0]:
		for first: int in [0, 1]:
			for separation: float in [9.0, 50.0]:
				camera.reset_view()
				camera.zoom(zoom_factor)
				var before: float = camera.size
				var right := left + Vector2(separation, 0.0)
				var shift := Vector2(separation - 2.0, 0.0)
				var positions: Array[Vector2] = [left, right]
				_touch(0, left, true)
				_touch(1, right, true)
				_drag(first, positions[first] + shift)
				_drag(1 - first, positions[1 - first] + shift)
				await _next_gesture_frame()
				_check(is_equal_approx(camera.size, before) and not camera.focus.is_zero_approx(),
					"Pan sem zoom residual: fator %s, primeiro %d, separação %s" %
					[zoom_factor, first, separation])
				_touch(0, left + shift, false)
				_touch(1, right + shift, false)

	camera.reset_view()
	camera.zoom(1000.0)
	var at_limit: float = camera.size
	var right := left + Vector2(50.0, 0.0)
	_touch(0, left, true)
	_touch(1, right, true)
	_drag(0, left + Vector2(45.0, 0.0))
	await _next_gesture_frame()
	_drag(1, right + Vector2(45.0, 0.0))
	await _next_gesture_frame()
	_check(is_equal_approx(camera.size, at_limit), "Pan em quadros separados recupera o zoom")
	_touch(0, left, false)
	_touch(1, right, false)

	camera.reset_view()
	var normal_size: float = camera.size
	_touch(0, left, true)
	_touch(1, right, true)
	_drag(0, left - Vector2(10.0, 0.0))
	_drag(1, right + Vector2(10.0, 0.0))
	await _next_gesture_frame()
	_check(is_equal_approx(camera.size, normal_size * 50.0 / 70.0)
		and camera.focus.is_zero_approx(), "Pinça centrada aproxima sem deslocar")
	_drag(0, left + Vector2(5.0, 0.0))
	reset_button.pressed.emit()
	await _next_gesture_frame()
	_check(is_equal_approx(camera.size, normal_size) and camera.focus.is_zero_approx(),
		"Reset descarta o movimento pendente da pinça")
	_drag(0, left + Vector2(10.0, 0.0))
	current_scene.get_node("CameraInput").notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _next_gesture_frame()
	_drag(1, right + Vector2(50.0, 0.0))
	await _next_gesture_frame()
	_check(is_equal_approx(camera.size, normal_size) and camera.focus.is_zero_approx(),
		"Perda de foco descarta o gesto pendente")
	_mouse_drag(Vector2(30.0, 0.0), MOUSE_BUTTON_MASK_RIGHT)
	_check(not is_equal_approx(camera.yaw, camera.initial_yaw), "Mouse volta após a perda de foco")


func _verify_pan_event_order(camera: IslandCamera) -> void:
	var positions: Array[Vector2] = [Vector2(300.0, 280.0), Vector2(350.0, 280.0)]
	var shift := Vector2(45.0, 0.0)
	var expected_focus: Vector3
	var expected_size: float
	for split_frames: bool in [false, true]:
		for first: int in [0, 1]:
			camera.reset_view()
			var initial_size: float = camera.size
			_touch(0, positions[0], true)
			_touch(1, positions[1], true)
			_drag(first, positions[first] + shift)
			if split_frames:
				await _next_gesture_frame()
			_drag(1 - first, positions[1 - first] + shift)
			await _next_gesture_frame()
			_touch(0, positions[0] + shift, false)
			_touch(1, positions[1] + shift, false)
			if not split_frames and first == 0:
				expected_focus = camera.focus
				expected_size = camera.size
				_check(expected_focus.length() > 0.0
					and expected_focus.length() < camera.island_radius * 0.62,
					"Pan de referência desloca o foco sem atingir o limite")
				_check(is_equal_approx(expected_size, initial_size), "Pan de referência conserva zoom")
			else:
				_check(camera.focus.is_equal_approx(expected_focus)
					and is_equal_approx(camera.size, expected_size),
					"Mesmo foco e zoom: separado %s, primeiro %d (foco %s, esperado %s)" %
					[split_frames, first, camera.focus, expected_focus])


func _next_gesture_frame() -> void:
	# process_frame is emitted before _process, so wait until the subsequent frame.
	await process_frame
	await process_frame


func _ray(space: PhysicsDirectSpaceState3D, point: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 5.0, point + Vector3.DOWN * 5.0))


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("Falhou: ", description)


func _mouse_drag(relative: Vector2, mask: int) -> void:
	var event := InputEventMouseMotion.new()
	event.position = Vector2(400.0, 240.0)
	event.relative = relative
	event.button_mask = mask
	root.push_input(event, true)


func _wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(400.0, 240.0)
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func _drag(index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	root.push_input(event, true)
