extends "res://tests/first_life_integration.gd"

const Card := preload("res://prototype/minilife_ai/hybrid/diary/panel.gd")

func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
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
	var card := Card.mount(life) as Card
	check(not card.request_reflection() and card.records.is_empty(), "No initial consultation")
	await invite_ui()
	check(card.records.has(&"pet") and card.records[&"pet"].id == "ball" and not card.records.has(&"princess"), "Favo completed ball through real click; Acácia's refused offer is not a memory")
	card.choose(1)
	var serial := life.result_serial
	card.set_reflection(false)
	check(not card.request_reflection() and not card.thought.visible and card.body.text.contains("bola"), "Native-only shows just the event")
	card.set_reflection(true)
	check(card.request_reflection() and not card.request_reflection(), "Only one asynchronous request")
	card.choose(0)
	await create_timer(0.34).timeout
	check(not card.responses.has(&"pet") and not card.responses.has(&"princess"), "Actor switch cancels a late reply")
	card.choose(1)
	check(card.request_reflection(), "Can request after cancellation")
	await create_timer(0.34).timeout
	check(card.thought.text.contains("Favo") and card.thought.text.contains("bola") and life.result_serial == serial, "Only the recorded experience is reflected; no action was dispatched")
	card.set_reflection(false)
	check(not card.thought.visible and card.body.text.contains("bola"), "Switch back hides reflection without losing native experience")
	if DisplayServer.get_name() != "headless" and failures == 0:
		card.set_reflection(true)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		check(img.save_png(fixture.path_join("caderno-validacao.png")) == OK, "Capture the real Godot window")
	print("MINILIFE_DIARY ", "PASS" if failures == 0 else "FAIL", " events=", events.size(), " failures=", failures)
	quit(0 if failures == 0 else 1)

