extends "res://tests/descobertas_qa.gd"

var hints: Life.InteractionHints
var decisions: Array[Dictionary] = []

# A hidden Windows QA window may stop presenting after a resize. Render
# the requested frame explicitly so the simulation cannot outrun the shot.
func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var folder := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA_OUT")
	await process_frame
	RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	check(folder.is_absolute_path() and frame != null and not frame.is_empty()
			and frame.get_size() == root.size and frame.save_png(folder.path_join(label + ".png")) == OK,
			"captura " + label)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("QA_P5 ", "PASS " if condition else "FAIL ", message)

func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	root.size = Vector2i(960, 540)
	print("QA_P5 ", OS.get_name(), " ", DisplayServer.get_name(), " ", Engine.get_version_info().string)
	hints = life.hints
	await settle()
	print("QA_P5 janela=", root.size, " viewport=", root.get_visible_rect())
	check(root.size == Vector2i(960, 540) and root.get_visible_rect().size == Vector2(960, 540) and hints.marks.size() == 8, "960×540 e oito alvos no registro")
	await capture("ilha-960")
	await geometry()
	await meeting()
	await direct()
	for key in ["flowers", "puddle", "rest", "explore", "ball", "ring"]:
		await object_case(key)
	await invitation_cases()
	print("QA_P5 fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func setup() -> void:
	await fresh()
	hints = life.hints
	decisions.clear()
	life.request_decided.connect(func(t: Dictionary): decisions.append(t))
	await freeze_actors()
	life.flower_cooldown = 0
	await settle()

func settle() -> void:
	await physics_frame
	await physics_frame
	await process_frame

func move_pointer(point: Vector2, mask := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = mask
	root.push_input(event, true)
	await settle()

func aim(key: String) -> Vector2:
	return view.unproject_position(hints.centre(key))

func escape() -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = KEY_ESCAPE
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await settle()

func geometry() -> void:
	print("QA_P5 legenda ", mirante.morning_hint.text.replace("\n", " / "))
	check(root.get_visible_rect().encloses(mirante.morning_hint.get_global_rect()), "ajuda cabe em 960×540")
	var ink := hints.INK.srgb_to_linear().get_luminance()
	var paper := hints.PAPER.srgb_to_linear().get_luminance()
	check((paper + 0.05) / (ink + 0.05) > 7 and hints.marks.ball.get_theme_constant("outline_size") >= 4, "contraste nominal texto e contorno sem avaliar pixels")
	for key: String in life.targets:
		print("QA_P5 alvo ", key, " ponto=", aim(key), " raio=", hints.key_at(aim(key)), " marca=", hints.marks[key].visible)
		check(hints.seen(key) and hints.marks[key].mouse_filter == Control.MOUSE_FILTER_IGNORE, "sinal inicial sem captura " + key)
	await setup()
	life.ball.position = Vector3(0, -1.5, 0)
	await move_pointer(aim("ball"))
	await push_click(aim("ball"))
	await settle()
	check(life.collider_at(aim("ball")) == terrain.get_node("TerrainBody") and hints.hover == "" and not hints.marks.ball.visible and not life.invite_picker.visible, "terreno oculta bola de ensaio e bloqueia clique")
	await setup()
	for key in ["ball", "ring"]:
		var prop: Node3D = life.ball if key == "ball" else life.ring
		var origin := prop.position
		var point := aim(key)
		var down := InputEventMouseButton.new()
		down.position = point
		down.button_index = MOUSE_BUTTON_LEFT
		down.button_mask = MOUSE_BUTTON_MASK_LEFT
		down.pressed = true
		root.push_input(down, true)
		await move_pointer(point + Vector2(33, 0), MOUSE_BUTTON_MASK_LEFT)
		var up := down.duplicate() as InputEventMouseButton
		up.button_mask = 0
		up.pressed = false
		root.push_input(up, true)
		await settle()
		check(prop.position == origin and not life.invite_picker.visible, "arrastar e voltar não move nem seleciona " + key)
	for path in ["FirstLife/LakeAndFalls", "FirstLife/BlossomTree", "FirstLife/Bank1"]:
		var decor: Node3D = current_scene.get_node(path)
		var point := view.unproject_position(decor.global_position + Vector3.UP * 0.6)
		await move_pointer(point)
		await push_click(point)
		await settle()
		check(hints.hover.is_empty() and life.pending_object.is_empty() and decisions.back().decision == "ignored",
				"decoração sem foco ou ação " + path)
	await push_click(aim("ball"))
	await settle()
	check(life.pending_object == "ball" and hints.hover == "" and not hints.marks.ball.visible, "modal toma o foco")
	await escape()
	check(not life.invite_picker.visible, "Esc fecha seletor")
	var initial := view.size
	for i in 6:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		root.push_input(wheel, true)
	drag(MOUSE_BUTTON_MASK_RIGHT, Vector2(115, 85))
	await settle()
	await move_pointer(aim("ring"))
	check(view.size < initial and view.yaw != view.initial_yaw and hints.hover == "ring", "zoom e rotação mantêm foco na argola")
	await capture("giro")
	drag(MOUSE_BUTTON_MASK_MIDDLE, Vector2(0, 550))
	await settle()
	var outside := 0
	for key: String in life.targets:
		if not root.get_visible_rect().has_point(aim(key)):
			outside += 1
			check(not hints.marks[key].visible, "sem marca fora do quadro " + key)
	check(outside > 0, "pan retirou alvos do quadro")
	await click(current_scene.get_node("Interface/ResetCamera"))
	await settle()
	check(is_equal_approx(view.size, initial) and not life.invite_picker.visible, "Recentralizar não vaza para o mundo")
	# Align two real colliders along the ray, with the ball behind Acácia.
	var ray := view.project_ray_normal(aim("ball"))
	acacia.position = life.ball.position - ray * 1.5 - Vector3.UP * acacia.body.height * 0.5
	await move_pointer(aim("ball"))
	check(hints.hover == "princess" and not hints.marks.ball.visible, "sobreposição dá foco só ao corpo da frente")
	await push_click(aim("ball"))
	await settle()
	check(not life.invite_picker.visible and decisions.back().target == "princess", "clique na sobreposição segue o mesmo raio")
	await setup()
	acacia.position = hints.centre("rest") - view.project_ray_normal(aim("rest")) * 1.45 - Vector3.UP * acacia.body.height * 0.5
	await move_pointer(aim("rest"))
	check(hints.hover == "princess" and not hints.marks.rest.visible, "tapete oculto por Acácia")
	await setup()
	# Probe the full orbit at low elevation, including the high part of the cascade.
	var occluded := false
	for step in 48:
		drag(MOUSE_BUTTON_MASK_RIGHT, Vector2(TAU / (48 * 0.007), -42))
		await settle()
		var hit = life.collider_at(aim("explore"))
		if hit is StaticBody3D and hit.collision_layer == hints.OCCLUDER and "LakeAndFalls" in str(hit.get_path()):
			await move_pointer(aim("explore"))
			await push_click(aim("explore"))
			await settle()
			occluded = life.pending_object == "explore" and mirante.solo.is_visible_in_tree()
			await capture("cascata")
			break
	check(occluded, "clique direto na cascata abre o mesmo Mirante")
	await escape()
	root.size = Vector2i(1280, 720)
	await settle()
	await click(current_scene.get_node("Interface/ResetCamera"))
	await move_pointer(aim("ball"))
	await push_click(aim("ball"))
	await settle()
	check(root.size == Vector2i(1280, 720) and life.pending_object == "ball", "1280×720 com clique no alvo após redimensionar")
	await capture("seletor-1280")
	await click(hints.choices.get_node("Cancel"))
	await settle()
	check(not life.invite_picker.visible and life.player_requests.is_empty(), "fechar sem convite")
	root.size = Vector2i(960, 540)
	await settle()

func direct() -> void:
	for key in ["princess", "pet"]:
		await setup()
		acacia.position = Vector3(-1.4, 0.02, 0.6)
		favo.position = Vector3(0.25, 0.02, 0.85)
		acacia.company = 0.7
		favo.company = 0.7
		life.cooldown = 0.0
		await move_pointer(aim(key))
		check(hints.hover == key and hints.caption.contains("companhia") and hints.available[key], "companhia em foco " + key)
		await push_click(aim(key))
		await settle()
		check(not decisions.is_empty() and decisions[0].target == key and decisions[0].id == "company" and not life.invite_picker.visible, "pedido direto " + key)
		var done := await until(func(): return terminals.any(func(t): return t.id == "company" and t.origin == "player"), 22)
		check(done and terminals.back().outcome == "completed", "companhia concluída " + key)
	await setup()
	acacia.begin_rest()
	acacia.remaining = INF
	await move_pointer(aim("princess"))
	await push_click(aim("princess"))
	await settle()
	check(not hints.available.princess and hints.caption.contains("descansando") and decisions.back().cause == "resting", "descanso explica recusa nativa")
	await move_pointer(aim("ring"))
	await push_click(aim("ring"))
	await settle()
	var button: Button = hints.choices.get_node("Acacia")
	await click(button)
	check(button.disabled and life.invite_picker.visible and hints.caption.contains("descansando"), "seletor não despacha opção indisponível")
	await capture("descanso")
	acacia.state = &"idle"
	acacia.remaining = INF
	acacia.position = Vector3(-0.5, 0.02, -0.6)
	await settle()
	check(not button.disabled and not hints.caption.contains("descansando"), "seletor atualiza quando o descanso termina")
	await escape()
	await setup()
	# Isolate the peripheral start cell during this test, as in the P4 route case.
	favo.position = Vector3(0.1, 0.08, 12.2)
	await settle()
	var ground: Ground = terrain.ground_paths()
	var saved := ground.heights
	var start := Ground.cell_at(favo.position)
	ground.heights = {start: saved[start]}
	await move_pointer(aim("explore"))
	check(life.offer("explore", favo, true, true).cause == "no_safe_path" and hints.caption.contains("Sem caminho seguro"), "célula isolada explica falta de caminho")
	await push_click(aim("explore"))
	await settle()
	check(hints.choices.get_node("Favo").disabled and hints.caption.contains("Sem caminho seguro"), "seletor bloqueia o caminho indisponível")
	ground.heights = saved
	await escape()

func object_case(key: String) -> void:
	await setup()
	var actor := favo if key == "ring" else acacia
	match key:
		"ball": acacia.position = Vector3(2.75, 0.02, 1.4)
		"ring": favo.position = Vector3(3.2, 0.02, -0.6)
		"flowers": acacia.position = Vector3(-2.6, 0.02, 0.1)
		"puddle": acacia.position = Vector3(-2.15, 0.02, 2.1)
		"explore": acacia.position = Vector3(3.55, 0.02, 2.21)
		"rest":
			acacia.position = Vector3(-5.1, 0.02, -0.4)
			acacia.brain.fatigue = 0.40
	await settle()
	# With the closer opening a staged visitor can obscure the target.
	if not hints.seen(key):
		drag(MOUSE_BUTTON_MASK_RIGHT, Vector2(85, 42))
		await settle()
	await move_pointer(aim(key))
	print("QA_P5 foco ", key, " ", hints.hover, " ", hints.caption.replace("\n", " / "), " marca=", hints.marks[key].visible)
	check(hints.hover == key and hints.marks[key].visible and hints.available[key] and hints.caption.contains(life.ACTOR_NAMES[String(actor.actor_id)]), "sinal, foco e participante " + key)
	if key in ["ball", "rest", "explore"]:
		await capture("foco-" + key)
	await push_click(aim(key))
	await settle()
	check(life.pending_object == key, "raio abriu seletor " + key)
	if life.pending_object != key:
		return
	var choice := "Favo" if actor == favo else "Acacia"
	if key == "flowers":
		choice = "Automatic"
	var button: Button = hints.choices.get_node(choice)
	if key in ["ball", "ring"]:
		check(await play_toy(key, button), "ação física por cliques e memória única " + key)
		await move_pointer(aim(key))
		check(not hints.available[key] and hints.marks[key].text.ends_with("…"), "sinal de espera após uso " + key)
		return
	await click(button)
	await settle()
	check(decisions.any(func(t): return t.get("id") == key and t.decision == "accepted" and t.actor == actor.actor_id), "aceite pelo seletor " + key)
	var done := await until(func(): return terminals.any(func(t): return t.id == key and t.origin == "player"), 26)
	check(done and terminals.back().outcome == "completed", "chegada e conclusão " + key)

func meeting() -> void:
	await fresh()
	wide_view()
	hints = life.hints
	# The longer toy offers can change which guide appears first.
	var ready := await until(func(): return d.phase == "convite" and d.guide == favo, 360)
	await wait_signal()
	check(ready and hints.caption.contains("Acompanhar"), "oferta espontânea da encosta")
	if not ready:
		return
	await capture("convite")
	await click(ui.accept_button)
	await settle()
	check(hints.caption.contains("Acompanhe") and d.phase == "ida" and not ui.action_button.visible, "orientação durante o percurso")
	var reached := await until(func(): return ui.action_button.visible, 30)
	if not reached:
		check(false, "guia visível na chegada")
		return
	await settle()
	var rect: Rect2 = ui.action_button.get_global_rect()
	check(rect.get_center().distance_to(aim(String(d.guide.actor_id))) < 100 and root.get_visible_rect().encloses(rect) and d.shared == 0, "Observar juntos junto ao guia, sem crédito na chegada")
	await capture("encontro")
	await click(ui.action_button)
	await settle()
	check(d.shared == 1 and not d.guide and not ui.action_button.visible and life.request_label.text.contains("compartilhada"), "confirmação local única")

func invitation_cases() -> void:
	for key in ["ball", "ring"]:
		for mode in ["recusa", "silêncio", "aceite"]:
			await setup()
			var actor := acacia if key == "ball" else favo
			actor.position = Vector3(2.75, 0.02, 1.4) if key == "ball" else Vector3(3.2, 0.02, -0.6)
			await settle()
			var before := life.experiences.generation
			var offered: bool = ui.propose(actor)
			await wait_signal()
			await settle()
			check(offered and hints.caption.contains(life.ACTOR_NAMES[String(actor.actor_id)]) and not hints.marks[key].visible, "cartão em foco " + key + " " + mode)
			if mode == "aceite":
				await click(ui.pet_accept if key == "ring" else ui.accept_button)
				var turn := await until(func(): return ui.action_button.visible, 14)
				await settle()
				check(turn and hints.caption.contains("Sua vez"), "turno contextual " + key)
				await escape()
			elif mode == "recusa":
				await click(ui.pet_decline if key == "ring" else ui.decline_button)
			else:
				await until(func(): return not ui.open_now(), ui.WAIT + 1.0)
			await settle()
			check(not ui.open_now() and not life.character_play.active() and not ui.action_button.visible and life.experiences.generation == before,
					"liberação sem crédito " + key + " " + mode)
