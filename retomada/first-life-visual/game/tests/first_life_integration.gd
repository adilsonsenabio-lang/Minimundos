extends SceneTree

const Life := preload("res://world/first_life_runtime.gd")
const InfluenceQA := preload("res://tests/first_life_influence_cases.gd")
const Emotion := preload("res://world/first_life_emotion.gd")
const Actor := preload("res://world/island_actor.gd")
var life: Life
var acacia: Actor
var favo: Actor
var events: Array[Dictionary] = []
var failures := 0
var fixture: String

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0] in ["writer", "reader", "autonomy", "navigation", "capture", "p1", "p1-capture",
			"p2.1", "p2.2", "p2.2-long", "p2.2-writer", "p22-invite", "p2.3-writer", "p2.3-reader"]:
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	fixture = OS.get_environment(Life.TEST_ROOT)
	if not life.isolated_profile() or not life.floral:
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	life.interaction_finished.connect(record_event)
	check(life.active_seconds == 0.0 and life.result_serial == 0, "scene ready before the first tick")
	match args[0]:
		"writer":
			await writer()
		"reader":
			reader()
		"autonomy":
			await autonomy()
		"navigation":
			await navigation()
		"capture":
			await capture()
		"p1":
			await p1()
		"p1-capture":
			await p1_capture()
		"p2.1":
			await p21()
		"p2.2":
			await position_pair(Vector3(-1.1, 0, 0.8), Vector3(0.75, 0, 0.8))
			failures += await InfluenceQA.new().check_decisions(self, life)
		"p2.2-long":
			failures += await InfluenceQA.new().observe_session(self, life, events)
		"p22-invite":
			await invite_ui()
		"p2.3-writer":
			await relationship_writer()
		"p2.3-reader":
			relationship_reader()
		"p2.2-writer":
			life.emotional_influence_enabled = true
			await writer()
	print(args[0], " ", "PASS" if failures == 0 else "FAIL", " events=", events.size())
	quit(0 if failures == 0 else 1)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func record_event(event: Dictionary) -> void:
	check(event.serial == events.size() + 1, "terminal sequence must be unique")
	events.append(event)
	var moods := {"ball": "Alegria", "puddle": "Curiosidade", "flowers": "Encanto",
			"company": "Aconchego", "rest": "Tranquilidade"}
	for actor_id: StringName in life.emotions:
		var state := life.emotions[actor_id].snapshot()
		var applies: bool = moods.has(event.id) and event.outcome == "completed" \
				and (event.actor == actor_id or event.id == "company")
		if applies:
			check(state.event.get("serial") == event.serial and state.event.get("actor") == actor_id
					and state.event.get("id") == event.id and state.event.get("outcome") == event.outcome
					and state.event.get("cause") == event.cause and state.emotion == moods[event.id]
					and state.intensity > 0.0 and state.intensity <= 1.0,
					"P2.1 expected causal emotion: %s %s" % [actor_id, event])
		else:
			check(state.event.get("serial", 0) < event.serial, "P2.1 unrelated result affected %s: %s" % [actor_id, event])

func position_pair(first: Vector3, second: Vector3) -> void:
	for actor: Actor in [acacia, favo]:
		actor.velocity = Vector3.ZERO
		actor.remaining = INF
		actor.state = &"idle"
		actor.company = 0.85
		actor.brain.fatigue = 0.12
		actor.brain.curiosity = 0.88
	acacia.position = first
	favo.position = second
	for i in 3:
		await physics_frame

func await_result(id: String, outcome: String, after: int, frames: int = 1200, who := &"", source := "", cause := "") -> bool:
	for tick in frames:
		for i in range(after, events.size()):
			var event := events[i]
			if event.id == id and event.outcome == outcome and (who.is_empty() or event.actor == who) \
					and (source.is_empty() or event.origin == source) and (cause.is_empty() or event.cause == cause):
				print(id, " ", outcome, " ", event.actor, " ", event.origin, " cause=", event.cause, " frame=", tick)
				return true
		await physics_frame
	print("Outcomes: ", events, " feedback=", life.request_label.text, " social=", life.phase, " ring=", life.ring_result, " flowers=", life.flower_result)
	return false

func mouse_at(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)

func click(node: Node3D, height: float, automatic := true) -> void:
	var point := root.get_camera_3d().unproject_position(node.global_position + Vector3.UP * height)
	mouse_at(point)
	if automatic and not node is Actor:
		for i in 3:
			await physics_frame
		check(life.invite_picker.visible, "object click opens recipient picker")
		life.submit_invite(&"")
		for i in 3:
			await physics_frame

func invite_ui() -> void:
	var decisions: Array[Dictionary] = []
	life.request_decided.connect(func(event: Dictionary) -> void: decisions.append(event))
	var home := life.ball.position
	await position_pair(Actor.flat(home) + Vector3.LEFT * 2.0, Actor.flat(home) + Vector3.FORWARD * 1.1)
	acacia.begin_rest()
	acacia.remaining = INF
	var choices := life.invite_picker.get_node("Row/Choices")
	await click(life.ball, 0.0, false)
	for i in 3:
		await physics_frame
	check(life.invite_picker.visible and life.pending_object == "ball" and decisions.is_empty(), "ball opens UI without sending")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		var frame_image := root.get_texture().get_image()
		check(not frame_image.is_empty() and frame_image.save_png(fixture.path_join("invite-preview.png")) == OK, "save actual invite panel")
	mouse_at((choices.get_node("Cancel") as Button).get_global_rect().get_center())
	for i in 3:
		await physics_frame
	check(not life.invite_picker.visible and decisions.is_empty(), "cancel closes without dispatch or click-through")
	await click(life.ball, 0.0, false)
	for i in 3:
		await physics_frame
	mouse_at((choices.get_node("Acacia") as Button).get_global_rect().get_center())
	for i in 3:
		await physics_frame
	check(decisions.size() == 1 and decisions.back().get("decision") == "refused"
			and decisions.back().get("actor") == &"princess" and decisions.back().get("cause") == "resting"
			and decisions.back().get("candidates", []).size() == 1 and favo.activity != "ball",
			"resting Acacia refuses; Favo is not a fallback")
	await click(life.ball, 0.0, false)
	for i in 3:
		await physics_frame
	mouse_at((choices.get_node("Favo") as Button).get_global_rect().get_center())
	for i in 3:
		await physics_frame
	check(decisions.size() == 2 and decisions.back().get("decision") == "accepted"
			and decisions.back().get("actor") == &"pet" and decisions.back().get("candidates", []).size() == 1
			and decisions.back().get("source") == "raycast", "explicit Favo uses production GUI and one candidate")
	check(await await_result("ball", "completed", 0, 160, &"pet", "player", "ball_contact"), "physical contact still completes invitation")
	print("Recipient UI: cancel, explicit refusal without fallback, explicit accepted and real contact verified.")


func writer() -> void:
	check(life.session.source == "novo" and life.source == "novo" and life.flower_source == "novo", "brand-new V1 profile")
	await position_pair(Vector3(-1.1, 0, 0.8), Vector3(0.75, 0, 0.8))
	await click(acacia, 1.0)
	check(await await_result("company", "completed", 0), "click should complete company")
	check(life.session.duo.profiles.princess.weight > 0.5 and life.session.duo.profiles.pet.weight > 0.5, "both social memories reinforced")
	check(not acacia.partnered and not favo.partnered, "company releases both actors")

	await position_pair(Vector3(2.9, 0, -0.6), Vector3(-3.0, 0, 1.5))
	life.ring_cooldown = 0.0
	var marker := events.size()
	await click(life.ring, 0.08)
	for i in 3:
		await physics_frame
	check(life.observer == acacia, "ring selected by actual mouse event and ray")
	check(not life.request("company", acacia), "no overlapping social reservation")
	check(await await_result("ring", "completed", marker), "ring should move and settle")
	check(life.interests.princess.weight > 0.5 and life.confirmed == 1, "one ring reinforcement")
	life._finish_visit(life.visit_serial, "concluída")
	check(life.confirmed == 1, "duplicate ring terminal ignored")

	await position_pair(Vector3(3.0, 0, 1.5), Vector3(-2.75, 0, -0.8))
	life.flower_cooldown = 0.0
	marker = events.size()
	await click(life.flowers, 0.32)
	check(await await_result("flowers", "completed", marker), "flower observation completes")
	check(life.flower_interests.pet.weight > 0.5 and life.flower_generation == 1, "one flower reinforcement")
	life.finish_flower_visit(life.flower_visit_serial, "concluída")
	check(life.flower_generation == 1, "duplicate flower terminal ignored")

	paused = true
	life.session.flush()
	life.flush_environment()
	life.flush_flowers()
	var expected := FileAccess.open(fixture.path_join("before-exit.json"), FileAccess.WRITE)
	expected.store_string(JSON.stringify(snapshot(), "", true, true))

func reader() -> void:
	check(not life.emotional_influence_enabled, "P2.2 opt-in is not persisted")
	check(life.active_seconds == 0.0 and life.result_serial == 0 and life.visit_serial == 0
			and life.flower_visit_serial == 0, "restoration before the first cycle")
	check(life.session.writable and life.writable and life.flower_writable, "all three locks reacquired")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture.path_join("before-exit.json")))
	check(saved is Dictionary and JSON.parse_string(JSON.stringify(snapshot(), "", true, true)).recursive_equal(saved, 12), "three V1 contracts, waits, weights and sequences restored")
	for emotion: Emotion in life.emotions.values():
		var state := emotion.snapshot()
		check(state.emotion == "Neutra" and state.intensity == 0.0 and state.event.is_empty(),
				"P2.1 emotions do not survive reopening a populated V1 profile")
	print("Restored before first tick with neutral emotions: ", JSON.stringify(snapshot()))

func snapshot() -> Dictionary:
	return {"social": life.session.duo.snapshot(life.session.generation), "ring": life.snapshot_ring(),
			"flowers": life.snapshot_flowers(), "ring_generation": life.confirmed, "flower_generation": life.flower_generation}

func autonomy() -> void:
	var activities := {}
	var actors_seen := {}
	var samples := 0
	for tick in 7200:
		await physics_frame
		if tick % 6 != 0:
			continue
		for actor: Actor in [acacia, favo]:
			check(actor.dry(actor.position, actor.body.radius), "actor footprint left dry ground")
			check(absf(actor.position.y) < 0.05, "ground contact")
			check(not actor.partnered or actor.activity.is_empty(), "single action per actor")
		check(acacia.position.distance_to(favo.position) > 1.01, "actors overlap")
		samples += 1
	for event: Dictionary in events:
		if event.outcome == "completed":
			activities[event.id] = activities.get(event.id, 0) + 1
			actors_seen[event.actor] = true
	check(activities.has("explore") and activities.has("rest") and actors_seen.size() == 2, "both actors complete individual routines")
	check(activities.has("company") and activities.has("ring") and activities.has("flowers"), "all world opportunities complete without player")
	check(activities.has("ball") and activities.has("puddle"), "ball and puddle complete in the unmodified autonomous session")
	print("Autonomous completions: ", activities, " safe samples per actor=", samples)

func navigation() -> void:
	# Keep shared opportunities out of the individual route cases.
	life.cooldown = INF
	life.ring_cooldown = INF
	life.flower_cooldown = INF
	await position_pair(Vector3(-1.9, 0, 0.6), Vector3(0, 0, 0.6))
	var target := Vector3(2.5, 0, 0.6)
	var detour := acacia.route_to(target)
	check(detour.size() == 2, "stationary actor triggers a detour")
	check(acacia.route_to(Vector3(8.47, 0, -0.38)).is_empty(), "lake forbidden")
	check(acacia.route_to(Vector3(-4.5, 0, 4.85)).is_empty(), "puddle forbidden")
	check(acacia.route_to(Vector3(0, 0, 9.35)).is_empty(), "rim forbidden")
	acacia.start_individual("explore", target, 0.0, "autonomous")
	check(await await_result("explore", "completed", 0), "reaches destination without touching Favo")

	await position_pair(Vector3(3.0, 0, 1.5), Vector3(-2.75, 0, -0.8))
	life.flower_cooldown = 0.0
	var marker := events.size()
	await click(life.flowers, 0.32)
	for i in 3:
		await physics_frame
	check(life.observer == favo and favo.partnered, "flower click reserves exactly one actor")
	var cancel := InputEventKey.new()
	cancel.physical_keycode = KEY_ESCAPE
	cancel.pressed = true
	root.push_input(cancel)
	check(await await_result("flowers", "cancelled", marker, 30), "escape cancels delivery")
	check(not favo.partnered and life.flower_generation == 0, "cancel does not learn")
	check(not life.request("flowers"), "cooldown refuses repeat click")
	life.flower_cooldown = INF

	await position_pair(Vector3(-4.8, 0, -1.65), Vector3(1.8, 0, 2.0))
	acacia.brain.fatigue = 0.45
	marker = events.size()
	root.get_camera_3d().orbit(Vector2(310.0, 105.0))
	await click(life.get_node("RestPick"), 0.0)
	for i in 300:
		if acacia.state == &"rest":
			break
		await physics_frame
	check(acacia.activity == "rest" and acacia.activity_origin == "player", "rest mat click offered to the tired actor")
	check(acacia.state == &"rest" and not life.request("company", acacia), "requests can be declined during rest")
	check(await await_result("rest", "completed", marker, 1200, &"princess", "player"), "rest request requires arrival and completes")
	await position_pair(Vector3(-2.9, 0, 1.2), Vector3(3.6, 0, 1.7))
	acacia.brain.curiosity = 0.10
	root.get_camera_3d().reset_view()
	marker = events.size()
	await click(life.get_node("ExplorePick"), 0.12)
	check(await await_result("explore", "completed", marker, 650, &"pet", "player"), "lookout click is an exploration suggestion")

	await position_pair(Vector3(-1.9, 0, 0.6), Vector3(-3.0, 0, 2.0))
	marker = events.size()
	acacia.start_individual("explore", target, 0.0, "autonomous")
	var obstacle := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 1.0, 3.6)
	collision.shape = box
	obstacle.add_child(collision)
	obstacle.position = Vector3(0.0, 0.5, 0.6)
	current_scene.add_child(obstacle)
	check(await await_result("explore", "cancelled", marker, 600, &"princess", "autonomous", "blocked"), "new obstacle cancels an obstructed route safely")
	var near_box := Vector2(clampf(acacia.position.x, -box.size.x / 2.0, box.size.x / 2.0),
			clampf(acacia.position.z, obstacle.position.z - box.size.z / 2.0, obstacle.position.z + box.size.z / 2.0))
	var clearance := Vector2(acacia.position.x, acacia.position.z).distance_to(near_box)
	check(acacia.position.x < obstacle.position.x and clearance >= acacia.body.radius - 0.005,
			"route stops on the safe side (position %s, clearance %.3f m)" % [acacia.position, clearance])
	obstacle.queue_free()
	marker = events.size()
	check(await await_result("explore", "completed", marker, 1200, &"princess")
			or await await_result("rest", "completed", marker, 1200, &"princess"), "actor returns to an individual routine")
	print("Dry bounds, detour, blocking and recovery, clicks, cancellation, cooldown and refusal checked.")

func p1() -> void:
	var contacts: Array[Dictionary] = []
	var decisions: Array[Dictionary] = []
	life.ball_contact.connect(func(actor: StringName, point: Vector3) -> void:
		contacts.append({"actor": actor, "point": point}))
	life.request_decided.connect(func(event: Dictionary) -> void: decisions.append(event))
	var home := life.ball.position
	# Deterministic starting positions and needs. Each approach still runs real physics.
	await position_pair(Actor.flat(home) + Vector3.LEFT * 2.0, Actor.flat(home) + Vector3.FORWARD * 2.0)
	acacia.brain.curiosity = 0.44
	favo.brain.curiosity = 0.44
	check(life.offer("ball", favo, false).cause == "eligible" and life.offer("ball", acacia, false).cause == "object_interest",
			"F04 existing play bias changes receptivity at equal needs and distance")
	favo.position = Actor.flat(home) + Vector3.FORWARD * 1.1
	for i in 15:
		await physics_frame
	check(life.ball.position == home and contacts.is_empty(), "F02 a nearby idle actor cannot move the ball")
	acacia.begin_rest()
	acacia.remaining = INF
	# Click while one actor is resting and the other is receptive.
	favo.brain.curiosity = 0.88
	await click(life.ball, 0.0)
	for i in 2:
		await physics_frame
	check(not decisions.is_empty() and decisions.back().get("decision") == "accepted"
			and decisions.back().get("actor") == &"pet" and decisions.back().get("source") == "raycast"
			and life.request_badge.form == "accepted" and life.request_badge.target == life.ball,
			"F05/F09 clicking the ball offers an activity and anchors the existing accepted badge")
	check(life.ball.position == home and contacts.is_empty(), "F02 the accepted click has no physical effect")
	check(not life.request("ball", favo) and not life.request("puddle", acacia)
			and life.request_badge.form == "resting" and acacia.state == &"rest", "F05/F07 duplicate and protected rest refusals")
	check(await await_result("ball", "completed", 0, 160, &"pet", "player", "ball_contact"), "F02 walking into the ball creates contact")
	check(contacts.size() == 1 and contacts[0].actor == &"pet"
			and absf(contacts[0].point.distance_to(home) - Life.BALL_RADIUS) < 0.02, "F02 one actual collision on the ball surface")
	var moving_frames := 0
	for i in 110:
		await physics_frame
		if life.ball.position != home:
			moving_frames += 1
			check(favo.dry(life.ball.position, Life.BALL_RADIUS) and life.ball.position.length() < Life.BALL_LIMIT + 0.03,
					"F02 complete roll stays on dry ground")
	check(moving_frames > 0 and life.ball.position.distance_to(home) < 0.9 and life.ball_motion.is_zero_approx(),
			"F02 contact rolls a limited distance and settles")
	check(not life.request("ball", favo) and life.request_badge.form == "waiting", "F05 cooldown prevents replay after completion")
	print("Ball fixture: contact=", contacts, " start=", home, " settled=", life.ball.position)

	await position_pair(Vector3(-2.2, 0, 2.26), Actor.flat(home) - Vector3.BACK * 1.7)
	var barrier := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.95
	shape.shape = sphere
	barrier.add_child(shape)
	barrier.position = life.ball.position
	current_scene.add_child(barrier)
	life.environment_retry.clear()
	for i in 3:
		await physics_frame
	check(not life.request("ball", favo) and life.request_badge.form == "blocked", "F05/F07 unsafe ball approach is refused")
	barrier.queue_free()
	life.ball.position = Vector3(0, home.y, Life.BALL_LIMIT - 0.005)
	await position_pair(Vector3(-2.2, 0, 2.26), Vector3(0, 0, 4.1))
	var marker := events.size()
	check(life.request("ball", favo), "F02 actor may try a contact near the rolling limit")
	check(await await_result("ball", "cancelled", marker, 180, &"pet", "player", "blocked")
			and is_equal_approx(life.ball.position.z, Life.BALL_LIMIT - 0.005) and contacts.size() == 1,
			"F02 outward contact at the boundary cannot roll off the legal area")

	await position_pair(Vector3(-2.15, 0, 2.25), Vector3(0.2, 0, 1.9))
	var bank_start := life.puddle.global_transform
	var ball_start := life.ball.global_transform
	root.get_camera_3d().orbit(Vector2(145.0, 65.0))
	marker = events.size()
	await click(life.puddle, 0.17)
	for i in 3:
		await physics_frame
	check(acacia.activity == "puddle" and not life.request("company", favo), "F07 Company cannot interrupt a reserved visit")
	favo.start_individual("explore", Vector3(1.0, 0, 1.9), 0.0, "autonomous")
	check(await await_result("puddle", "completed", marker, 350, &"princess", "player", "observed_dry_bank"),
			"F03/F05 puddle click is accepted and completes an investigation")
	check(await await_result("explore", "completed", marker, 30, &"pet", "autonomous"),
			"F04 Favo can complete a separate activity while Acacia investigates")
	check(acacia.dry(acacia.position, acacia.body.radius) and acacia.route_to(life.puddle.position).is_empty(),
			"F06/F07 investigation ends on the dry side of the bank")
	check(life.puddle.global_transform == bank_start and life.ball.global_transform == ball_start
			and contacts.size() == 1, "F06 dry investigation has no physical effect")
	check(not life.request("puddle", acacia) and life.request_badge.form == "waiting", "F05 pond repeat is refused")
	print("Puddle fixture: dry investigation at ", acacia.position, " rendered water is static")

func p21() -> void:
	var model := Emotion.new(&"princess")
	var event := {"serial": 1, "actor": &"princess", "id": "ball",
			"outcome": "completed", "cause": "ball_contact"}
	model.record(event)
	var first := model.snapshot()
	check(first.emotion == "Alegria" and is_equal_approx(first.intensity, 0.55), "P2.1 contact emotion starts at 55%")
	model.record(event)
	check(model.snapshot() == first, "P2.1 exact replay is ignored")
	event["serial"] = 2
	event["actor"] = &"pet"
	model.record(event)
	event["actor"] = &"princess"
	event["outcome"] = "cancelled"
	model.record(event)
	event["outcome"] = "refused"
	model.record(event)
	event["outcome"] = "completed"
	event["cause"] = "nearby"
	model.record(event)
	check(model.snapshot() == first, "P2.1 other actor, cancelled, refused and wrong cause are ignored")
	event["cause"] = "ball_contact"
	model.record(event)
	check(model.snapshot().intensity == 1.0, "P2.1 intensity caps at 100%")
	model.advance(3.0)
	event["serial"] = 1
	model.record(event)
	check(is_equal_approx(model.snapshot().intensity, 0.85), "P2.1 delayed replay is ignored during decay")
	model.advance(20.0)
	model.record(event)
	check(model.snapshot().emotion == "Neutra" and model.snapshot().intensity == 0.0
			and model.snapshot().event.serial == 2, "P2.1 returns to neutral, keeping only the last cause")

	await position_pair(Vector3(-1.1, 0, 0.8), Vector3(0.75, 0, 0.8))
	var diagnostic_key := InputEventKey.new()
	diagnostic_key.physical_keycode = KEY_F3
	diagnostic_key.pressed = true
	check(not life.emotion_diagnostic.visible, "P2.1 diagnostics start hidden")
	root.push_input(diagnostic_key)
	check(life.emotion_diagnostic.visible and "Acácia" in life.emotion_diagnostic.text
			and "Favo" in life.emotion_diagnostic.text, "P2.1 F3 opens the per-actor diagnostic")
	acacia.start_individual("rest", acacia.position, 0.2, "autonomous")
	check(life.emotions[&"princess"].snapshot().event.is_empty(), "P2.1 rest offer and start do not cause emotion")
	check(await await_result("rest", "completed", 0, 60, &"princess"), "P2.1 rest timer completes")
	acacia.remaining = INF
	for tick in 2:
		await physics_frame
	var before := life.emotions[&"princess"].snapshot()
	var diagnostic := life.emotion_diagnostic.text
	check("Tranquilidade" in diagnostic and "Descanso #%d" % before.event.serial in diagnostic
			and "Favo  ·  Neutra" in diagnostic, "P2.1 diagnostic shows the actual terminal ID and both actors")
	var clock := life.active_seconds
	paused = true
	for tick in 90:
		await physics_frame
	check(life.active_seconds == clock and life.emotions[&"princess"].snapshot() == before,
			"P2.1 pause freezes the clock and emotional decay")
	paused = false
	for tick in 60:
		await physics_frame
	var after := life.emotions[&"princess"].snapshot()
	check(is_equal_approx(life.active_seconds - clock, 1.0)
			and is_equal_approx(before.intensity - after.intensity, 0.05), "P2.1 decay consumes only active time")
	root.push_input(diagnostic_key)
	check(not life.emotion_diagnostic.visible, "P2.1 F3 closes the diagnostic")
	print("P2.1 deduplication, causes, intensity, F3 and active time verified. Rest before pause=", before,
			" after one active second=", after)

func p1_capture() -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "graphical renderer required")
		return
	print("Graphical autonomy without injected input or actor state. Display=", DisplayServer.get_name(),
			" adapter=", RenderingServer.get_video_adapter_name())
	var contacts := []
	life.ball_contact.connect(func(actor: StringName, point: Vector3) -> void:
		contacts.append({"actor": actor, "point": point, "start": life.ball.position, "time": life.active_seconds}))
	var ball_saved := false
	var puddle_saved := false
	for tick in 4500:
		await physics_frame
		if tick == 30:
			await save_view("01-natural-island.png")
			root.get_camera_3d().set_zoom_size(13.5)
		if not ball_saved and not contacts.is_empty() and life.ball.position.distance_to(contacts[0].start) > 0.14:
			ball_saved = true
			print("Natural ball roll: ", contacts[0], " new center=", life.ball.position)
			await save_view("02-natural-ball-roll.png")
		if not puddle_saved and (acacia.state == &"observe" or favo.state == &"observe"):
			puddle_saved = true
			var visitor := acacia if acacia.state == &"observe" else favo
			print("Natural dry-bank observation: ", visitor.actor_id, " position=", visitor.position, " time=", life.active_seconds)
			await save_view("03-natural-puddle-bank.png")
		if ball_saved and puddle_saved and events.any(func(event: Dictionary) -> bool:
				return event.id == "puddle" and event.outcome == "completed"):
			break
	check(ball_saved and puddle_saved, "natural graphical session captures both activities")
	print("Natural terminal events: ", events)

func capture() -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "graphical renderer required")
		return
	var camera := root.get_camera_3d()
	print("Graphical display=", DisplayServer.get_name(), " adapter=", RenderingServer.get_video_adapter_name())
	for i in 60:
		await physics_frame
	await save_view("01-ilha-principal.png")
	camera.set_zoom_size(11.0)
	camera.orbit(Vector2(-30.0, 27.0))
	for i in 45:
		await physics_frame
	await save_view("02-dupla-na-ilha.png")

func save_view(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(not frame.is_empty(), "actual rendered viewport")
	if not frame.is_empty():
		check(frame.save_png(fixture.path_join(filename)) == OK, "save " + filename)
		print(filename, " ", frame.get_size())


func relationship_writer() -> void:
	await writer()
	var bond := life.relationship
	check(bond.snapshot().pair == "acacia_favo" and bond.generation == 1, "exactly one persistent pair record")
	check(bond.familiaridade == 40 and bond.confianca == 25 and bond.afinidade == 18, "only actual completed Company reinforced the relationship")
	var actual: Dictionary = events.filter(func(e: Dictionary) -> bool: return e.id == "company" and e.outcome == "completed")[0]
	actual = actual.duplicate()
	actual["bond_run"] = bond.run_id
	var duplicate := actual.duplicate()
	duplicate.actor = &"pet" if actual.actor == &"princess" else &"princess"
	check(not bond.record_shared(duplicate, actual.actor), "duplicate rejected even with reversed actor order")
	var refusal := actual.duplicate()
	refusal.serial = 100
	refusal.outcome = "refused"
	check(not bond.record_shared(refusal, duplicate.actor), "refusal does not reinforce")
	refusal.outcome = "cancelled"
	check(not bond.record_shared(refusal, duplicate.actor), "cancellation does not reinforce")
	refusal.outcome = "completed"
	check(not bond.record_shared(refusal, &"player"), "player never enters the relationship")
	check(bond.affinity_bonus() > 0.0 and bond.affinity_bonus() < 0.01, "early growth gives a minor bonus only")
	var check_model := Life.Relationship.new("")
	for i in 1000:
		check_model.record_shared({"actor": &"princess", "id": "company", "outcome": "completed", "serial": i + 1, "bond_run": check_model.run_id}, &"pet")
	check(check_model.snapshot().afinidade == 1000 and is_equal_approx(check_model.affinity_bonus(), 0.06), "growth and preference capped even after 1000 episodes")
	await position_pair(Vector3(-1.1, 0, 0.8), Vector3(0.75, 0, 0.8))
	life.cooldown = 0
	acacia.brain.fatigue = 0.9
	check(life.offer("company", acacia, false).cause == "needs_rest", "rest gate wins with a persisted bond")
	life.decide(acacia)
	check(life.last_autonomous_decisions[&"princess"].action == "rest", "autonomy picks rest over the bond")
	print("P2.3 writer: ", bond.snapshot())

func relationship_reader() -> void:
	reader()
	var bond := life.relationship
	check(bond.can_write and bond.generation == 1 and bond.familiaridade == 40 and bond.confianca == 25 \
			and bond.afinidade == 18 and bond.last_serial == 0, "pair restored before first tick with fresh session serial")
	var invalid := bond.snapshot()
	invalid.version = 2
	check(not bond.valid_document({"pair_relationship": invalid}), "incompatible schema rejected")
	print("P2.3 reader: ", bond.snapshot())

