extends "res://tests/p32103_pilot.gd"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if OS.get_environment("MM32106_SMOKE") != "synthetic_only" or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var cases: Array = []
	var known := {"actor":"princess","eligible":["explore","ball"],"preferred":[],"last_completed":""}
	var binding := {"actor":"princess","scene":"fixture","profile":"fixture","session":"fixture"}
	var valid := '{"schema":1,"target":"ball","reason":"variedade","boost":0.01,"ttl":4}'
	var limited := known.duplicate(true)
	limited.eligible = ["explore"]
	var other_binding := binding.duplicate(true)
	other_binding.scene = "other"
	for entry in [
		["invalid_contract", "!invalid", known, binding, 200],
		["target_ineligible_at_reply", valid, limited, binding, 200],
		["actor_unavailable_at_reply", valid, {}, binding, 200],
		["binding_changed_scene", valid, known, other_binding, 200],
		["deadline", valid, known, binding, 15100],
		["accepted", valid, known, binding, 200]
	]:
		var r := TraceRouter.new()
		if not r.request(known,binding,100,Callable(),false):
			print("SMOKE_FAIL request")
			quit(3)
			return
		var ticket: Dictionary = r.pending.token.duplicate()
		var ok := r.receive(ticket,entry[1],entry[3],entry[2],entry[4])
		if r.diagnostics.size() != 1 or r.diagnostics[0].reason != entry[0] or bool(ok) != (entry[0] == "accepted"):
			print("SMOKE_FAIL reason=",entry[0]," got=",r.diagnostics)
			quit(4)
			return
		cases.append(r.diagnostics[0].reason)
	root.title = "MiniMundos | teste de medicao sem LLM"
	var tile := ColorRect.new()
	tile.size = Vector2(400,230)
	root.add_child(tile)
	pilot_start_us = Time.get_ticks_usec()
	observe_window("start")
	RenderingServer.frame_post_draw.connect(did_draw)
	var processed := 0
	var last_draw := 0
	for i in range(30):
		await process_frame
		processed += 1
		tile.color = Color(0.15, 0.2 + (i % 2) * 0.3, 0.65)
	last_draw = draw_count
	RenderingServer.render_loop_enabled = false
	for i in range(20):
		await process_frame
		processed += 1
	var ended := draw_count
	RenderingServer.render_loop_enabled = true
	observe_window("end")
	pilot_start_us = -1
	var valid_draws := last_draw >= 20 and ended <= last_draw + 1 and draw_times_us.size() == ended
	for i in range(1, draw_times_us.size()):
		if draw_times_us[i] <= draw_times_us[i - 1]:
			valid_draws = false
	if not valid_draws or window_events.size() < 2 or processed != 50:
		print("SMOKE_FAIL telemetry ", JSON.stringify({"process":processed,"before":last_draw,"after":ended,"timestamps":draw_times_us.size(),"window":window_events}))
		quit(5)
		return
	print("SMOKE_PASS ", JSON.stringify({"process":processed,"draws_before_disabled":last_draw,"draws_after_disabled":ended,"timestamps":draw_times_us.size(),"window":window_events,"cases":cases,"display":DisplayServer.get_name(),"gpu":RenderingServer.get_video_adapter_name(),"presentation":"not_measured","model":"not_used"}))
	quit()
