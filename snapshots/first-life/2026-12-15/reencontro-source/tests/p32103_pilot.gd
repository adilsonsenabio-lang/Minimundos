extends "res://tests/p324_check.gd"

const TraceRouter := preload("res://tests/p327_track.gd")
var draw_count := 0
var draw_times_us := PackedInt64Array()
var window_events: Array[Dictionary] = []
var last_window_state := {}
var pilot_start_us := -1
var next_window_sample_us := 0
var trial_events: Array = []
var deliberations: Array = []
var last_decisions := {}
var timings: Array = []
var snapshots: Array = []

func did_draw() -> void:
	draw_count += 1
	if pilot_start_us >= 0:
		draw_times_us.append(Time.get_ticks_usec() - pilot_start_us)

func observe_window(source: String) -> void:
	if pilot_start_us < 0:
		return
	var state := {
		"focused": root.has_focus(), "visible": root.visible,
		"mode": DisplayServer.window_get_mode(),
		"minimized": DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED,
		"can_draw": DisplayServer.window_can_draw(),
		"size": str(root.size), "vsync": DisplayServer.window_get_vsync_mode(),
	}
	if source != "sample" or state != last_window_state:
		window_events.append({"us": Time.get_ticks_usec() - pilot_start_us, "source": source, "state": state})
		last_window_state = state

func native_sample(ms: int) -> Dictionary:
	var actors_out: Array = []
	for p: Actor in [acacia, favo]:
		actors_out.append({"id":str(p.actor_id),"state":str(p.state),"activity":p.activity,
			"position":str(p.position),"company":p.company,"fatigue":p.brain.fatigue,
			"curiosity":p.brain.curiosity,"emotion":life.emotions[p.actor_id].snapshot()})
	return {"ms":ms,"actors":actors_out,"relationship":life.relationship.snapshot(),
		"active_seconds":life.active_seconds,"result_serial":life.result_serial,"request_serial":life.request_serial}

func record(kind: String, ev: Dictionary) -> void:
	trial_events.append({"kind":kind,"id":ev.get("id", ""),"actor":str(ev.get("actor","")),
		"outcome":ev.get("outcome",""),"cause":ev.get("cause",""),"source":ev.get("source","")})

func run() -> void:
	var mode := OS.get_environment("MM3210_MODE")
	var slug := OS.get_environment("MM3210_SLUG")
	if mode not in ["A","B","C"] or slug.length() != 2 or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var device := RenderingServer.get_video_adapter_name()
	if not device.contains("1650"):
		print("MM3210_BLOCKED renderer=", device)
		quit(2)
		return
	seed(3210)
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	panel = life.get_node("Status/SimulatedReflection")
	if not life.isolated_profile() or not panel.enabled or not life.relationship.can_write or paused:
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	life.interaction_finished.connect(func(e:Dictionary) -> void: record("result",e))
	life.request_decided.connect(func(e:Dictionary) -> void: record("decision",e))
	var router := TraceRouter.new()
	panel.router = router
	panel.show()
	if mode == "C" and not panel.enable_local_probe():
		quit(2)
		return
	RenderingServer.frame_post_draw.connect(did_draw)
	var draws_orig := draw_count
	var start := Time.get_ticks_usec()
	pilot_start_us = start
	root.focus_entered.connect(func() -> void: observe_window("focus_entered"))
	root.focus_exited.connect(func() -> void: observe_window("focus_exited"))
	root.size_changed.connect(func() -> void: observe_window("size_changed"))
	root.visibility_changed.connect(func() -> void: observe_window("visibility_changed"))
	observe_window("start")
	var last := start
	var tick_origin := Engine.get_physics_frames()
	var requested := false
	var wanted := false
	var anchor := {}
	var accepted_ms := -1.0
	var next_snapshot := 0
	var time_to_submit := -1
	var disposition := ""
	var player_actions: Array = []
	var preview_seen := {}
	while Time.get_ticks_usec() - start < 45000000:
		await process_frame
		var now := Time.get_ticks_usec()
		var wall := now - start
		var ticks := Engine.get_physics_frames() - tick_origin
		timings.append([wall,now-last])
		last = now
		if wall >= next_window_sample_us:
			observe_window("sample")
			next_window_sample_us = wall + 100000
		if paused:
			quit(2)
			return
		if ticks >= 600 and wall < 27000000 and not wanted:
			for idx in range(2):
				var person: Actor = life.actors[idx]
				var facts_now := panel.facts(person)
				var kept: Array = []
				for option in facts_now.get("eligible", []):
					if option in ["explore","flowers","puddle","ball"]:
						kept.append(option)
				if kept.size() < 2:
					continue
				var witness := Diagnostic.Router.new()
				if not witness.request(facts_now,panel.binding(person),Time.get_ticks_msec(),Callable(),false):
					continue
				witness.cancel()
				wanted = true
				anchor = {"wall_us":wall,"tick":ticks,"actor":str(person.actor_id),"eligible":kept}
				if mode == "C":
					panel.select_actor(idx)
					time_to_submit = Time.get_ticks_usec()
					requested = panel.request_sample()
					disposition = router.status
				break
		if accepted_ms < 0.0 and router.accepted == 1 and router.stamps.has("reply_validated"):
			accepted_ms = float(int(router.stamps.reply_validated) - time_to_submit) / 1000.0
			preview_seen = router.preview.duplicate(true)
		if wall >= next_snapshot:
			snapshots.append(native_sample(wall / 1000))
			var state := life.last_autonomous_decisions.duplicate(true)
			if state != last_decisions:
				deliberations.append({"ms":wall / 1000,"decisions":state})
				last_decisions = state
			next_snapshot += 500000
	var ended_us := Time.get_ticks_usec() - start
	observe_window("end")
	pilot_start_us = -1
	var physical := Engine.get_physics_frames() - tick_origin
	var probe := panel.local_probe
	var data := {"id":slug,"condition":mode,"device":device,"fps_cap":Engine.max_fps,"size":str(root.size),
		"draws":draw_count-draws_orig,"physics_ticks":physical,"active_seconds":life.active_seconds,
		"instrumentation_version":1,"duration_us":ended_us,"draw_times_us":Array(draw_times_us),
		"window_events":window_events,"presentation_status":"not_measured","screen_occlusion_status":"not_measured",
		"diagnostics":router.diagnostics,"transport_reason":probe.transport_reason if probe else "",
		"transport_elapsed_ms":probe.elapsed_ms if probe else -1,
		"frames":timings,"positions_and_needs":snapshots,"events":trial_events,"decisions":deliberations,"actions":player_actions,
		"request_admitted":requested,"disposition_at_request":disposition,"issued":probe.issued if probe else 0,
		"http":probe.http_status if probe else 0,"tokens":probe.evaluated_tokens if probe else 0,
		"reply_ms":accepted_ms,"accepted":router.accepted,"status":router.status,"preview":preview_seen,
		"anchor":anchor,"frame_zero_us":start,"submitted_us":time_to_submit,"pending":not router.pending.is_empty(),"router_stamps":router.stamps}
	panel.cancel_request()
	var files: Array[String] = []
	snapshot_files("user://",files)
	data["files"] = files
	var out := FileAccess.open(OS.get_environment("MM3210_OUT"),FileAccess.WRITE)
	if not out or data.draws < 45 or physical < 60:
		quit(2)
		return
	out.store_string(JSON.stringify(data))
	out.close()
	quit()

