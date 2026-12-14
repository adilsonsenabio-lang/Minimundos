extends SceneTree
const Trace := preload("res://tests/p32109_clock_trace.gd")
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	if OS.get_environment("MM32109") != "synthetic_only" or DisplayServer.get_name() != "Windows":
		quit(2)
		return
	var fixed := Trace.new(1000000)
	var state := func() -> Dictionary: return {"fixture":"state"}
	for c in Trace.STREAMS:
		fixed.note(c,1000000,state)
	fixed.note("process",1050000,state)
	fixed.note("process",1150000,state)
	fixed.note("physics",1150001,state)
	fixed.note("draw",1150002,state)
	var fixture: Array = fixed.report().long_intervals
	var exact: bool = fixture.size() == 3 and fixture[0].gap_us == 100000 and not fixture[0].over_100_ms \
		and fixture[1].gap_us == 150001 and fixture[1].over_100_ms and fixture[1].overlapping_long_intervals.size() == 2 \
		and fixture[2].window_at_interval_end.fixture == "state"
	var rect := ColorRect.new()
	rect.size = Vector2(320,180)
	root.add_child(rect)
	root.title = "MiniMundos | teste sintetico temporario"
	var collector := Trace.new(Time.get_ticks_usec())
	var ws := func() -> Dictionary: return Trace.window_state(root)
	var proc := func() -> void: collector.note("process",Time.get_ticks_usec(),ws)
	var phy := func() -> void: collector.note("physics",Time.get_ticks_usec(),ws)
	var draw := func() -> void: collector.note("draw",Time.get_ticks_usec(),ws)
	process_frame.connect(proc)
	physics_frame.connect(phy)
	RenderingServer.frame_post_draw.connect(draw)
	for i in range(25):
		await process_frame
		rect.color = Color(0.3,float(i%2)*0.4,0.5)
	var block_from := Time.get_ticks_usec()-collector.zero_us
	OS.delay_msec(125)
	var block_to := Time.get_ticks_usec()-collector.zero_us
	for i in range(15):
		await process_frame
		rect.color = Color(0.4,float(i%2)*0.4,0.5)
	var suppress_from := Time.get_ticks_usec()-collector.zero_us
	RenderingServer.render_loop_enabled = false
	await create_timer(0.24).timeout
	RenderingServer.render_loop_enabled = true
	var suppress_to := Time.get_ticks_usec()-collector.zero_us
	for i in range(15):
		await process_frame
		rect.color = Color(0.5,float(i%2)*0.4,0.5)
	process_frame.disconnect(proc)
	physics_frame.disconnect(phy)
	RenderingServer.frame_post_draw.disconnect(draw)
	var report: Dictionary = collector.report()
	var affected := {}
	var suppressed_draw := false
	var active_process := 0
	var active_physics := 0
	for row: Dictionary in report.long_intervals:
		if row.over_100_ms and row.from_us <= block_from and row.to_us >= block_to:
			affected[row.stream] = row.gap_us
		if row.stream == "draw" and row.over_100_ms and row.from_us <= suppress_from and row.to_us >= suppress_to:
			suppressed_draw = true
	for t: int in report.timestamps.process:
		active_process += int(t > suppress_from and t < suppress_to)
	for t: int in report.timestamps.physics:
		active_physics += int(t > suppress_from and t < suppress_to)
	var pass_all: bool = exact and affected.size() == 3 and suppressed_draw and active_process > 1 and active_physics > 1
	var data := {"status":"pass" if pass_all else "blocked","fixture_thresholds_pass":exact,
		"stall":{"from_us":block_from,"to_us":block_to,"channels":affected},
		"draw_suppression":{"from_us":suppress_from,"to_us":suppress_to,"detected":suppressed_draw,"process_ticks":active_process,"physics_ticks":active_physics},
		"trace":report,"gameplay":"not_run","model":"not_used","presentation":"not_measured"}
	var f := FileAccess.open(OS.get_environment("MM32109_OUT"),FileAccess.WRITE)
	if not f:
		quit(3)
		return
	f.store_string(JSON.stringify(data))
	f.close()
	print("P32109 ",data.status," ",JSON.stringify({"all_channels":affected,"threshold_fixture":exact,
		"draw_missing":suppressed_draw,"process_ticks":active_process,"physics_ticks":active_physics}))
	quit(0 if pass_all else 5)
