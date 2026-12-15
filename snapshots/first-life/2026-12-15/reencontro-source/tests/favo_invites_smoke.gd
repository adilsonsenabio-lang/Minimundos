extends SceneTree
var life: Node
var ring_end := ""
var decision := ""
var start := 0
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	var ui := life.get_node_or_null("AcaciaInvites")
	if ui == null or not life.isolated_profile():
		quit(3)
		return
	life.request_decided.connect(func(e: Dictionary):
		if e.get("id") == "ring" and e.get("requested_actor") == "pet":
			decision = str(e.get("decision","")) + "/" + str(e.get("cause","")))
	life.interaction_finished.connect(func(e: Dictionary):
		if e.get("id") == "ring" and e.get("origin") == "player" and e.get("actor") == &"pet":
			ring_end = str(e.get("outcome","")) + "/" + str(e.get("cause","")))
	start = Time.get_ticks_msec()
	while not ui.pet_offer and Time.get_ticks_msec() - start < 85000:
		if ui.open_now() and not ui.pet_offer:
			ui.decline_button.pressed.emit()
		await create_timer(0.12).timeout
	if not ui.pet_offer:
		print("FAVO_QA no_natural_opportunity")
		quit(5)
		return
	var action: String = life.last_autonomous_decisions[&"pet"].get("action","")
	var ms := Time.get_ticks_msec()-start
	var single: bool = not ui.card.visible and ui.pet_card.visible and not ui.propose(life.actors[0])
	var gesture_active: bool = is_instance_valid(ui.gesture)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("MM_ACACIA_QA_OUT")
	if out.is_absolute_path():
		root.get_texture().get_image().save_png(out.path_join("Convite-do-Favo.png"))
	ui.pet_accept.pressed.emit()
	var deadline := Time.get_ticks_msec() + 22000
	while ring_end.is_empty() and Time.get_ticks_msec() < deadline:
		await create_timer(0.1).timeout
	print("FAVO_QA natural_open_ms=",ms," action=",action," gesture=",gesture_active," single=",single," decision=",decision," ring_outcome=",ring_end," closed=",not ui.pet_offer)
	quit(0 if action == "ring" and single and gesture_active and decision.begins_with("accepted/") and ring_end.begins_with("completed/") and not ui.pet_offer else 6)
