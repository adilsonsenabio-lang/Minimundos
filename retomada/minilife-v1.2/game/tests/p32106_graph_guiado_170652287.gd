extends "res://tests/p32106_graph_90s.gd"
var cue: Label
var last_line := ""

func redraw_caption(value: String) -> void:
	if value != last_line:
		last_line = value
		cue.text = value

func valid_window(phase: String) -> bool:
	var minimized := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED
	match phase:
		"unfocused": return not minimized and root.visible and not root.has_focus()
		"minimized": return minimized and not root.has_focus() and not DisplayServer.window_can_draw()
		_: return not minimized and root.visible and root.has_focus() and DisplayServer.window_can_draw()

func measure_continuous(phase: String, seconds: int, instruction: String) -> Dictionary:
	var deadline := Time.get_ticks_usec() - pilot_start_us + 150000000
	var span := seconds * 1000000
	var start := -1
	var tick0 := 0
	var samples := []
	var resets := 0
	var stable_count := 0
	var last_obs := -1000000
	redraw_caption(instruction)
	print("CUE ",phase)
	while Time.get_ticks_usec() - pilot_start_us < deadline:
		await process_frame
		var now := Time.get_ticks_usec() - pilot_start_us
		if now - last_obs > 100000:
			observe_window("sample")
			last_obs = now
		if not valid_window(phase):
			if start >= 0:
				resets += 1
				observe_window(phase + "_reset")
				print("RESET ",phase)
			start = -1
			stable_count = 0
			samples.clear()
			redraw_caption(instruction)
			continue
		stable_count += 1
		if stable_count < 3:
			continue
		if start < 0:
			start = now
			tick0 = Engine.get_physics_frames()
			observe_window(phase + "_start")
			print("START ",phase)
		if now >= start + span:
			observe_window(phase + "_end")
			var result := {"name":phase,"start_us":start,"end_us":start+span,"observed_end_us":now,
				"process":series(samples,start,start+span),"draw":series(Array(draw_times_us),start,start+span),
				"physics_ticks":Engine.get_physics_frames()-tick0,"resets":resets,"state_mismatch_samples":0,"state_at_end_ok":true}
			print("GRAPH_PHASE ",JSON.stringify(result))
			return result
		samples.append(now)
		redraw_caption("%s\n\nMedindo: %d s restantes." % [instruction,ceili(float(start+span-now)/1000000.0)])
	return {}

func run() -> void:
	if OS.get_environment("MM_GRAPH_ONLY") != "p32106" or DisplayServer.get_name() != "Windows":
		quit(2)
		return
	root.title = "MiniMundos | TESTE GRAFICO GUIADO"
	tile = ColorRect.new()
	tile.color = Color(0.12, 0.24, 0.42)
	tile.size = Vector2(960,540)
	root.add_child(tile)
	cue = Label.new()
	cue.position = Vector2(30,40)
	cue.add_theme_font_size_override("font_size",24)
	tile.add_child(cue)
	pilot_start_us = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(did_draw)
	root.focus_entered.connect(func() -> void: observe_window("focus_entered"))
	root.focus_exited.connect(func() -> void: observe_window("focus_exited"))
	root.size_changed.connect(func() -> void: observe_window("size_changed"))
	root.visibility_changed.connect(func() -> void: observe_window("visibility_changed"))
	redraw_caption("Clique nesta janela uma vez para iniciar.")
	var phases := []
	print("MANUAL_READY")
	if not await wait_state("focused",75.0):
		finish_with("blocked",phases,"setup_focus_not_confirmed")
		return
	var a := await measure_continuous("unfocused",15,"1/3: Alt+Tab uma vez. Fique na outra janela.\nNao volte ate eu avisar no chat.")
	if a.is_empty():
		finish_with("blocked",phases,"unfocused_window_not_stable")
		return
	phases.append(a)
	var b := await measure_continuous("minimized",15,"2/3: Clique no botao de minimizar (-), nao no X.\nSo restaure depois do aviso no chat.")
	if b.is_empty():
		finish_with("blocked",phases,"minimized_window_not_stable")
		return
	phases.append(b)
	var c := await measure_continuous("restored",30,"3/3: Deixe esta janela no primeiro plano.\nEla vai fechar sozinha.")
	if c.is_empty():
		finish_with("blocked",phases,"restored_window_not_stable")
		return
	phases.append(c)
	var ok: bool = a.draw.count > 1 and b.draw.count == 0 and c.draw.count > 1
	for e: Dictionary in phases:
		ok = ok and e.process.count > 0
	finish_with("pass" if ok else "blocked",phases,"qualified_engine_counters_only" if ok else "draw_or_process_coverage_incomplete")
