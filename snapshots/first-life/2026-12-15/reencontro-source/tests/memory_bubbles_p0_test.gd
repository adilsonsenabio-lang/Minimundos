extends "res://tests/first_life_integration.gd"
func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	if not life.isolated_profile():
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	var view: CanvasLayer = life.get_node("MemoryBubblesP0")
	if OS.get_environment("MM_MEMORY_BUBBLES_P0") != "1":
		check(not life.interaction_finished.is_connected(view._terminal), "feature off is disconnected")
		quit(failures)
		return
	check(life.request_decided.is_connected(view._decision) and life.interaction_finished.is_connected(view._terminal), "wired to actual island signals")
	life.process_mode = Node.PROCESS_MODE_DISABLED
	var here := life.ball.position
	acacia.position = here + Vector3(-0.72, 0, 0)
	favo.position = here + Vector3(0.72, 0, 0)
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.make_current()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.5
	cam.global_position = here + Vector3(0.0, 3.25, 5.2)
	cam.look_at(here + Vector3.UP * 0.55)
	current_scene.get_node("Interface").hide()
	life.get_node("Status").hide()
	var outputs := OS.get_environment("MM_MEMORY_QA_OUTPUT")
	acacia.begin_rest()
	check(not life.request("ball", acacia) and view.rest_refusal > 0, "native rest refusal reaches visual listener")
	view._terminal({"actor": &"princess", "id": "ball", "origin": "player", "outcome": "cancelled", "serial": 1, "request_id": 2})
	check(view.previous_ball == 0 and view.last_memory.is_empty(), "cancellation neither seeds nor displays")
	life.result_serial = 1
	for step in 2:
		life.player_requests["ball/princess"] = {"request_id": 2 + step, "target": "princess"}
		life.publish("ball", acacia, "player", "completed", "contato", "ball_contact")
		if step == 0:
			check(view.previous_ball == 2 and view.last_memory.is_empty(), "first completion remembers verified sequence but has no prior bubble")
	check(view.last_memory == {"character": "princess", "kind": "speech", "prior": 2, "current": 3} and view.displayed is Label, "speech uses earlier same-actor evidence")
	check(view.displayed.text.contains("descansei"), "speech preserves recorded detail")
	life.process_mode = Node.PROCESS_MODE_INHERIT
	life.set_physics_process(false)
	await create_timer(1.05).timeout
	check(view.box.visible and view.box.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Acacia bubble appears without taking clicks")
	if not outputs.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(outputs.path_join("Acacia.png"))
	life.publish("ring", acacia, "autonomous", "completed", "concluido")
	life.publish("ring", favo, "player", "completed", "concluido")
	check(view.last_memory.character == "princess", "Acacia ring history does not leak to Favo")
	life.publish("ring", favo, "autonomous", "completed", "concluido")
	check(view.last_memory.character == "princess", "Favo autonomous event never pops up")
	life.publish("ring", favo, "player", "completed", "concluido")
	check(view.last_memory == {"character": "pet", "kind": "thought", "prior": 6, "current": 7}, "Favo recalls own same-activity episode")
	check(view.displayed is TextureRect and not view.displayed is Label, "Favo does not speak")
	await create_timer(1.05).timeout
	check(view.box.visible, "Favo thought appears in world view")
	if not outputs.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(outputs.path_join("Favo.png"))
	await create_timer(4.25).timeout
	check(not is_instance_valid(view.box), "memory expires without diary or input")
	print("MEMORY_BUBBLES_P0 ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(failures)
