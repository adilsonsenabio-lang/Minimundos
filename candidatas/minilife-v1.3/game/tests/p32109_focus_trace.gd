extends "res://tests/p32106_graph_90s.gd"

func focused_for_test() -> bool:
	return root.has_focus() and root.visible and DisplayServer.window_can_draw() \
		and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_MINIMIZED

func run() -> void:
	var profile := OS.get_environment("MINIMUNDOS_FIRST_LIFE_TEST_ROOT").replace("\\", "/")
	var temp := OS.get_environment("TEMP").replace("\\", "/")
	if OS.get_environment("MM32107_ONLY") != "no_transport" or OS.has_environment("MINIMUNDOS_P324_ONE_SYNTHETIC_REQUEST") \
		or profile.get_base_dir() != temp or not profile.get_file().begins_with("MiniMundos-FirstLife-P0-") \
		or OS.get_environment("APPDATA").replace("\\", "/") != profile.path_join("roaming") \
		or OS.get_environment("LOCALAPPDATA").replace("\\", "/") != profile.path_join("local") \
		or DisplayServer.get_name() != "Windows":
		quit(2)
		return
	root.title = "MiniMundos | 45 s em foco"
	var label := Label.new()
	label.position = Vector2(30,40)
	label.add_theme_font_size_override("font_size",23)
	label.text = "Teste isolado: clique nesta janela e deixe em primeiro plano.\nA ilha abre sozinha. Espere o cronometro chegar a zero.\nNao interaja com os personagens durante a medicao."
	root.add_child(label)
	print("READY_32107")
	if not await wait_state("focused",120.0):
		print("BLOCKED no_start_focus")
		quit(3)
		return
	label.queue_free()
	seed(3210)
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	panel = life.get_node("Status/SimulatedReflection")
	if not life.isolated_profile() or not panel.enabled or not life.relationship.can_write or paused or panel.local_probe != null:
		print("BLOCKED isolation_or_transport")
		quit(4)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	life.interaction_finished.connect(func(e:Dictionary) -> void: record("result",e))
	life.request_decided.connect(func(e:Dictionary) -> void: record("decision",e))
	RenderingServer.frame_post_draw.connect(did_draw)
	root.focus_entered.connect(func() -> void: observe_window("focus_entered"))
	root.focus_exited.connect(func() -> void: observe_window("focus_exited"))
	root.size_changed.connect(func() -> void: observe_window("size_changed"))
	root.visibility_changed.connect(func() -> void: observe_window("visibility_changed"))
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	var timer := Label.new()
	timer.position = Vector2(25,25)
	timer.add_theme_font_size_override("font_size",24)
	timer.add_theme_color_override("font_outline_color",Color.BLACK)
	timer.add_theme_constant_override("outline_size",8)
	timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(timer)
	timer.text = "Preparando medicao. Mantenha a janela em primeiro plano."
	var warm_deadline := Time.get_ticks_usec()+60000000
	var warm_start := -1
	while Time.get_ticks_usec() < warm_deadline:
		await process_frame
		if focused_for_test():
			if warm_start < 0:
				warm_start = Time.get_ticks_usec()
			if Time.get_ticks_usec()-warm_start >= 3000000:
				break
		else:
			warm_start = -1
	if Time.get_ticks_usec() >= warm_deadline:
		print("BLOCKED no_play_focus")
		quit(3)
		return
	var device := RenderingServer.get_video_adapter_name()
	pilot_start_us = Time.get_ticks_usec()
	var timeline := preload("res://tests/p32109_clock_trace.gd").new(pilot_start_us)
	var timeline_window := func() -> Dictionary: return timeline.window_state(root)
	var timeline_physics := func() -> void: timeline.note("physics",Time.get_ticks_usec(),timeline_window)
	var timeline_draw := func() -> void: timeline.note("draw",Time.get_ticks_usec(),timeline_window)
	physics_frame.connect(timeline_physics)
	RenderingServer.frame_post_draw.connect(timeline_draw)
	observe_window("start")
	var process_times := []
	var origin := Engine.get_physics_frames()
	var next_sample := 0
	var misses := 0
	var safety := true
	var remaining_last := -1
	var completed := false
	var elapsed := 0
	print("MEASURING_32107")
	while elapsed < 45000000:
		await process_frame
		elapsed = Time.get_ticks_usec()-pilot_start_us
		if paused or panel.local_probe != null:
			safety = false
			break
		if not focused_for_test():
			misses += 1
			break
		if elapsed >= 45000000:
			completed = true
			break
		process_times.append(elapsed)
		timeline.note("process",pilot_start_us+elapsed,timeline_window)
		var remaining := ceili(float(45000000-elapsed)/1000000.0)
		if remaining != remaining_last:
			remaining_last = remaining
			timer.text = "Medindo: %d s. Nao troque de janela." % remaining
		if elapsed < next_sample:
			continue
		next_sample = elapsed + 100000
		observe_window("sample")
		if int(elapsed / 100000) % 10 == 0:
			snapshots.append(native_sample(int(elapsed / 1000)))

	physics_frame.disconnect(timeline_physics)
	RenderingServer.frame_post_draw.disconnect(timeline_draw)
	observe_window("end")
	var draw := series(Array(draw_times_us),0,45000000)
	var process := series(process_times,0,45000000)
	var physics := Engine.get_physics_frames()-origin
	var outcome: bool = completed and safety and misses == 0 and draw.count > 1 and physics > 0
	var data := {"status":"pass" if outcome else "blocked","renderer":device,"elapsed_us":elapsed,
		"draw":draw,"process":process,"physics_ticks":physics,"focus_mismatches":misses,"window_events":window_events,
		"scope":"graphics_only","common_clock_trace":timeline.report(),"actors":snapshots,"native_events":trial_events,"draw_times_us":Array(draw_times_us),
		"active_seconds":life.active_seconds,"local_probe_active":not safety or panel.local_probe != null,
		"transport_calls":0 if safety else null,"inference":"not_used","presentation":"not_measured"}
	var out := FileAccess.open(OS.get_environment("MM32107_OUT"),FileAccess.WRITE)
	if not out:
		quit(5)
		return
	out.store_string(JSON.stringify(data))
	out.close()
	print("RESULT_32107 ",data.status)
	timer.text = "Medicao concluida." if outcome else "Medicao interrompida: a janela perdeu o foco."
	await create_timer(3.0).timeout
	quit(0 if outcome else 6)
