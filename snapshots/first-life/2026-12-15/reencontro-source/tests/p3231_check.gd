extends "res://tests/p31_check.gd"

var cancellations := 0
var invalidated_before_cancel := false
var elapsed := 0
var native_frames := 0

func boundary_tests() -> void:
	var b := {"actor":"princess","profile":"A","session":"S","scene":"I"}
	var f := {"actor":"princess","eligible":["flowers","explore"],"preferred":["flowers"],"last_completed":"explore"}
	var good := '{"schema":1,"target":"flowers","reason":"preferencia","boost":0.01,"ttl":8}'
	var r := Diagnostic.Router.new()
	check(r.request(f,b,0,func() -> void:
		cancellations += 1
		invalidated_before_cancel = r.pending.is_empty() and r.queued.is_empty() and r.preview.is_empty()), "W01 request")
	var old: Dictionary = r.pending.token.duplicate()
	r.queued = {}
	check(not r.watchdog(b,14999) and not r.pending.is_empty(), "W01 still pending at 14999")
	check(r.watchdog(b,15000) and r.status == "tempo limite" and r.next_at == 45000, "W01 expires exactly at 15000")
	check(cancellations == 1 and invalidated_before_cancel, "W01 invalidation before transport cancel")
	check(not r.watchdog(b,44999) and not r.request(f,b,44999) and r.attempts == 1, "W01 no automatic retry")
	check(not r.receive(old,good,b,f,45000) and r.preview.is_empty(), "W03 late reply discarded")
	for field: String in ["actor","profile","session","scene"]:
		var private_router := Diagnostic.Router.new()
		private_router.request(f,b,0)
		var token: Dictionary = private_router.pending.token.duplicate()
		var changed := b.duplicate()
		changed[field] = "other"
		check(private_router.watchdog(changed,1) and not private_router.receive(token,good,b,f,2) and private_router.preview.is_empty(), "W03 change " + field)
	var explicit := Diagnostic.Router.new()
	explicit.request(f,b,0,func() -> void:
		var old_token := b.duplicate()
		old_token["ticket"] = 1
		check(not explicit.receive(old_token,good,b,f,10), "W03 synchronous cancelled reply discarded"))
	explicit.cancel()
	check(explicit.pending.is_empty() and explicit.preview.is_empty(), "W03 explicit cancel")
	var now := 45000
	check(r.request(f,b,now), "W04 fresh request")
	var fresh: Dictionary = r.pending.token.duplicate()
	check(not r.receive(old,good,b,f,now+200) and r.pending.token == fresh and r.rejected == 1, "W04 stale reply cannot alter newer ticket")
	check(r.receive(fresh,good,b,f,now+14999) and r.expiry == now+15000, "W04 fresh reply valid; expiry capped")
	r.expire(now+15000)
	check(r.preview.is_empty(), "W04 preview disappears by deadline")
	print("W01_W03_W04 boundary_ms=14999,15000; backoff_ms=30000; transport_cancellations=",cancellations)

func missing_reply() -> void:
	await position_pair(Vector3(-1.1,0,0.8),Vector3(0.75,0,0.8))
	for person: Actor in [acacia,favo]:
		person.brain.scorer.factors = {"explore":{},"flowers":{},"puddle":{},"ball":{}}
		person.activity = ""
	panel.show()
	check(panel.request_sample(), "W02 actual panel request")
	if panel.router.pending.is_empty():
		return
	# Simulate a provider that never delivers its callback. The real panel owns the watchdog.
	panel.router.queued = {}
	var started: int = panel.router.pending.started
	var native_start: float = life.active_seconds
	while not panel.router.pending.is_empty() and Time.get_ticks_msec() < started + 20000:
		await physics_frame
		native_frames += 1
	elapsed = Time.get_ticks_msec() - started
	var native_progress: float = life.active_seconds - native_start
	check(elapsed >= 15000 and elapsed < 16000 and panel.router.pending.is_empty(), "W02 live timeout")
	check(native_frames > 100 and native_progress > 1.0, "W02 native scene kept ticking")
	check(panel.router.preview.is_empty() and panel.router.attempts == 1 and panel.router.rejected == 1 and panel.router.status == "tempo limite", "W02 no preview/retry")
	print("W02 elapsed_ms=",elapsed," physics_frames=",native_frames," native_seconds=",native_progress)
	panel.cancel_request()
	panel.hide()

func run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	fixture = OS.get_environment(Life.TEST_ROOT)
	panel = life.get_node("Status/SimulatedReflection")
	if not life.isolated_profile() or not life.relationship.can_write or not panel.enabled:
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	boundary_tests()
	await missing_reply()
	print("P3231 ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
