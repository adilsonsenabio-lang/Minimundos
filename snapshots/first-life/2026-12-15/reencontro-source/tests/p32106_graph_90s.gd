extends "res://tests/p32103_pilot.gd"
var tile: ColorRect
var helper := -1
var recovery_transition_us := -1

func _initialize() -> void:
	run.call_deferred()

func fits(phase: String) -> bool:
	var mini := root.mode == Window.MODE_MINIMIZED
	match phase:
		"unfocused": return not mini and root.visible and not root.has_focus()
		"minimized": return mini and not root.has_focus()
		_: return not mini and root.visible and root.has_focus() and DisplayServer.window_can_draw()

func wait_state(phase: String, seconds: float) -> bool:
	var deadline := Time.get_ticks_usec() + int(seconds * 1000000)
	var consecutive := 0
	while Time.get_ticks_usec() < deadline:
		await process_frame
		consecutive = consecutive + 1 if fits(phase) else 0
		if consecutive >= 3:
			return true
	return false

func series(times: Array, lo: int, hi: int) -> Dictionary:
	var d: Array[float] = []
	var hits := 0
	var over50 := 0
	var over100 := 0
	var prev: int = -1
	for t: int in times:
		if t < lo:
			continue
		if t >= hi:
			break
		hits += 1
		if prev >= 0:
			var ms := float(t - prev) / 1000.0
			d.append(ms)
			over50 += int(ms > 50.0)
			over100 += int(ms > 100.0)
		prev = t
	d.sort()
	if d.is_empty():
		return {"count":hits,"interval_count":0,"p95_ms":null,"p99_ms":null,"over50":null,"over100":null}
	return {"count":hits,"interval_count":d.size(),"p95_ms":d[ceili(d.size() * 0.95) - 1],
		"p99_ms":d[ceili(d.size() * 0.99) - 1],"over50":over50,"over100":over100}

func phase_measure(name: String, duration: int) -> Dictionary:
	var started := Time.get_ticks_usec() - pilot_start_us
	observe_window(name + "_start")
	var finish := started + duration * 1000000
	var tick0 := Engine.get_physics_frames()
	var process_times := []
	var unexpected := 0
	var next_sample := started
	var now := started
	while now < finish:
		await process_frame
		now = Time.get_ticks_usec() - pilot_start_us
		if now >= finish:
			break
		process_times.append(now)
		if not fits(name):
			unexpected += 1
		if now >= next_sample:
			observe_window("sample")
			next_sample = now + 100000
		tile.color = Color(0.16, 0.24 + float(process_times.size() % 2) * 0.13, 0.48)
	observe_window(name + "_end")
	var physics := Engine.get_physics_frames() - tick0
	var epoch := {"name":name,"start_us":started,"end_us":finish,"observed_end_us":now,
		"process":series(process_times,started,finish),"draw":series(Array(draw_times_us),started,finish),
		"physics_ticks":physics,"state_mismatch_samples":unexpected,"state_at_end_ok":fits(name)}
	print("GRAPH_PHASE ",JSON.stringify(epoch))
	return epoch

func stop_helper() -> void:
	if helper > 0 and OS.is_process_running(helper):
		OS.kill(helper)
	helper = -1

func finish_with(status: String, phases: Array, note: String) -> void:
	stop_helper()
	var f := FileAccess.open(OS.get_environment("MM_GRAPH_OUTPUT"),FileAccess.WRITE)
	if not f:
		quit(5)
		return
	f.store_string(JSON.stringify({"status":status,"note":note,"phases":phases,"window_events":window_events,
		"draw_times_us":Array(draw_times_us),"model":"not_used","presentation":"not_measured",
		"model_fluency":"not_evaluated","recovery_transition_us":recovery_transition_us}, "\t"))
	f.close()
	quit(0 if status == "pass" else 6)

func run() -> void:
	if OS.get_environment("MM_GRAPH_ONLY") != "p32106" or DisplayServer.get_name() != "Windows":
		quit(2)
		return
	root.title = "MiniMundos | ensaio grafico isolado sem LLM"
	tile = ColorRect.new()
	tile.size = Vector2(960,540)
	root.add_child(tile)
	pilot_start_us = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(did_draw)
	root.focus_entered.connect(func() -> void: observe_window("focus_entered"))
	root.focus_exited.connect(func() -> void: observe_window("focus_exited"))
	root.size_changed.connect(func() -> void: observe_window("size_changed"))
	root.visibility_changed.connect(func() -> void: observe_window("visibility_changed"))
	root.grab_focus()
	var phases := []
	if not await wait_state("focused",8.0):
		finish_with("blocked",phases,"initial_focus_not_confirmed")
		return
	phases.append(await phase_measure("focused",30))
	helper = OS.create_process(OS.get_executable_path(),PackedStringArray(["--path",ProjectSettings.globalize_path("res://"),"--rendering-method","gl_compatibility","--resolution","320x180","--position","30,30","--max-fps","15","--script","res://tests/p32106_graph_focus.gd","--log-file",OS.get_environment("MM_GRAPH_HELPER_LOG")]))
	if helper <= 0 or not await wait_state("unfocused",8.0):
		finish_with("blocked",phases,"loss_of_focus_not_confirmed")
		return
	phases.append(await phase_measure("unfocused",15))
	root.mode = Window.MODE_MINIMIZED
	if not await wait_state("minimized",5.0):
		finish_with("blocked",phases,"minimization_not_confirmed")
		return
	stop_helper()
	phases.append(await phase_measure("minimized",15))
	var restored_at := Time.get_ticks_usec()
	root.mode = Window.MODE_WINDOWED
	root.grab_focus()
	if not await wait_state("restored",8.0):
		finish_with("blocked",phases,"restored_focus_not_confirmed")
		return
	recovery_transition_us = Time.get_ticks_usec() - restored_at
	phases.append(await phase_measure("restored",30))
	var pass_all := true
	for e: Dictionary in phases:
		if e.process.count == 0 or e.state_mismatch_samples != 0 or not e.state_at_end_ok:
			pass_all = false
	if phases[0].draw.count < 2 or phases[3].draw.count < 2:
		pass_all = false
	finish_with("pass" if pass_all else "blocked",phases,"qualified_engine_counters_and_window_states" if pass_all else "state_or_draw_coverage_incomplete")
