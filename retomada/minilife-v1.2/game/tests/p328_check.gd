extends "res://tests/p324_check.gd"

const Tracker := preload("res://tests/p327_track.gd")

func run() -> void:
	var mode := "REAL"
	if OS.get_environment("MINIMUNDOS_P324_ONE_SYNTHETIC_REQUEST") != "approved-test-only":
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	panel = life.get_node("Status/SimulatedReflection")
	if not life.isolated_profile() or not panel.enabled or not life.relationship.can_write:
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	# These HTTP checks run with the restored synthetic V1 counters at tick zero.
	# The writer/reader regression is independent and does exercise gameplay.
	paused = true
	acacia.position = Vector3(-1.1,0,0.8)
	favo.position = Vector3(0.75,0,0.8)
	for person: Actor in [acacia,favo]:
		person.velocity = Vector3.ZERO
		person.remaining = INF
		person.state = &"idle"
		person.company = 0.85
		person.brain.fatigue = 0.12
		person.brain.curiosity = 0.88
		person.force_update_transform()
	for i in 3:
		await process_frame
	for person: Actor in [acacia,favo]:
		person.brain.scorer.factors = {"explore":{},"flowers":{},"puddle":{},"ball":{}}
		person.activity = ""
	paused = true
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.show()
	var facts := panel.facts(panel.actor())
	var bind := panel.binding(panel.actor())
	if facts.get("eligible", []).size() < 2 or not panel.enable_local_probe():
		quit(2)
		return
	var tracker := Tracker.new()
	panel.router = tracker
	var before := probe_snapshot()
	var start := Time.get_ticks_usec()
	if not panel.request_sample():
		quit(2)
		return
	var started_ms: int = tracker.pending.started
	var last := Time.get_ticks_usec()
	var frames := 0
	var max_gap := 0
	var gap_near_deadline := 0
	var end_ms := -1
	var near_before := -1
	var near_after := -1
	print("P328_ISSUED ", JSON.stringify({"transport":panel.local_probe.issued,"t":started_ms,"utc":Time.get_unix_time_from_system()}))
	while not tracker.pending.is_empty() and Time.get_ticks_msec()-started_ms < 16500:
		await process_frame
		var now := Time.get_ticks_usec()
		var elapsed := Time.get_ticks_msec()-started_ms
		max_gap = maxi(max_gap,now-last)
		if elapsed >= 14750 and elapsed <= 15300:
			gap_near_deadline = maxi(gap_near_deadline,now-last)
		if elapsed < 15000:
			near_before = elapsed
		elif near_after < 0:
			near_after = elapsed
		if end_ms < 0 and tracker.pending.is_empty():
			end_ms = elapsed
		last = now
		frames += 1
	if end_ms < 0 and tracker.pending.is_empty():
		end_ms = Time.get_ticks_msec()-started_ms
	var probe := panel.local_probe
	var expired := tracker.status == "tempo limite" and tracker.pending.is_empty()
	var before_close := probe_snapshot()
	var cancel_us: int = int(tracker.stamps.get("cancel_return",0))-int(tracker.stamps.get("cancel_enter",0))
	var valid := probe.http_status == 200 and probe.evaluated_tokens > 0 and tracker.accepted == 1 and not tracker.preview.is_empty() and end_ms >= 0 and end_ms <= 15000
	check(valid, "model envelope, real tokens, valid preview within 15s")
	check(probe.issued == 1 and tracker.pending.is_empty() and before == before_close and panel.visible, "one request, state preserved, isolated panel")
	print("P328_RESULT ",JSON.stringify({"http":probe.http_status,"issued":probe.issued,"tokens":probe.evaluated_tokens,
		"transport_ms":probe.elapsed_ms,"load_ms":probe.loaded_ms,"eval_ms":probe.evaluated_ms,"stop":probe.stop_reason,
		"elapsed_ms":end_ms,"cancel_us":cancel_us,"frames":frames,"max_gap_us":max_gap,"near_deadline_gap_us":gap_near_deadline,
		"frame_ms_before_deadline":near_before,"first_frame_ms_after_deadline":near_after,
		"timer_started_ms":started_ms,"backoff_until":tracker.next_at,"expired":expired,
		"accepted":tracker.accepted,"rejected":tracker.rejected,"status":tracker.status,"pending":not tracker.pending.is_empty(),
		"preview":tracker.preview,"panel_text":panel.advice.text,"native_unchanged":before==before_close,
		"native_before":before,"native_after":before_close,"failures":failures,"total_us":Time.get_ticks_usec()-start}))
	panel.cancel_request()
	quit(0 if failures == 0 else 1)
