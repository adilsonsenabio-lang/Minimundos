extends SceneTree


func _initialize() -> void:
	call_deferred("_check_foundation")


func _check_foundation() -> void:
	var scene_path := "res://world/foundation.tscn"
	var load_result: Error = change_scene_to_file(scene_path)
	if load_result != OK:
		printerr("Falha ao carregar a cena principal: ", error_string(load_result))
		quit(1)
		return

	await scene_changed
	var camera: Camera3D = root.get_camera_3d()
	var world_environment := current_scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun := current_scene.get_node_or_null("Sun") as DirectionalLight3D
	var ground := current_scene.get_node_or_null("Ground") as MeshInstance3D
	var marker := current_scene.get_node_or_null("Marker") as MeshInstance3D
	if camera == null or world_environment == null or world_environment.environment == null \
			or sun == null or ground == null or ground.mesh == null \
			or marker == null or marker.mesh == null:
		printerr("Cena principal sem câmera ativa, ambiente, luz ou geometria.")
		quit(1)
		return

	var required_actions: Array[StringName] = [
		&"interact", &"camera_orbit", &"camera_pan", &"camera_zoom_in",
		&"camera_zoom_out", &"camera_reset", &"cancel",
	]
	for action: StringName in required_actions:
		if not InputMap.has_action(action) or InputMap.action_get_events(action).is_empty():
			printerr("Ação de entrada ausente ou sem eventos: ", action)
			quit(1)
			return

	print("M0: cena principal e ações de entrada verificadas.")
	quit()
