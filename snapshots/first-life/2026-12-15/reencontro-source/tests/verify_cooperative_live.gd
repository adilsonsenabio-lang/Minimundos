extends "res://tests/first_life_integration.gd"
const Journal := preload("res://prototype/minilife_ai/hybrid/diary/invite_log.gd")
const Card := preload("res://prototype/minilife_ai/hybrid/diary/panel.gd")
const Traits := preload("res://prototype/minilife_ai/hybrid/diary/reflection_context.gd")
var card: Node
var seeded: Dictionary = {}
var decisions: Array = []
var draws := 0
var long_frames: Array[float] = []
var long_inference: Array[float] = []
var long_previous := 0
func run() -> void:
	if not OS.has_environment("MINILIFE_BRIDGE_URL") or OS.get_environment("MM_V11_OLLAMA") != "verified-loopback" or OS.get_environment("MM_HYBRID_CONTEXT_TRIAL") != "1":
		quit(2)
		return
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife") as Life
	fixture = OS.get_environment(Life.TEST_ROOT)
	if not life.isolated_profile():
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	life.result_serial = 100
	life.invite_affinity_bonus = 0.025
	life.islandwide_player_invites = true
	life.request_decided.connect(func(e): decisions.append({"actor":e.get("actor"),"decision":e.get("decision"),"reason":e.get("cause")}))
	life.interaction_finished.connect(observe)
	var journal := Journal.mount(life, false)
	card = Card.mount(life,journal)
	RenderingServer.frame_post_draw.connect(func(): draws += 1)
	var started := Time.get_ticks_msec()
	var long_mode := OS.get_environment("MM_COOP_LONG_10M") == "1"
	if long_mode:
		RenderingServer.frame_post_draw.connect(_measure_frame)
		print("LIVE_HYBRID_10M_STARTED")
	if OS.get_environment("MM_COOP_FOCUS_REAL") == "1":
		root.title = "MiniMundos - Modelos reais em foco"
		var focus_deadline := Time.get_ticks_msec() + 16000
		while not root.has_focus() and Time.get_ticks_msec() < focus_deadline:
			await process_frame
		if not root.has_focus() or not _focus_visible():
			print("QA_REAL_FOCUS_BLOCKED window")
			quit(4)
			return
		await create_timer(2.0).timeout
		var baseline := Time.get_ticks_usec()
		RenderingServer.frame_post_draw.connect(_focus_draw)
		await create_timer(10.0).timeout
		focus_baseline = [baseline, Time.get_ticks_usec()]
		if focus_invalid_samples > 0:
			print("QA_REAL_FOCUS_BLOCKED baseline_lost_focus")
			quit(4)
			return
	await invite_ui()
	var start := Engine.get_physics_frames()
	var first_draw := draws
	await wait_result(&"pet")
	var favo_res := capture_joint(&"pet", start, first_draw)
	print("LIVE_HYBRID_FAVO ",JSON.stringify(favo_res))
	for i in 360:
		if life.ball_motion.is_zero_approx(): break
		await physics_frame
	var home := life.ball.position
	await position_pair(Actor.flat(home) + Vector3.FORWARD * 1.1, Actor.flat(home) + Vector3.LEFT * 2.0)
	favo.begin_rest()
	favo.remaining=INF
	await send_ball(&"pet")
	life.environment_retry.erase("ball")
	var n := events.size()
	if OS.get_environment("MM_COOP_FOCUS_REAL") == "1" and (not root.has_focus() or not _focus_visible()):
		print("QA_REAL_FOCUS_BLOCKED second_actor_lost_focus")
		quit(4)
		return
	await send_ball(&"princess")
	check(await await_result("ball","completed",n,240,&"princess","player","ball_contact"),"Acacia completes the ball invitation")
	start = Engine.get_physics_frames()
	first_draw = draws
	await wait_result(&"princess")
	var acacia_res := capture_joint(&"princess",start, first_draw)
	print("LIVE_HYBRID_ACACIA ",JSON.stringify(acacia_res))
	if long_mode:
		await _continue_long(started)
		print("LIVE_HYBRID_10M ",JSON.stringify({"duration_ms":Time.get_ticks_msec()-started,"render_intervals":_frame_stats(long_frames),"during_inference":_frame_stats(long_inference),"cooperative_attempts":card.qa_long_attempts,"episodes":events.size(),"decisions":decisions.size(),"assertion_failures":failures}))
	if OS.get_environment("MM_COOP_FOCUS_REAL") == "1":
		var after_at := Time.get_ticks_usec()
		await create_timer(10.0).timeout
		var until := Time.get_ticks_usec()
		var metrics: Dictionary = {"before":_focus_stats(focus_baseline[0],focus_baseline[1]),"after":_focus_stats(after_at,until),"windows":{},"samples":focus_frames.size(),"focus_missed":focus_invalid_samples}
		for key in card.qa_focus_marks.keys():
			var mark: Dictionary = card.qa_focus_marks[key]
			if mark.has("end"):
				metrics.windows[key] = {"start_offset_ms":(int(mark.start)-int(focus_baseline[0]))/1000.0,"end_offset_ms":(int(mark.end)-int(focus_baseline[0]))/1000.0,"duration_ms":(int(mark.end)-int(mark.start))/1000.0,"frames":_focus_stats(int(mark.start),int(mark.end)),"valid_response":mark.valid}
			else:
				metrics.windows[key] = {"incomplete":true}
		print("QA_REAL_FOCUS ",JSON.stringify(metrics))
	print("LIVE_HYBRID_INVITES ",JSON.stringify(decisions))
	print("LIVE_HYBRID_SUMMARY ",JSON.stringify({"setup":"two synthetic prior memories per actor; actual player-origin world events and actual backend responses","favo":favo_res,"acacia":acacia_res,"assertion_failures":failures}))
	await create_timer(2.0).timeout
	quit(0 if failures == 0 and not favo_res.is_empty() and not acacia_res.is_empty() else 3)
func send_ball(who: StringName) -> void:
	await click(life.ball,0.0,false)
	for i in 3: await physics_frame
	check(life.invite_picker.visible,"ball opens the actual recipient UI")
	life.submit_invite(who)
	for i in 3: await physics_frame
func observe(e: Dictionary) -> void:
	events.append(e)
	var who := StringName(e.get("actor",""))
	if e.get("id")!="ball" or e.get("origin")!="player" or e.get("outcome")!="completed" or seeded.has(who): return
	seeded[who]=true
	var actor := acacia if who==&"princess" else favo
	var f := Traits.snapshot(life,actor,e,{},true)
	var recent := f.duplicate()
	recent.merge({"serial":2,"outcome":"completed","origem":"autonomous"},true)
	var related := f.duplicate()
	related.merge({"serial":1,"outcome":"completed","origem":"player"},true)
	card.recall_history[who] = [recent,related]
func wait_result(who: StringName) -> void:
	var until := Time.get_ticks_msec()+24000
	while card.coop_comparison.get(who, {}).is_empty() and Time.get_ticks_msec()<until: await process_frame
func capture_joint(who: StringName, start: int, first_draw: int) -> Dictionary:
	if card.coop_comparison.get(who, {}).is_empty(): return {}
	return {"source":card.coop_labels.get(who),"compare":card.coop_comparison.get(who),"replay":card.coop_replay.get(who),"physics_frames":Engine.get_physics_frames()-start,"draw_callbacks":draws-first_draw}


func _measure_frame() -> void:
	var now := Time.get_ticks_usec()
	if long_previous > 0:
		var elapsed := float(now - long_previous) / 1000.0
		long_frames.append(elapsed)
		if not card.coop_current.is_empty():
			long_inference.append(elapsed)
	long_previous = now

func _frame_stats(samples: Array[float]) -> Dictionary:
	if samples.is_empty():
		return {}
	var sorted := samples.duplicate()
	sorted.sort()
	return {"count": sorted.size(), "p50_ms":sorted[ceili(sorted.size()*0.50)-1], "p95_ms":sorted[ceili(sorted.size()*0.95)-1], "max_ms":sorted.back(), "over_33ms": sorted.filter(func(ms):return ms>33.333).size(), "over_50ms":sorted.filter(func(ms):return ms>50.0).size()}

func _continue_long(started: int) -> void:
	for actor: Actor in [acacia, favo]:
		if is_inf(actor.remaining):
			actor.remaining = 1.0
	var invitations := Time.get_ticks_msec() + 25000
	var turn := false
	while Time.get_ticks_msec() - started < 600000:
		if Time.get_ticks_msec() >= invitations:
			invitations += 30000
			turn = not turn
			var target: Node3D = life.ball
			var point := root.get_camera_3d().unproject_position(target.global_position)
			if not root.get_visible_rect().has_point(point):
				continue
			await click(target,0.0,false)
			await physics_frame
			if life.invite_picker.visible:
				life.submit_invite(&"pet" if turn else &"princess")
		await process_frame



var focus_frames: Array[Vector2i] = []
var focus_baseline: Array = []
var focus_last := 0
var focus_invalid_samples := 0

func _focus_visible() -> bool:
	return root.visible and DisplayServer.window_get_mode(root.get_window_id()) != DisplayServer.WINDOW_MODE_MINIMIZED

func _focus_draw() -> void:
	var now := Time.get_ticks_usec()
	if not root.has_focus() or not _focus_visible():
		focus_invalid_samples += 1
	if focus_last > 0:
		focus_frames.append(Vector2i(now-focus_last,0))
	focus_marks_clock.append(now)
	focus_last = now

var focus_marks_clock: Array[int] = []
func _focus_stats(from_us: int, to_us: int) -> Dictionary:
	var chosen: Array[float] = []
	for i in range(focus_frames.size()):
		var end := focus_marks_clock[i+1]
		if end <= to_us and focus_marks_clock[i] >= from_us:
			chosen.append(float(focus_frames[i].x)/1000.0)
	return _frame_stats(chosen)


# The baseline gives both actors time to choose activities. Clear only test
# fixture residual activity before the inherited controlled invitations.
func position_pair(first: Vector3, second: Vector3) -> void:
	if OS.get_environment("MM_COOP_FOCUS_REAL") == "1":
		for actor: Actor in [acacia, favo]:
			actor.activity = ""
			actor.activity_origin = "autonomous"
			actor.interaction_time = 0.0
	await super(first, second)
