extends "res://tests/p32106_graph_90s.gd"
var cue: Label

func run() -> void:
	if OS.get_environment("MM_GRAPH_ONLY") != "p32106" or DisplayServer.get_name() != "Windows":
		quit(2)
		return
	root.title = "MiniMundos | TESTE GRAFICO"
	tile = ColorRect.new()
	tile.size = Vector2(960,540)
	root.add_child(tile)
	cue = Label.new()
	cue.position = Vector2(35,45)
	cue.add_theme_font_size_override("font_size", 24)
	tile.add_child(cue)
	cue.text = "1. Clique nesta janela. Depois, Alt+Tab para outra janela.\nDeixe este teste visivel por 15 s, sem o foco."
	pilot_start_us = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(did_draw)
	root.focus_entered.connect(func() -> void: observe_window("focus_entered"))
	root.focus_exited.connect(func() -> void: observe_window("focus_exited"))
	root.size_changed.connect(func() -> void: observe_window("size_changed"))
	root.visibility_changed.connect(func() -> void: observe_window("visibility_changed"))
	var phases := []
	print("MANUAL_READY")
	if not await wait_state("focused",120.0):
		finish_with("blocked",phases,"setup_focus_not_confirmed")
		return
	if not await wait_state("unfocused",90.0):
		finish_with("blocked",phases,"manual_unfocused_not_confirmed")
		return
	print("MANUAL_UNFOCUSED_STARTED")
	phases.append(await phase_measure("unfocused",15))
	cue.text = "2. Minimize pelo botao - no alto da janela.\nNao feche no X."
	print("MANUAL_MINIMIZE_NOW")
	if not await wait_state("minimized",90.0):
		finish_with("blocked",phases,"manual_minimized_not_confirmed")
		return
	print("MANUAL_MINIMIZED_STARTED")
	phases.append(await phase_measure("minimized",15))
	cue.text = "3. Janela restaurada: deixe o foco aqui por 30 s."
	print("MANUAL_RESTORE_NOW")
	var restore_cue_us := Time.get_ticks_usec()
	if not await wait_state("restored",90.0):
		finish_with("blocked",phases,"manual_restore_not_confirmed")
		return
	observe_window("manual_restore_confirmed")
	print("MANUAL_RESTORED_STARTED")
	phases.append(await phase_measure("restored",30))
	var ok := true
	for e: Dictionary in phases:
		if e.process.count == 0 or e.state_mismatch_samples != 0 or not e.state_at_end_ok:
			ok = false
	if phases[0].draw.count < 2 or phases[2].draw.count < 2:
		ok = false
	finish_with("pass" if ok else "blocked",phases,"manual_window_states_confirmed" if ok else "state_or_draw_coverage_incomplete")
