extends SceneTree

const Life := preload("res://world/first_life_runtime.gd")
const Actor := preload("res://world/island_actor.gd")
const TARGETS := ["princess", "pet", "ring", "flowers", "explore", "rest"]
const HEIGHTS := [1.0, 0.55, 0.08, 0.32, 0.12, 0.0]

var life: Life
var targets: Array[Node3D]
var decisions: Array[Dictionary] = []
var terminals: Dictionary = {}
var latest_activity: Dictionary = {}
var fixture: String
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["protocol", "early", "late", "windows", "capture", "gates"]:
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node_or_null("MiniLife") as Life
	if not life or not life.isolated_profile():
		quit(2)
		return
	fixture = OS.get_environment(Life.TEST_ROOT)
	targets = [life.actors[0], life.actors[1], life.ring, life.flowers, life.get_node("ExplorePick"), life.get_node("RestPick")]
	life.request_decided.connect(on_decision)
	life.interaction_finished.connect(on_terminal)
	if args[0] == "capture":
		await capture()
	elif args[0] == "windows":
		await measure_windows()
	elif args[0] == "gates":
		await verify_selective_gates()
	else:
		await survey(args[0])
	print("P05.2 ", args[0], " ", "PASS" if failures == 0 else "FAIL", " decisions=", decisions.size(), " terminals=", terminals.size())
	quit(0 if failures == 0 else 1)

func on_decision(event: Dictionary) -> void:
	var data := event.duplicate(true)
	data.seconds = life.active_seconds
	decisions.append(data)

func on_terminal(event: Dictionary) -> void:
	if event.id == "company":
		latest_activity["company"] = event.duplicate()
	elif event.id in ["ring", "flowers"]:
		latest_activity[String(event.actor)] = event.duplicate()
	if event.origin != "player":
		return
	check(event.request_id > 0 and not terminals.has(event.request_id), "unique correlated terminal")
	var data := event.duplicate()
	data.seconds = life.active_seconds
	terminals[event.request_id] = data

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func survey(profile: String) -> void:
	var file := FileAccess.open(fixture.path_join(profile + ".jsonl"), FileAccess.WRITE)
	if not file:
		check(false, "open raw results")
		return
	var blocks := 10 if profile == "protocol" else 5
	var slot := 0
	if profile == "late":
		for tick in 1800:
			await physics_frame
	for block in blocks:
		for j in 6:
			var i := (j + block + (2 if profile == "late" else 0)) % 6
			var spacing := 450 + ((block * 11 + j * 7) % 13) * 37
			if profile == "early":
				spacing = 250 + ((block * 7 + j * 3) % 9) * 41
			elif profile == "late":
				spacing = 720 + ((block * 5 + j * 11) % 12) * 51
			for tick in spacing:
				await physics_frame
			slot += 1
			file.store_line(JSON.stringify(await attempt(i, slot)))
			file.flush()
	file.close()
	print("Rows: ", slot)

func attempt(index: int, slot: int) -> Dictionary:
	var t := life.active_seconds
	var before := decisions.size()
	var point := click(index)
	var event := {}
	var delay: float = -1.0
	for tick in 8:
		await physics_frame
		if decisions.size() > before:
			event = decisions.back()
			if event.decision != "pending" or terminals.has(event.request_id):
				delay = (life.active_seconds - t) * 1000.0
				break
	var exact: bool = event.get("target") == TARGETS[index]
	var accepted: bool = event.get("decision") == "accepted"
	var accepted_exact: bool = accepted and exact
	var legacy_id: String = "company" if index < 2 else TARGETS[index]
	var legacy_match: bool = event.get("id") == legacy_id and event.get("decision") in ["accepted", "refused"]
	var serial: int = event.get("request_id", 0)
	var label := life.request_label.text if not event.is_empty() else ""
	if accepted:
		for tick in 2700:
			if terminals.has(serial):
				break
			await physics_frame
	var terminal: Dictionary = terminals.get(serial, {})
	if accepted:
		check(not terminal.is_empty(), "accepted request lacked a terminal in 45 simulated seconds")
		check(terminal.is_empty() or terminal.target == event.target and terminal.actor == event.actor,
				"terminal does not match the accepted request")
	if event.get("decision") in ["accepted", "refused"]:
		check(event.source == "raycast" and not String(event.hit_node).is_empty()
				and not event.candidates.is_empty(), "raycast and eligibility evidence")
	print(slot, " ", TARGETS[index], " -> ", event.get("target", ""), " ", event.get("decision", ""),
			" ", event.get("cause", ""), " ", terminal.get("outcome", ""))
	return {"slot": slot, "expected": TARGETS[index], "click_x": point.x, "click_y": point.y,
			"seconds": t, "decision": event, "terminal": terminal, "label": label,
			"exact": exact, "accepted_exact": accepted_exact, "legacy_match": legacy_match,
			"legacy_accepted": accepted and legacy_match, "response_ms_sim": delay}

func click(index: int) -> Vector2:
	var point := root.get_camera_3d().unproject_position(targets[index].global_position + Vector3.UP * HEIGHTS[index])
	for down in [true, false]:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.position = point
		input.pressed = down
		input.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(input, true)
	return point

func measure_windows() -> void:
	var file := FileAccess.open(fixture.path_join("windows.jsonl"), FileAccess.WRITE)
	if not file:
		check(false, "open window samples")
		return
	var totals := {}
	for sample in 240:
		for tick in 30:
			await physics_frame
		for id in ["company", "flowers"]:
			for actor: Actor in life.actors:
				var result := life.offer(id, actor, true)
				var cause: String = result.cause
				var bucket: Dictionary = totals.get_or_add(id, {})
				bucket[cause] = bucket.get(cause, 0) + 1
				result.erase("goal")
				file.store_line(JSON.stringify({"sample": sample + 1, "seconds": life.active_seconds,
						"id": id, "actor": actor.actor_id, "fatigue": actor.brain.fatigue,
						"last_reservation": latest_activity.get("company" if id == "company" else String(actor.actor_id), {}),
						"company": actor.company, "curiosity": actor.brain.curiosity, "decision": result}))
	file.close()
	print("Windows: ", JSON.stringify(totals))

func capture() -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "window and graphical renderer required")
		return
	var camera := root.get_camera_3d()
	camera.set_zoom_size(13.0)
	for tick in 75:
		await physics_frame
	click(0)
	await capture_badge("resting")
	await prepare_capture()
	click(3)
	await capture_badge("accepted")
	life.flower_cooldown = 0.0
	click(1)
	await capture_badge("busy")
	life.end_visit("cancelada pelo jogador")
	for tick in 2:
		await physics_frame
	click(3)
	await capture_badge("waiting")

func prepare_capture() -> void:
	# Synthetic placements for legible screenshots. All four messages still follow real clicks.
	var first: Actor = life.actors[0]
	var second: Actor = life.actors[1]
	first.activity = ""
	second.activity = ""
	for actor in [first, second]:
		actor.state = &"idle"
		actor.remaining = INF
		actor.brain.fatigue = 0.12
		actor.brain.curiosity = 0.88
		actor.velocity = Vector3.ZERO
	first.position = Vector3(2.0, 0.0, 1.5)
	second.position = Vector3(-2.75, 0.0, -0.8)
	life.flower_cooldown = 0.0
	for tick in 3:
		await physics_frame

func capture_badge(form: String) -> void:
	for tick in 4:
		await physics_frame
	check(life.request_badge.visible and life.request_badge.form == form, "visible " + form)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(not image.is_empty() and image.save_png(fixture.path_join(form + ".png")) == OK,
			"rendered PNG for " + form)

func verify_selective_gates() -> void:
	await prepare_capture()
	var first: Actor = life.actors[0]
	var second: Actor = life.actors[1]
	first.position = Vector3(-1.10, 0.0, 0.80)
	second.position = Vector3(0.75, 0.0, 0.80)
	for actor in [first, second]:
		actor.company = 0.85
	for tick in 3:
		await physics_frame
	click(0)
	for tick in 3:
		await physics_frame
	var original: Dictionary = decisions.back()
	check(original.decision == "accepted" and original.target == "princess", "company accepts through the clicked actor")
	first.blocked = true
	for tick in 3:
		await physics_frame
	check(terminals.has(original.request_id) and terminals[original.request_id].cause_code == "blocked",
			"obstructed company has a correlated terminal")
	first.remaining = INF
	second.remaining = INF
	click(0)
	for tick in 3:
		await physics_frame
	check(decisions.back().get("cause") == "activity_cooldown", "immediate company retry still waits")
	for tick in 125:
		await physics_frame
	check(life.company_wait(false) > 0.0, "autonomous company keeps its full interval")
	click(0)
	for tick in 3:
		await physics_frame
	check(decisions.back().get("decision") == "accepted", "later gesture retries company within autonomous interval")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await physics_frame

	await prepare_capture()
	life.actor_cooldowns[second.actor_id] = life.ACTOR_INTERVAL
	check(life.offer("flowers", second, false).cause == "visitor_cooldown", "autonomous flower pacing keeps the shared interval")
	check(life.offer("flowers", second, true).cause == "eligible", "ring interval alone does not veto a flower click")
	var flower := await attempt(3, 1)
	check(flower.accepted_exact and flower.terminal.get("outcome") == "completed", "flower gesture completes after ring interval")
	second.remaining = INF
	second.brain.fatigue = 0.12
	life.flower_cooldown = 0.0
	check(life.offer("flowers", second, true).cause == "visitor_cooldown", "same visitor keeps the flower interval")
	second.state = &"rest"
	check(life.offer("flowers", second, true).cause == "resting", "rest takes precedence over flower opportunities")
