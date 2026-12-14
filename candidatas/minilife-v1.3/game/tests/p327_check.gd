extends "res://tests/p324_check.gd"

const Tracker := preload("res://tests/p327_track.gd")

func run() -> void:
	var mode := OS.get_environment("MINIMUNDOS_P327_MODE")
	if mode not in ["T01","T02"] or OS.get_environment("MINIMUNDOS_P324_ONE_SYNTHETIC_REQUEST") != "approved-test-only":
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
	var old: Dictionary = tracker.pending.token.duplicate()
	var started_ms: int = tracker.pending.started
	var last := Time.get_ticks_usec()
	var frames := 0
	var max_gap := 0
	var gap_near_deadline := 0
	var end_ms := -1
	var near_before := -1
	var near_after := -1
	var wait_ms := 18500 if mode == "T02" else 250
	while Time.get_ticks_msec()-started_ms < wait_ms or (mode == "T01" and not tracker.pending.is_empty() and Time.get_ticks_msec()-started_ms < 15000):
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
	var before_new := probe_snapshot()
	var cancel_us: int = int(tracker.stamps.get("cancel_return",0))-int(tracker.stamps.get("cancel_enter",0))
	var expired := tracker.status == "tempo limite" and tracker.pending.is_empty()
	var backoff_until := tracker.next_at
	var stale_did_not_touch_new := false
	if mode == "T02":
		check(expired and end_ms >= 15000 and end_ms < 15100 and tracker.rejected == 1, "deadline and terminal state")
		check(tracker.stamps.has("cancel_enter") and tracker.stamps.has("cancel_return") and cancel_us >= 0 and cancel_us <= 50000 and gap_near_deadline < 100000, "transport and heartbeat")
		check(tracker.preview.is_empty() and tracker.accepted == 0 and panel.local_probe.http_status == 0 and not tracker.stamps.has("reply_seen"), "no delayed wire callback")
		check(not panel.request_sample() and not tracker.request(facts,bind,backoff_until-1,Callable(),false), "no retry + backoff gate")
		check(tracker.request(facts,bind,backoff_until,Callable(),false),"new in-memory fixture ticket after backoff")
		var fresh: Dictionary = tracker.pending.token.duplicate()
		var chosen: String = facts.eligible[0]
		var raw := '{"schema":1,"target":"%s","reason":"variedade","boost":0.01,"ttl":4}' % chosen
		panel._local_reply(old,raw)
		stale_did_not_touch_new = old.ticket != fresh.ticket and tracker.pending.token == fresh and tracker.preview.is_empty() and tracker.accepted == 0 and not tracker.stamps.has("reply_seen")
		check(stale_did_not_touch_new,"discard stale callback without mutating new ticket")
		check(tracker.receive(fresh,raw,bind,facts,backoff_until+1), "fresh fixture callback still accepted")
	else:
		check(panel.local_probe.http_status == 200 and tracker.accepted == 1 and not tracker.preview.is_empty() and end_ms >= 0, "complete adapter valid response")
	check(panel.local_probe.issued == 1 and before == before_new and before == probe_snapshot(), "one network attempt and state/memory preservation")
	print("P327_RESULT ",JSON.stringify({"mode":mode,"http":panel.local_probe.http_status,"issued":panel.local_probe.issued,
		"elapsed_ms":end_ms,"cancel_us":cancel_us,"frames":frames,"max_gap_us":max_gap,"near_deadline_gap_us":gap_near_deadline,
		"frame_ms_before_deadline":near_before,"first_frame_ms_after_deadline":near_after,
		"timer_started_ms":started_ms,"backoff_until":backoff_until,"expired":expired,"stale_old_isolated":stale_did_not_touch_new,
		"native_unchanged":before==probe_snapshot(),"fixture_digest":before,"failures":failures,"total_us":Time.get_ticks_usec()-start}))
	panel.cancel_request()
	quit(0 if failures == 0 else 1)
