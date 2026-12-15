extends SceneTree
var life: Node
var elapsed := 0
var native_decision := false
var contacted := false
var start := 0
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	if not life.isolated_profile():
		quit(3)
		return
	var ui := life.get_node_or_null("AcaciaInvites")
	if ui == null:
		quit(4)
		return
	life.request_decided.connect(func(e: Dictionary):
		if e.get("id") == "ball" and e.get("actor") == &"princess" and e.get("decision") == "accepted":
			native_decision = true)
	life.ball_contact.connect(func(actor: StringName, _pos: Vector3):
		if actor == &"princess" and native_decision:
			contacted = true)
	start = Time.get_ticks_msec()
	while not ui.open_now() and Time.get_ticks_msec() - start < 85000:
		await create_timer(0.15).timeout
	if not ui.open_now():
		print("INVITE_QA no_natural_opportunity")
		quit(5)
		return
	print("INVITE_QA natural_open ms=", Time.get_ticks_msec()-start, " native=", life.last_autonomous_decisions[&"princess"].get("action"))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("MM_ACACIA_QA_OUT")
	if out.is_absolute_path():
		root.get_texture().get_image().save_png(out.path_join("Convite-da-Acacia.png"))
	ui.accept_button.pressed.emit()
	var deadline := Time.get_ticks_msec() + 15000
	while not contacted and Time.get_ticks_msec() < deadline:
		await create_timer(0.1).timeout
	print("INVITE_QA accepted=",native_decision," ball_contact=",contacted," offer_closed=",not ui.open_now())
	quit(0 if native_decision and contacted and not ui.open_now() else 6)
