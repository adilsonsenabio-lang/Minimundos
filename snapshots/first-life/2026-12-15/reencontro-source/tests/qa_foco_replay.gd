extends "res://tests/first_life_integration.gd"
const Card := preload("res://prototype/minilife_ai/hybrid/diary/panel.gd")
var segments: Array[Dictionary] = []
var samples: Array[float] = []
var stage := ""
var previous := 0
var max_gap := 0.0
var unfocused_us := 0
var hidden_us := 0
var focus_changes := 0
var focus_last := false
var check_clock := 0
var card: Node
var replay: Dictionary
func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife") as Life
	if not life.isolated_profile():
		quit(2)
		return
	replay = JSON.parse_string(FileAccess.get_file_as_string("res://tests/qa_foco_respostas.json"))
	if not replay.has("acacia") or not replay.has("favo"):
		quit(2)
		return
	root.title = "MiniMundos - Teste de fluidez em foco"
	card = Card.mount(life)
	card.backend = 0
	card.refresh()
	var deadline := Time.get_ticks_msec()+16000
	while not root.has_focus() and Time.get_ticks_msec() < deadline:
		await process_frame
	if not root.has_focus() or not shown():
		print("QA_FOCUS_BLOCKED window_not_focused_or_visible")
		quit(4)
		return
	await create_timer(3.0).timeout
	RenderingServer.frame_post_draw.connect(sample_draw)
	print("QA_FOCUS_STARTED")
	var camera := root.get_camera_3d()
	var home_y := camera.rotation.y
	for mode: String in ["nativa","replay","replay","nativa"]:
		var start := Time.get_ticks_usec()
		var phy := Engine.get_physics_frames()
		stage = mode
		samples.clear()
		previous = 0
		max_gap = 0.0
		unfocused_us = 0
		hidden_us = 0
		focus_changes = 0
		focus_last = root.has_focus()
		check_clock = start
		var phase := -1
		while Time.get_ticks_usec()-start < 15000000:
			var now := Time.get_ticks_usec()
			var focused := root.has_focus()
			if not focused: unfocused_us += now - check_clock
			if not shown(): hidden_us += now - check_clock
			if focus_last != focused: focus_changes += 1
			focus_last = focused
			check_clock = now
			var sec := (now-start)/1000000.0
			camera.rotation.y = home_y + sin(sec * TAU/15.0)*0.16
			var pick := int(sec/5.0)%2
			if pick != phase:
				phase = pick
				card.chosen = pick
				card.refresh()
				var record: Dictionary = replay["acacia" if pick == 0 else "favo"]
				card.thought.text = record["both" if mode == "replay" else "native"]
			await process_frame
		stage = ""
		camera.rotation.y = home_y
		var stats := summarize()
		stats.merge({"mode":mode,"elapsed_ms":(Time.get_ticks_usec()-start)/1000.0,"unfocused_ms":unfocused_us/1000.0,"hidden_ms":hidden_us/1000.0,"focus_changes":focus_changes,"physics_frames":Engine.get_physics_frames()-phy})
		stats["valid"] = unfocused_us == 0 and hidden_us == 0 and focus_changes == 0 and samples.size() >= 300 and max_gap < 1000.0
		segments.append(stats)
		print("QA_FOCUS_SEGMENT ",JSON.stringify(stats))
		await create_timer(0.4).timeout
	print("QA_FOCUS_COMPLETE ",JSON.stringify(segments))
	quit(0 if segments.all(func(x):return x.valid) else 3)
func shown() -> bool:
	return root.visible and DisplayServer.window_get_mode(root.get_window_id()) != DisplayServer.WINDOW_MODE_MINIMIZED
func sample_draw() -> void:
	if stage.is_empty(): return
	var tick := Time.get_ticks_usec()
	if previous > 0:
		var dt := (tick-previous)/1000.0
		max_gap = maxf(max_gap,dt)
		samples.append(dt)
	previous = tick
func summarize() -> Dictionary:
	if samples.is_empty(): return {"count":0}
	var sorted := samples.duplicate()
	sorted.sort()
	return {"count":sorted.size(),"p50_ms":sorted[ceili(sorted.size()*0.5)-1],"p95_ms":sorted[ceili(sorted.size()*0.95)-1],"max_ms":max_gap,"over_33ms":sorted.filter(func(x):return x>33.333).size(),"over_50ms":sorted.filter(func(x):return x>50.0).size()}
