extends "res://tests/p05_receptivity.gd"

# Run with the inherited capture mode. Headless checks signals without reading a framebuffer.
func capture() -> void:
	verify_mapping()
	root.get_camera_3d().set_zoom_size(13.0)
	var first: Actor = life.actors[0]
	var second: Actor = life.actors[1]
	life.cooldown = 0.0

	await set_pair(Vector3(-3.5, 0.0, 1.4), Vector3(3.5, 0.0, 1.4))
	check(life.terminal_feedback("refused", "prefere explorar", "")[0] == "distance",
			"Combined Company refusal with separated actors")
	await click_signal(0, "refused", "out_of_reach", "distance")
	await set_pair(Vector3(-2.1, 0.0, 0.8), Vector3(1.7, 0.0, 0.8))
	second.company = 0.1
	check(life.terminal_feedback("refused", "prefere explorar", "")[0] == "disinterest",
			"Combined Company refusal with a nearby partner")
	await click_signal(0, "refused", "partner_interest", "disinterest")

	second.company = 0.85
	var barrier := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, 1.1, 1.0)
	collision.shape = box
	barrier.add_child(collision)
	barrier.position = Vector3(-0.75, 0.55, 0.8)
	current_scene.add_child(barrier)
	await physics_frame
	await physics_frame
	await click_signal(0, "refused", "no_safe_path", "blocked")
	barrier.queue_free()
	await physics_frame
	await physics_frame

	first.begin_rest()
	first.remaining = INF
	await click_signal(0, "refused", "resting", "resting")
	await set_pair(Vector3(-1.1, 0.0, 0.8), Vector3(0.75, 0.0, 0.8))
	var accepted := await click_signal(0, "accepted", "eligible", "accepted")
	await click_signal(0, "refused", "busy", "busy")
	first.blocked = true
	await physics_frame
	await physics_frame
	check(terminals.get(accepted.get("request_id"), {}).get("cause_code") == "blocked",
			"Company route failure emitted a blocked terminal")
	await click_signal(0, "refused", "activity_cooldown", "waiting")

	await set_pair(Vector3(-1.1, 0.0, 0.8), Vector3(0.75, 0.0, 0.8))
	life.cooldown = 0.0
	life.company_retry_at = -1.0
	accepted = await click_signal(0, "accepted", "eligible", "accepted", false)
	first.blocked = true
	await physics_frame
	await physics_frame
	check(terminals.get(accepted.get("request_id"), {}).get("cause_code") == "blocked"
			and life.request_badge.visible and life.request_badge.form == "blocked",
			"Blocked terminal replaces the accepted badge")
	await save_signal("blocked-terminal")

func set_pair(first: Vector3, second: Vector3) -> void:
	for actor: Actor in life.actors:
		actor.activity = ""
		actor.state = &"idle"
		actor.remaining = INF
		actor.velocity = Vector3.ZERO
		actor.company = 0.85
		actor.brain.fatigue = 0.12
	life.actors[0].position = first
	life.actors[1].position = second
	for tick in 3:
		await physics_frame

func click_signal(index: int, decision: String, cause: String, form: String, save := true) -> Dictionary:
	var before := decisions.size()
	click(index)
	for tick in 4:
		await physics_frame
	var event: Dictionary = decisions.back() if decisions.size() > before else {}
	check(event.get("source") == "raycast" and event.get("target") == TARGETS[index]
			and event.get("decision") == decision and event.get("cause") == cause,
			"Raycast decision for %s: %s" % [form, event])
	check(event.get("badge") == form and life.request_badge.form == form
			and life.request_badge.target == targets[index] and life.request_badge.visible,
			"Visible and anchored badge " + form)
	if decision == "accepted" and decisions.size() == before + 2:
		var pending := decisions[before]
		check(pending.decision == "pending" and pending.request_id == event.request_id
				and pending.badge.is_empty(), "Pending invite has no timer")
	elif decision == "accepted":
		check(false, "Expected pending before accepted")
	print("Raycast: ", TARGETS[index], " ", decision, " ", cause, " -> ", form)
	if save:
		await save_signal(form)
	return event

func save_signal(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Suppress the existing label in the fixture to check the silhouette in the actual game.
	var previous: Color = life.request_label.self_modulate
	life.request_label.self_modulate = Color(previous, 0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	life.request_label.self_modulate = previous
	check(not image.is_empty() and image.save_png(fixture.path_join(name + ".png")) == OK,
			"Windows viewport PNG " + name)

func verify_mapping() -> void:
	var expected := {
		"resting": ["resting", "needs_rest", "partner_rest", "trip_needs_rest"],
		"busy": ["busy", "shared_busy", "already_doing", "partner_busy"],
		"waiting": ["activity_cooldown", "visitor_cooldown"],
		"distance": ["out_of_reach", "trip_too_long"],
		"blocked": ["no_safe_path"],
		"disinterest": ["rest_not_needed", "exploration_interest", "company_interest", "partner_interest", "object_interest"],
	}
	var checked := {}
	for form: String in expected:
		for cause: String in expected[form]:
			check(life.badge_for(cause) == form, cause + " -> " + form)
			checked[cause] = true
	check(checked.size() == life.REFUSAL_TEXT.size() and checked.has_all(life.REFUSAL_TEXT.keys()),
			"Complete refusal coverage")
	for item: Array in [
		["completed", "completed", "", "accepted"],
		["cancelled", "caminho ocupado ou prazo esgotado", "blocked", "blocked"],
		["cancelled", "caminho ocupado ou prazo esgotado", "timeout", ""],
		["cancelled", "caminho ocupado", "", "blocked"],
		["cancelled", "blocked", "", "blocked"],
		["refused", "sem caminho seguro", "", "blocked"],
		["refused", "hora de descansar", "", "resting"],
		["cancelled", "pausa para descansar", "", "resting"],
		["cancelled", "cancelada pelo jogador", "", ""],
		["cancelled", "prazo esgotado", "", ""],
		["cancelled", "other_context", "", ""],
		["cancelled", "afastamento da margem", "", ""],
	]:
		check(life.terminal_feedback(item[0], item[1], item[2])[0] == item[3], str(item))
	life.request_badge.present("", life.actors[0], 1.0)
	life.request_badge.place_badge()
	check(not life.request_badge.visible, "Empty signal remains hidden after repositioning")
	print("Mappings: ", checked.size(), " refusal causes and 12 terminal cases plus both Company refusal contexts")
