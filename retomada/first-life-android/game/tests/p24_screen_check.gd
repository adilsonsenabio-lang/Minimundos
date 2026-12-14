extends "res://tests/first_life_integration.gd"

func key(physical: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical
		event.pressed = down
		root.push_input(event, true)

func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var frame_image := root.get_texture().get_image()
	check(not frame_image.is_empty() and frame_image.save_png(fixture.path_join(name + ".png")) == OK, "capture " + name)

func run() -> void:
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
	var mode := OS.get_cmdline_user_args()[0]
	if mode == "first":
		check(life.relationship.generation == 0, "brand-new bond")
		key(KEY_F3)
		check(life.emotion_diagnostic.visible, "F3 opens from keyboard")
		check(life.emotion_diagnostic.text.contains("Familiaridade 0.0%"), "F3 zero")
		await shot("01-antes")
		await relationship_writer()
		check(life.emotion_diagnostic.text.contains("Familiaridade 4.0%"), "F3 updates after completed Company")
		await shot("02-concluido")
		var finished: Dictionary = events.filter(func(event: Dictionary) -> bool: return event.id == "company" and event.outcome == "completed")[0].duplicate()
		finished["bond_run"] = life.relationship.run_id
		var queued := FileAccess.open(fixture.path_join("old-terminal.json"), FileAccess.WRITE)
		queued.store_string(JSON.stringify(finished))
		queued.close()
	elif mode == "reopen":
		relationship_reader()
		key(KEY_F3)
		var line := life.emotion_diagnostic.text
		check(line.contains("EMOÇÕES") and line.contains("VÍNCULO DA DUPLA") and line.contains("Familiaridade 4.0%") and line.contains("Confiança 2.5%") and line.contains("Afinidade 1.8%"), "all F3 values restored")
		await shot("03-reaberto")
		key(KEY_F3)
		check(not life.emotion_diagnostic.visible, "F3 closes from keyboard")
		await shot("04-fechado")
		paused = false
		await position_pair(Vector3(-1.1, 0, 0.8), Vector3(0.75, 0, 0.8))
		var bond := life.relationship.snapshot()
		var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fixture.path_join("old-terminal.json")))
		old.serial = int(old.serial)
		var relationship_file := life.relationship.path
		var disk_hash := FileAccess.get_sha256(relationship_file)
		check(old.bond_run != life.relationship.run_id, "restart creates a new run identity")
		check(not life.accept_relationship_terminal(old, &"pet") and life.relationship.snapshot() == bond and FileAccess.get_sha256(relationship_file) == disk_hash, "old event rejected without changing RAM or disk")
		var unsigned := old.duplicate()
		unsigned.erase("bond_run")
		check(not life.accept_relationship_terminal(unsigned, &"pet"), "terminal without provenance rejected")
		acacia.state = &"rest"
		acacia.activity = "rest"
		var feedback: Array[Dictionary] = []
		life.request_decided.connect(func(event: Dictionary) -> void: feedback.append(event))
		check(not life.request("company", acacia) and not feedback.is_empty() and feedback.back().decision == "refused", "resting actor refused")
		check(life.phase == &"livre" and life.relationship.snapshot() == bond, "no transfer or reinforcement")
		acacia.activity = ""
		await position_pair(Vector3(-1.1, 0, 0.8), Vector3(0.75, 0, 0.8))
		life.cooldown = 0.0
		await click(acacia, 1.0)
		for i in 12:
			await physics_frame
			if life.phase != &"livre" and life.phase != &"convite":
				break
		check(life.phase in [&"aproximação", &"passeio", &"companhia"], "valid accepted interaction before cancellation")
		var mark := events.size()
		key(KEY_ESCAPE)
		check(await await_result("company", "cancelled", mark, 15), "Escape really cancels Company")
		check(life.relationship.snapshot() == bond, "cancel does not reinforce")
		await position_pair(Vector3(-1.1, 0, 0.8), Vector3(0.75, 0, 0.8))
		life.cooldown = 0.0
		var later := events.size()
		await click(acacia, 1.0)
		check(await await_result("company", "completed", later), "a new real walk still completes")
		check(life.relationship.generation == int(bond.generation) + 1 and life.relationship.afinidade == 36, "new run can persist a real new walk")
		print("P24_REPLAY PASS old discarded; new persisted, generation=", life.relationship.generation)
		print("F3 reopen: ", line)
	else:
		quit(2)
		return
	print("P23_SCREEN ", mode, " ", "PASS" if failures == 0 else "FAIL", " size=", root.get_visible_rect().size)
	quit(0 if failures == 0 else 1)
