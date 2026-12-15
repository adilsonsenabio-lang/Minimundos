extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func snap(tag: String) -> bool:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	return img != null and img.get_size() == Vector2i(960, 540) and img.save_png(OS.get_environment("MM_MIRANTE_VISUAL_OUT").path_join(tag + ".png")) == OK

func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	var life = current_scene.get_node("MiniLife")
	var m = current_scene.get_node("MiranteVivo")
	var a = life.actors[0]
	var f = life.actors[1]
	a.global_position = m.lookout.global_position
	f.global_position = a.global_position + Vector3(-1.2, 0, 0.6)
	a.remaining = 15.0
	f.remaining = 15.0
	f.state = &"idle"
	await process_frame
	var body: Vector3 = f.global_position
	var base: float = m.favo_visual.rotation.x
	m.set_process(false)
	life.publish("puddle", a, "player", "completed", "observed_dry_bank")
	life.publish("explore", a, "player", "completed", "reached")
	var ok: bool = m.bubble.visible and m.gesture_left > 0.0
	var peak1 := 0.0
	var peak2 := 0.0
	for i in range(24):
		if i > 0:
			m._process(0.05)
		ok = (await snap("Favo-%02d" % i)) and ok
		var offset: float = m.favo_visual.rotation.x - base
		if i == 6:
			peak1 = offset
		if i == 9:
			peak2 = offset
		ok = ok and f.global_position.distance_to(body) < 0.001 and f.state == &"idle" and f.activity.is_empty()
	ok = ok and peak1 > 0.39 and is_equal_approx(peak1, peak2) and is_equal_approx(float(m.favo_visual.rotation.x), base)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	ok = ok and not m.bubble.visible
	print("MIRANTE_FAVO_R1=",ok," peak_a=",peak1," peak_b=",peak2," root_stable=",f.global_position.distance_to(body) < 0.001," esc_closed=",not m.bubble.visible)
	quit(0 if ok else 1)

