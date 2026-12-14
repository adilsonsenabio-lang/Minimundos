extends SceneTree

const Life := preload("res://world/first_life_runtime.gd")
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
	if args.size() != 1 or not args[0] in ["writer", "reader", "autonomy", "navigation", "capture"]:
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
	print(args[0], " ", "PASS" if failures == 0 else "FAIL", " events=", events.size())
	quit(0 if failures == 0 else 1)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func record_event(event: Dictionary) -> void:
	check(event.serial == events.size() + 1, "terminal sequence must be unique")
	events.append(event)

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

func click(node: Node3D, height: float) -> void:
	var point := root.get_camera_3d().unproject_position(node.global_position + Vector3.UP * height)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)

func writer() -> void:
	check(life.session.source == "novo" and life.source == "novo" and life.flower_source == "novo", "brand-new V1 profile")
	await position_pair(Vector3(-1.1, 0, 0.8), Vector3(0.75, 0, 0.8))
	click(acacia, 1.0)
	check(await await_result("company", "completed", 0), "click should complete company")
	check(life.session.duo.profiles.princess.weight > 0.5 and life.session.duo.profiles.pet.weight > 0.5, "both social memories reinforced")
	check(not acacia.partnered and not favo.partnered, "company releases both actors")

	await position_pair(Vector3(2.9, 0, -0.6), Vector3(-3.0, 0, 1.5))
	life.ring_cooldown = 0.0
	var marker := events.size()
	click(life.ring, 0.08)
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
	click(life.flowers, 0.32)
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
	check(life.active_seconds == 0.0 and life.result_serial == 0 and life.visit_serial == 0
			and life.flower_visit_serial == 0, "restoration before the first cycle")
	check(life.session.writable and life.writable and life.flower_writable, "all three locks reacquired")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture.path_join("before-exit.json")))
	check(saved is Dictionary and JSON.parse_string(JSON.stringify(snapshot(), "", true, true)).recursive_equal(saved, 12), "three V1 contracts, waits, weights and sequences restored")
	print("Restored before first tick: ", JSON.stringify(snapshot()))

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
	click(life.flowers, 0.32)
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
	click(life.get_node("RestPick"), 0.0)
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
	click(life.get_node("ExplorePick"), 0.12)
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
