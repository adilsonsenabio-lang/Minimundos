extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var test_root := OS.get_environment("FLOWERS_TEST_ROOT").replace("\\", "/")
	var roaming := test_root.path_join("roaming")
	if args.size() != 1 or args[0] not in ["base", "episodic"] or test_root.is_empty() \
			or OS.get_environment("APPDATA").replace("\\", "/") != roaming \
			or OS.get_environment("LOCALAPPDATA").replace("\\", "/") != test_root.path_join("local") \
			or OS.get_user_data_dir().replace("\\", "/") != roaming.path_join("Godot/app_userdata/MiniMundos"):
		quit(2)
		return
	var path := "res://pilot/multi_persistent/multi_persistent.tscn" if args[0] == "base" \
			else "res://pilot/episodic/episodic.tscn"
	var scene: Node = load(path).instantiate()
	root.add_child(scene)
	if not scene.floral or root.size != Vector2i(480, 270) or not root.always_on_top:
		quit(1)
		return
	for i in 600:
		await process_frame
	var process_ms := PackedFloat64Array()
	var physics_ms := PackedFloat64Array()
	var frames_ms := PackedFloat64Array()
	var previous := Time.get_ticks_usec()
	for i in 360:
		await process_frame
		var now := Time.get_ticks_usec()
		frames_ms.append((now - previous) / 1000.0)
		previous = now
		process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	var panel := scene.get_node("Diagnostics/Status") as Label
	var transform := root.get_stretch_transform() * panel.get_global_transform_with_canvas()
	var bounds := transform * Rect2(Vector2.ZERO, panel.size)
	if args[0] == "episodic" and not Rect2(Vector2.ZERO, Vector2(root.size)).encloses(bounds):
		push_error("Diagnóstico fora da área cliente em Companhia: %s" % bounds)
		quit(1)
		return
	print("%s · ms mediana/p95 · quadro %s · processo %s · física %s · painel %dx%d/480x270 · visitas %d/%d · PASS" % [
			args[0], quantiles(frames_ms), quantiles(process_ms), quantiles(physics_ms),
			int(ceil(bounds.size.x)), int(ceil(bounds.size.y)), scene.visit_serial, scene.flower_visit_serial])
	scene.free()
	quit()

func quantiles(samples: PackedFloat64Array) -> String:
	samples.sort()
	return "%.3f/%.3f" % [samples[179], samples[341]]
