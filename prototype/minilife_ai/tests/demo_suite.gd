extends SceneTree

const Garden := preload("res://demo/garden.gd")
const Scene := preload("res://demo/garden.tscn")
const Model := preload("res://ai/garden_model.gd")

var failures := 0
var checks := 0


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FALHOU: ", message)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	if DisplayServer.get_name() == "headless":
		# O servidor de vídeo dummy não fornece o tamanho de uma janela desktop.
		root.content_scale_size = Vector2i(1100, 680)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var garden: Garden = Scene.instantiate()
	var folder := ProjectSettings.globalize_path("user://demo_test_%d" % OS.get_process_id())
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Falha ao criar o diretório temporário desta execução.")
		garden.free()
		quit(1)
		return
	garden.save_path = folder.path_join("synthetic.json")
	root.add_child(garden)
	await process_frame
	await process_frame
	expect(garden.view.camera.current and garden.view.stations.size() == 4, "cena 3D e câmera")
	if DisplayServer.get_name() == "headless":
		for dimensions: Vector2i in [Vector2i(740, 360), Vector2i(390, 844), Vector2i(320, 640)]:
			root.content_scale_size = dimensions
			garden.size = Vector2(dimensions)
			await process_frame
			await process_frame
			var bounds := Rect2(Vector2.ZERO, Vector2(dimensions))
			expect(garden.split.vertical == (dimensions.x < dimensions.y), "orientação sintética %s" % dimensions)
			expect(bounds.grow(1).encloses(garden.sidebar.get_rect()) and
				bounds.grow(1).encloses(garden.viewport_box.get_rect()), "painéis dentro da área %s" % dimensions)
			expect(not garden.sidebar.get_rect().intersects(garden.viewport_box.get_rect()) and
				garden.viewport_box.size.y >= 100, "jardim sem sobreposição %s" % dimensions)
		root.content_scale_size = Vector2i(1100, 680)
		garden.size = Vector2(1100, 680)
		await process_frame
		await process_frame
	expect(garden.buttons.flores.custom_minimum_size.y >= 48, "altura do alvo de toque")
	var point := garden.view.camera.unproject_position(garden.view.stations.bola.position + Vector3.UP * 0.5)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = garden.viewport_box.get_global_transform_with_canvas() * point
	var touch := InputEventScreenTouch.new()
	touch.position = click.position
	touch.pressed = true
	root.push_input(touch, true)
	click.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(click, true)
	expect(garden.model.executor.active != null and garden.model.executor.active.id == "bola" and garden.model.invitation_id == 1,
		"clique espacial (jardim %s, ponto %s, alvo %s)" % [garden.viewport_box.size, point, garden.view.pick(point)])
	garden.buttons.flores.pressed.emit()
	expect(garden.model.executor.active.id == "flores" and garden.model.preferences.weights.explorar > 0.5, "convite do painel")
	garden.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(garden.backgrounded and garden.saves.write_status() == "concluída", "pausa do app conclui gravação")
	garden.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	expect(not garden.backgrounded and not garden.model.paused, "retomada preserva estado manual")
	garden.pause_button.pressed.emit()
	expect(garden.model.paused and garden.buttons.bola.disabled, "controle de pausa")
	garden.pause_button.pressed.emit()
	garden.block_button.pressed.emit()
	expect(garden.buttons.borboleta.disabled and not garden.model.invite("borboleta"), "rota bloqueada")
	garden.block_button.pressed.emit()
	garden.reset_button.pressed.emit()
	expect(garden.model.preferences.weights == Model.NEUTRAL, "reset pelo painel")
	garden.profile_picker.select(2)
	garden.profile_picker.item_selected.emit(2)
	expect(garden.model.profile == "Tranquila", "personalidade pelo painel")
	garden.tabs.current_tab = 1
	expect(garden.diagnostic.is_visible_in_tree() and garden.diagnostic.text.contains("Necessidade")
		and garden.diagnostic.text.contains("Save aberto de · novo")
		and garden.diagnostic.text.contains("Última gravação · "), "diagnóstico")
	garden.tabs.current_tab = 0
	if DisplayServer.get_name() != "headless":
		var original_size := root.size
		root.size = Vector2i(560, 720)
		await process_frame
		await process_frame
		expect(garden.split.vertical and garden.viewport_box.size.y > 100, "janela estreita com controles abaixo do jardim")
		root.size = original_size
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--capture="):
				expect(root.get_texture().get_image().save_png(arg.trim_prefix("--capture=")) == OK, "captura desktop")
			if arg == "--benchmark":
				await frame_benchmark(garden)
	garden.free()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("DEMO verificações=%d falhas=%d" % [checks, failures])
	quit(1 if failures else 0)


func percentiles(data: Array[float]) -> Array:
	data.sort()
	var result := []
	for q: float in [0.50, 0.95, 0.99]:
		result.append(snappedf(data[ceili(data.size() * q) - 1], 0.001))
	return result


func frame_benchmark(garden: Garden) -> void:
	print("DESKTOP cpu=", OS.get_processor_name(), " gpu=", RenderingServer.get_video_adapter_name(),
		" renderer=", RenderingServer.get_current_rendering_method(), " viewport=", root.size, " atores=1")
	# O passo fixo desacopla a carga sintética do ritmo de renderização.
	garden.set_physics_process(false)
	for adaptive: bool in [false, true]:
		garden.model = Model.new(41)
		garden.model.adaptive = adaptive
		garden.model.state_changed.connect(garden.saves.queue_state.bind(garden.model))
		var intervals: Array[float] = []
		var memory_mib: Array[float] = []
		var last := Time.get_ticks_usec()
		for frame in 360:
			if frame % 75 == 0:
				garden.model.invite(["bola", "flores", "sombra"][floori(frame / 75.0) % 3])
			garden.model.step(1.0 / 60.0)
			garden.view.update_pose(garden.model, 1.0 / 60.0)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if frame >= 60:
				intervals.append((now - last) / 1000.0)
				memory_mib.append(OS.get_static_memory_usage() / 1048576.0)
			last = now
		var times: Array[float] = []
		for sample in 10000:
			var start := Time.get_ticks_usec()
			garden.model.scorer.choose(garden.model.snapshot(), garden.model.actions, garden.model.memory,
				garden.model.preferences.weights if adaptive else {})
			times.append(float(Time.get_ticks_usec() - start))
		print("BENCH adaptativo=", adaptive, " decisão_us=", percentiles(times), " quadro_ms=", percentiles(intervals),
			" memória_estática_MiB=", percentiles(memory_mib))
		expect(intervals.size() == 300 and times.size() == 10000, "amostras de desempenho")
