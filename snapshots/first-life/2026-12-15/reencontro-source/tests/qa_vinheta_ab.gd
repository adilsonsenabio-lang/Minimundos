extends "res://tests/first_life_integration.gd"
var speech: Label
var speech_box: PanelContainer
var thought: PanelContainer
var title_label: Label
func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife") as Life
	if not life.isolated_profile():
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	current_scene.get_node("Interface").visible = false
	life.get_node("Status").visible = false
	var old := root.get_camera_3d()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.make_current()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var ring := life.get_node("Ring") as Node3D
	cam.size = 1.9
	cam.global_position = ring.global_position + Vector3(1.75,2.0,2.6)
	cam.look_at(ring.global_position + Vector3.UP*0.18)
	var backdrop := ring.global_position
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var tile := root.get_texture().get_image()
	var w := tile.get_width()
	var h := tile.get_height()
	tile = tile.get_region(Rect2i(w/2-105,h/2-68,210,136))
	var icon := ImageTexture.create_from_image(tile)
	var home := life.ball.position
	var mid := Vector3(home.x,home.y,home.z)
	life.process_mode = Node.PROCESS_MODE_DISABLED
	acacia.position = mid + Vector3(-0.83,0,0.05)
	favo.position = mid + Vector3(0.88,0,0.1)
	acacia.visual.play(&"idle")
	favo.visual.play(&"idle")
	cam.size = 4.2
	cam.global_position = mid + Vector3(0.0,3.25,5.2)
	cam.look_at(mid + Vector3.UP*0.55)
	var overlay := CanvasLayer.new()
	overlay.layer = 90
	current_scene.add_child(overlay)
	title_label = Label.new()
	title_label.position = Vector2(32,20)
	title_label.add_theme_font_size_override("font_size",23)
	title_label.add_theme_color_override("font_outline_color",Color("#1d3440"))
	title_label.add_theme_constant_override("outline_size",7)
	overlay.add_child(title_label)
	speech_box = _box(overlay,Vector2(0,0),Vector2(242,66),Color("#fff7df"),16)
	speech = Label.new()
	speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speech.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.add_theme_font_size_override("font_size",20)
	speech.add_theme_color_override("font_color",Color("#283649"))
	speech_box.add_child(speech)
	var ap := cam.unproject_position(acacia.global_position+Vector3.UP*1.15)
	var fp := cam.unproject_position(favo.global_position+Vector3.UP*0.63)
	speech_box.position = Vector2(clampf(ap.x-121,18,440-5),maxf(52,ap.y-153))
	var pointer := ColorRect.new()
	pointer.color=Color("#fff7df")
	pointer.position=speech_box.position+Vector2(113,57)
	pointer.size=Vector2(15,15)
	pointer.rotation=PI/4
	pointer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(pointer)
	
	thought = _box(overlay,Vector2(clampf(fp.x-72,24,540),maxf(58,fp.y-162)),Vector2(144,93),Color("#fff7df"),32)
	var preview := TextureRect.new()
	preview.texture = icon
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thought.add_child(preview)
	var bead := _box(overlay,thought.position+Vector2(65,94),Vector2(13,13),Color("#fff7df"),10)
	var bead2 := _box(overlay,thought.position+Vector2(58,110),Vector2(8,8),Color("#fff7df"),8)
	var out := OS.get_environment("MM_VIGNETTE_OUTPUT")
	for variant in ["A","B"]:
		title_label.text = "Cena " + variant
		speech.text = "Bora brincar?" if variant == "A" else "Da outra vez, descansei antes de brincar."
		speech_box.hide()
		pointer.hide()
		thought.hide()
		bead.hide()
		bead2.hide()
		for i in 90:
			if i == 14:
				speech_box.show()
				pointer.show()
			if i == 24 and variant == "B":
				thought.show()
				bead.show()
				bead2.show()
			if i == 45:
				var still := root.get_texture().get_image()
				still.save_png(out.path_join(variant+".png"))
				print("QA_VIGNETTE ",variant," anchors=",ap, " / ",fp," tile=",backdrop)
			await RenderingServer.frame_post_draw
	print("QA_VIGNETTE_DONE")
	quit()

func _box(layer: CanvasLayer, at: Vector2, area: Vector2, fill: Color, radius: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color=fill
	skin.set_corner_radius_all(radius)
	skin.content_margin_left=10
	skin.content_margin_right=10
	skin.content_margin_top=5
	skin.content_margin_bottom=5
	skin.shadow_color=Color(0.12,0.18,0.23,0.27)
	skin.shadow_size=4
	panel.add_theme_stylebox_override("panel",skin)
	layer.add_child(panel)
	panel.position=at
	panel.custom_minimum_size=area
	panel.size=area
	return panel
