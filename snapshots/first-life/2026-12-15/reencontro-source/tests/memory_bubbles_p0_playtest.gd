extends SceneTree
const Life := preload("res://world/first_life_runtime.gd")
var life: Life
var bubbles: CanvasLayer
var out: String
var started: int
var file: FileAccess
var rest_request := 0
var ball_prior := 0
var ring_prior := 0
var chances := 0
var seen := 0
var decisions := {}
var terminals := {}
var inputs := 0
var contacts := 0
var screen_samples := 0
var last_frame := 0
var frame_max := 0
var frame_stalls := 0
var active_frames := 0
var pending_capture := false
var shot_serial := 0

func _initialize() -> void:
	call_deferred("run")

func record(kind: String, fields: Dictionary = {}) -> void:
	var row := fields.duplicate()
	row["type"] = kind
	row["s"] = (Time.get_ticks_msec() - started) / 1000.0
	file.store_line(JSON.stringify(row))
	file.flush()

func run() -> void:
	out = OS.get_environment("MM_MEMORY_LONG_DIR")
	if not out.is_absolute_path() or change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife") as Life
	bubbles = life.get_node("MemoryBubblesP0")
	if not life.isolated_profile() or not life.interaction_finished.is_connected(bubbles._terminal):
		quit(3)
		return
	file = FileAccess.open(out.path_join("round.ndjson"), FileAccess.WRITE)
	if file == null:
		quit(4)
		return
	started = Time.get_ticks_msec()
	Engine.max_fps = 60
	life.request_decided.connect(decided)
	life.interaction_finished.connect(terminal)
	life.ball_contact.connect(func(actor: StringName, _point: Vector3): contacts += 1; record("contact", {"who":String(actor)}))
	process_frame.connect(frame)
	var camera := root.get_camera_3d()
	if camera and camera.has_method("zoom"):
		camera.zoom(0.80)
	record("started", {"profile_isolated":true, "viewport":str(root.get_visible_rect().size)})
	var total := 600.0
	if "--short-smoke" in OS.get_cmdline_user_args():
		total = 12.0
	var next_turn := 6.0
	var tick := 0
	var last_heartbeat := 0.0
	while float(Time.get_ticks_msec() - started) / 1000.0 < total:
		await create_timer(0.35).timeout
		var elapsed := float(Time.get_ticks_msec() - started) / 1000.0
		if elapsed - last_heartbeat >= 15.0:
			last_heartbeat = elapsed
			record("heartbeat", {"active":life.active_seconds,"frames":active_frames,"inputs":inputs,"chances":chances,"shown":seen})
		if elapsed < next_turn or elapsed >= total - 10.0:
			continue
		tick += 1
		next_turn = elapsed + 8.0 + float(tick % 4)
		if not is_instance_valid(camera):
			continue
		if tick % 4 == 0 and camera.has_method("orbit"):
			camera.orbit(Vector2(9, 0))
		var acacia := life.actors[0]
		var favo := life.actors[1]
		var ring_offer: Dictionary = life.offer("ring", favo, true, true)
		var ball_offer: Dictionary = life.offer("ball", acacia, true, true)
		if (acacia.state == &"rest" and rest_request == 0 and ball_prior == 0) or (ball_offer.get("cause") == "eligible" and (rest_request > 0 or ball_prior > 0)):
			invite(life.ball, &"princess")
		elif ring_offer.get("cause") == "eligible" and (ring_prior == 0 or tick % 3 != 0):
			invite(life.ring, &"pet")
		elif tick % 6 == 0 and rest_request == 0 and ball_prior == 0 and life.offer("rest", acacia, true, true).get("cause") == "eligible":
			invite(life.get_node("RestPick"), &"princess")
		else:
			match tick % 5:
				0: invite(life.ball, &"pet")
				1: invite(life.ball, &"princess")
				2: invite(life.puddle_pick, &"pet")
				3: invite(life.flowers, &"princess")
				4: invite(life.ring, &"pet")
	process_frame.disconnect(frame)
	var elapsed := (Time.get_ticks_msec()-started)/1000.0
	record("done", {"wall_s":elapsed,"active_s":life.active_seconds,"inputs":inputs,"chances":chances,"shown":seen,"capture_count":screen_samples,"contacts":contacts,"decisions":decisions,"terminals":terminals,"render_callbacks":active_frames,"largest_callback_gap_ms":frame_max,"callback_gaps_over_100ms":frame_stalls})
	file.close()
	quit()

func invite(object: Node, actor: StringName) -> void:
	inputs += 1
	life.tap_collider(object)
	life.submit_invite(actor)

func decided(event: Dictionary) -> void:
	var who := String(event.get("actor", ""))
	var activity := String(event.get("id", ""))
	var decision := String(event.get("decision", ""))
	var cause := String(event.get("cause", ""))
	var key := who + "/" + activity + "/" + decision + "/" + cause
	decisions[key] = int(decisions.get(key,0)) + 1
	var request := int(event.get("request_id",0))
	if who == "princess" and activity == "ball" and decision == "refused" and cause == "resting" and event.get("requested_actor") == "princess":
		rest_request = request
	record("decision", {"who":who,"activity":activity,"decision":decision,"cause":cause,"request":request})

func terminal(event: Dictionary) -> void:
	var who := String(event.get("actor",""))
	var activity := String(event.get("id",""))
	var origin := String(event.get("origin",""))
	var outcome := String(event.get("outcome",""))
	var serial := int(event.get("serial",0))
	var request := int(event.get("request_id",0))
	var key := who + "/" + activity + "/" + origin + "/" + outcome
	terminals[key] = int(terminals.get(key,0)) + 1
	record("terminal", {"who":who,"activity":activity,"origin":origin,"outcome":outcome,"serial":serial,"request":request})
	if outcome != "completed":
		return
	var prior := 0
	if who == "princess" and activity == "ball" and origin == "player" and request > 0:
		prior = ball_prior
		ball_prior = 0
		if rest_request > 0 and rest_request < request:
			ball_prior = serial
			rest_request = 0
	elif who == "pet" and activity == "ring":
		prior = ring_prior if origin == "player" else 0
		ring_prior = serial
	if prior > 0:
		chances += 1
		record("opportunity", {"who":who,"activity":activity,"source_serial":prior,"serial":serial,"hud_source_matches":bubbles.last_memory.get("prior") == prior and bubbles.last_memory.get("current") == serial})

func frame() -> void:
	var now := Time.get_ticks_msec()
	if last_frame > 0:
		var gap := now - last_frame
		frame_max = maxi(frame_max,gap)
		if gap > 100:
			frame_stalls += 1
	active_frames += 1
	last_frame = now
	if not is_instance_valid(bubbles.box) or not bubbles.box.visible or bubbles.box.modulate.a < 0.8:
		return
	var serial := int(bubbles.last_memory.get("current", 0))
	if serial <= shot_serial:
		return
	shot_serial = serial
	seen += 1
	var box: Control = bubbles.box
	record("shown", {"who":bubbles.last_memory.get("character",""),"kind":bubbles.last_memory.get("kind",""),"serial":serial,"click_through":box.mouse_filter == Control.MOUSE_FILTER_IGNORE,"x":box.position.x,"y":box.position.y})
	if screen_samples < 10 and not pending_capture:
		pending_capture = true
		get_shot.call_deferred(serial)

func get_shot(serial: int) -> void:
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if capture and not capture.is_empty():
		if capture.save_png(out.path_join("frame-%03d.png" % serial)) == OK:
			screen_samples += 1
	pending_capture = false
