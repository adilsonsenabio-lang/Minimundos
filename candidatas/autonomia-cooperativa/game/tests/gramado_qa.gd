extends SceneTree

var failures := 0
var path := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA_OUT")
func _initialize():
	run.call_deferred()

func check(pass_test: bool, key: String) -> void:
	print("PASS " if pass_test else "FAIL ",key)
	if not pass_test:
		failures += 1

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	check(img != null and img.save_png(path.path_join(name + ".png")) == OK, name)

func run() -> void:
	root.size = Vector2i(960,540)
	var scene: Node3D = load("res://world/island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var life = scene.get_node("MiniLife")
	if not life.isolated_profile():
		quit(3)
		return
	if "contador" in OS.get_cmdline_user_args():
		await measure_live(scene)
		return
	life.set_physics_process(false)
	for actor in life.actors:
		actor.remaining = INF
	for i in 12:
		await physics_frame
	var meadow = scene.get_node("FirstLifeMeadow")
	var day = scene.get_node("FirstLifeDaylight")
	var view = scene.get_node("Camera3D")
	day.preview(15.0)
	check(meadow.grass_count > 3500, "grama: %d tufos baixos" % meadow.grass_count)
	check(meadow.flowers_count >= 10 and meadow.plants.size() >= 6, "flores: %d; dentes-de-leao: %d" % [meadow.flowers_count,meadow.plants.size()])
	check(meadow.get_node("GramaBaixa").cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED and scene.get_node("Sun").shadow_enabled,"folhas participam da sombra solar")
	if meadow.plants.is_empty():
		quit(4)
		return
	view.focus = Vector3(-1.3,0.0,-2.5)
	view.set_zoom_size(6.7)
	view._update_pose()
	var plant: Dictionary = meadow.plants[0]
	var edge: Vector3 = plant.root
	var start := edge + Vector3(-0.95,0.025,0)
	var finish := edge + Vector3(1.25,0.025,0)
	for actor in life.actors:
		actor.position = Vector3(1.0,0.02,-6.0)
		actor.set_physics_process(false)
	for actor in life.actors:
		actor.position = start
		actor.set_physics_process(true)
		actor.state = &"idle"
		actor.remaining = INF
		for i in 12:
			await physics_frame
		var before: int = meadow.bursts
		await shot("flor-cheia-" + str(actor.name))
		actor.follow_route(PackedVector3Array([finish]))
		for i in 210:
			await physics_frame
			if meadow.bursts > before:
				break
		check(meadow.bursts == before+1 and meadow.seeds.size() == 12 and not plant.head.visible, "%s solta 12 sementes ao passar: p=%s, voando=%d, rajadas=%d" % [actor.name,actor.position,meadow.seeds.size(),meadow.bursts-before])
		actor.state = &"idle"
		actor.remaining = INF
		actor.set_physics_process(false)
		if not meadow.seeds.is_empty():
			var first: Vector3 = meadow.seeds[0].p
			for i in 52:
				await physics_frame
			if not meadow.seeds.is_empty():
				var second: Vector3 = meadow.seeds[0].p
				check(second.y > first.y and Vector2(second.x-first.x,second.z-first.z).dot(meadow.wind) > 0.05, "sementes sobem e seguem vento")
			await shot("sementes-" + str(actor.name))
		actor.position = Vector3(1.0,0.02,-6.0)
		for i in 1220:
			await physics_frame
		check(meadow.bursts == before+1 and plant.head.visible and meadow.seeds.is_empty(), "sementes expiram; flor rebrota sem disparo repetido")
	view.reset_view()
	var ui = life.acacia_invites
	ui.question.text = "Vamos brincar de bola de novo?"
	ui.accept_button.text = "Jogar bola"
	ui.card.show()
	ui.accept_button.grab_focus()
	await process_frame
	await process_frame
	check(ui.card.size.y <= 61 and ui.card.get_global_rect().end.x < 950 and ui.card.get_global_rect().position.x > 10,"cartao Acacia contido e compacto: %s" % ui.card.size)
	await shot("convite-acacia")
	ui.card.hide()
	ui.show_rematch("qa")
	ui.pet_card.show()
	ui.pet_accept.grab_focus()
	await process_frame
	await process_frame
	check(ui.pet_card.size.y <= 61 and ui.pet_card.get_global_rect().end.x < 950 and ui.pet_card.get_global_rect().position.x > 10,"cartao Favo contido e compacto: %s" % ui.pet_card.size)
	await shot("convite-favo")
	ui.pet_card.hide()
	life.open_invite("ball","Ball")
	await process_frame
	await process_frame
	check(life.invite_picker.visible and life.invite_picker.size.y <= 90 and life.invite_picker.get_global_rect().end.x < 950,"seletor do jogador contido e compacto: %s" % life.invite_picker.size)
	await shot("convite-jogador")
	life.close_invite()
	day.preview(17.0)
	await shot("gramado-sol-baixo")
	day.preview(12.0)
	await shot("gramado-meio-dia")
	scene.get_node("Sun").shadow_enabled = false
	await shot("gramado-sem-sombra-controle")
	scene.get_node("Sun").shadow_enabled = true
	var meter = scene.get_node("PerformanceOverlay")
	check(not meter.badge.visible, "FPS começa oculto")
	var f8 := InputEventKey.new()
	f8.physical_keycode = KEY_F8
	f8.pressed = true
	Input.parse_input_event(f8)
	await process_frame
	check(meter.badge.visible and meter.readout.text.begins_with("FPS: "), "F8 mostra o contador")
	await shot("contador-fps")
	Input.parse_input_event(f8)
	await process_frame
	check(not meter.badge.visible, "F8 esconde o contador")
	if DisplayServer.get_name() != "headless":
		await compare_render(scene, meadow, view)
	print("QA GRAMADO failures=",failures)
	quit(0 if failures == 0 else 2)

func measure_live(scene: Node) -> void:
	var meter = scene.get_node("PerformanceOverlay")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F8
	key.pressed = true
	Input.parse_input_event(key)
	var series := PackedInt32Array()
	for i in 7:
		await create_timer(1.0).timeout
		if i >= 2:
			series.append(Engine.get_frames_per_second())
	check(meter.badge.visible and meter.readout.text.begins_with("FPS: "), "contador atualiza no jogo")
	print("FPS amostras a cada segundo: ",series)
	await shot("contador-fps-janela")
	quit(0 if failures == 0 else 2)

func two_facet_mesh(meadow: Node) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	st.set_material(meadow.grass_material)
	for i in 5:
		var a := TAU*i/5.0
		var out := Vector3(cos(a),0,sin(a))
		var side := Vector3(-out.z,0,out.x)
		var foot := out*(0.025+0.009*i)
		var ridge := foot + out*0.043 + Vector3.UP*(0.075+0.007*i)
		var tip := foot + out*(0.10+0.014*i) + Vector3.UP*(0.126+0.01*i)
		meadow.add_blade(st,[foot-side*0.044,ridge,tip])
		meadow.add_blade(st,[ridge,foot+side*0.044,tip])
	st.generate_normals()
	return st.commit()

func compare_render(scene: Node, meadow: Node, view: Node) -> void:
	var sun := scene.get_node("Sun") as DirectionalLight3D
	sun.shadow_enabled = true
	scene.get_node("FirstLifeDaylight").preview(15.0)
	meadow.set_process(false)
	meadow.grass_material.set_shader_parameter("breeze",0.0)
	var instance := meadow.get_node("GramaBaixa") as MultiMeshInstance3D
	var multi := instance.multimesh
	var folded := multi.mesh
	var baseline := two_facet_mesh(meadow)
	var yaw: float = view.yaw
	var samples := {"2F":PackedFloat64Array(),"4F":PackedFloat64Array()}
	print("BENCH_AB renderer ",RenderingServer.get_video_adapter_name()," ",root.size,
		" instances ",multi.instance_count," triangles ",baseline.surface_get_array_len(0)/3*multi.instance_count,
		"/",folded.surface_get_array_len(0)/3*multi.instance_count)
	for variant: String in ["2F","4F","4F","2F"]:
		multi.mesh = baseline if variant == "2F" else folded
		for i in 120:
			view.yaw = yaw + 0.30 * sin(TAU*i/120.0)
			view._update_pose()
			await process_frame
			var before := Time.get_ticks_usec()
			RenderingServer.force_draw(true)
			if i >= 24:
				var block: PackedFloat64Array = samples[variant]
				block.append(float(Time.get_ticks_usec()-before)/1000.0)
				samples[variant] = block
	for key: String in samples:
		var sample: PackedFloat64Array = samples[key]
		sample.sort()
		print("BENCH_AB ",key," n=",sample.size()," p50_ms=",sample[ceili(0.50*sample.size())-1],
			" p95_ms=",sample[ceili(0.95*sample.size())-1])
	multi.mesh = folded
