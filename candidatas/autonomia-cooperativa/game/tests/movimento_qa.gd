extends "res://tests/primeiros_minutos_qa.gd"

var graphical := false
var images := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("P3 ", "OK " if ok else "FAIL ", label)

func shot(label: String) -> void:
	await process_frame
	if not graphical:
		return
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var folder := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA_OUT")
	if image == null or image.is_empty() or image.get_size() != Vector2i(960, 540) or image.save_png(folder.path_join(label + ".png")) != OK:
		check(false, "captura " + label)
		return
	images += 1
	print("P3 quadro ", label, " t=", life.active_seconds, " camera=", view.global_transform.origin)

func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste":
		quit(2)
		return
	root.size = Vector2i(960, 540)
	graphical = DisplayServer.get_name() != "headless"
	if not await fresh():
		quit(2)
		return
	hints = life.hints
	await settle()
	print("P3 ambiente ", OS.get_name(), " ", DisplayServer.get_name(), " ", root.get_visible_rect())
	check(life.isolated_profile() and life.experiences.generation == 0 and life.memories.generation == 0, "perfil P4 vazio")
	await native()
	await setup()
	audit()
	await controlled()
	await setup()
	await lookout_test()
	await setup()
	await hills()
	print("P3 capturas=", images)
	print("P3 fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func native() -> void:
	# No changed actor, score, mood, timer or position in this scene.
	var ring_done := false
	var ball_done := false
	var wag := false
	var ran := false
	var prior := view.global_transform
	while life.active_seconds < 240.0 and not (ring_done and ball_done):
		await physics_frame
		if not ran and favo.gait.phase == &"run":
			ran = true
			await shot("01-favo-corrida")
		if not wag and absf(favo.pose.tail) > 0.55:
			wag = true
			await shot("02-favo-alegria")
		if not ui.open_now():
			continue
		var who: Actor = ui.invited
		var decision: Dictionary = life.last_autonomous_decisions[who.actor_id]
		print("P3 nativo t=", life.active_seconds, " ator=", who.actor_id, " convite=", ui.activity, " escolha=", decision.action)
		if ui.pet_offer and not ring_done:
			await until(func(): return favo.pose.glance > 0.92, 0.4)
			await shot("03-favo-olhar")
			await until(func(): return favo.pose.beckon > 0.85, 0.6)
			await shot("04-favo-chamado")
			check(not ui.pet_card.visible and favo.pose.beckon > 0.6, "gesto silencioso antes da faixa")
			await wait_signal()
			await shot("05-favo-argola")
			ring_done = await play_toy("ring", ui.pet_accept)
			var mood: Dictionary = life.emotions.pet.snapshot()
			print("P4 retorno ", favo.brain.fatigue, " ", mood)
			if mood.event.get("shared_ring", false):
				check(await until(func(): return favo.pose.bounce > 0.92 and favo.pose.wagging, 1.1)
						and mood.emotion == "Alegria" and mood.event.serial == terminals.back().serial
						and not ui.pet_card.visible and not favo.partnered, "retorno corporal do deslize concluído")
				await shot("05-retorno")
			else:
				print("P4 inconclusivo sem alegria elegível")
		elif ui.activity == "ball" and not ball_done:
			var token: int = ui.offer_id
			var look := await until(func(): return acacia.pose.attention > 0.97, 1.0)
			await shot("06-acacia-olhar")
			var gesture := await until(func(): return acacia.pose.ask > 0.90, 0.6)
			await shot("07-acacia-braco")
			var offset := view.global_position - acacia.global_position
			var error := absf(angle_difference(acacia.visual.rotation.y, atan2(offset.x, offset.z)))
			check(look and gesture and not ui.card.visible and error < 0.20 and decision.action == "ball", "olhar e braço antes do pedido nativo")
			await wait_signal()
			await shot("08-acacia-convite")
			check(ui.offer_id == token and ui.card.visible and ui.until - life.active_seconds > 19.75, "mesma oferta e 20 s de resposta")
			ball_done = await play_toy("ball", ui.accept_button)
		else:
			await escape()
	check(ring_done and ball_done and life.experiences.generation == 2, "argola e bola concluídas com uma gravação por brinquedo")
	check(prior.is_equal_approx(view.global_transform), "câmera livre sem rastreamento")
	print("P3 espontâneo corrida Favo=", ran, " alegria=", wag)

func audit() -> void:
	var first := current_scene.get_node("FirstLife")
	var protection := first.get_node("Protection") as StaticBody3D
	var ground: Ground = terrain.ground_paths()
	for landing: Vector3 in life.exploration.LANDINGS:
		check(ground.heights.has(Ground.cell_at(landing)), "apoio no Mirante " + str(landing))
	var solids := 0
	var rims := 0
	for shape: CollisionShape3D in protection.get_children():
		if shape.disabled:
			continue
		if String(shape.name).begins_with("Rim"):
			rims += 1
			continue
		if not String(shape.name).begins_with("Solid"):
			continue
		var key := String(shape.name).trim_prefix("Solid")
		var center: Vector3 = first.get_node(key).position
		if key == "LakeAndFalls":
			center.z -= 1.4
		var ray := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 5.0, center, 1)
		var hit := protection.get_world_3d().direct_space_state.intersect_ray(ray)
		var space := protection.get_world_3d().direct_space_state
		var swept := true
		for actor: Actor in [acacia, favo]:
			var sweep := PhysicsShapeQueryParameters3D.new()
			sweep.shape = actor.body
			sweep.collision_mask = 1
			sweep.exclude = [terrain.get_node("TerrainBody").get_rid()]
			sweep.transform.origin = Actor.flat(center).limit_length(3.5) + Vector3.UP * 1.45
			sweep.motion = Actor.flat(center - sweep.transform.origin)
			swept = swept and space.cast_motion(sweep)[0] < 1.0
		check(swept and hit.get("collider") == protection and not ground.heights.has(Ground.cell_at(center)), "varreduras, sólido e célula excluída " + key)
		solids += 1
	check(solids == 10 and rims >= 24, "10 proteções e " + str(rims) + " segmentos de borda")
	for actor: Actor in [acacia, favo]:
		check(actor.collision_mask == 11 and actor.collision_layer == 2 and actor.route_to(Vector3.INF).is_empty() and actor.route_to(Vector3(0,0,19)).is_empty(), "máscara e recusa de destino inválido " + actor.name)
		var path := actor.route_to(Vector3(0.125, 0, 12.125))
		check(not path.is_empty(), "rota pelo terreno sul " + actor.name)

func frame_point(point: Vector3) -> void:
	# Use only the game's ordinary orthographic pan and zoom limits.
	var diff := Actor.flat(point - view.focus)
	var units: float = view.size / root.size.y
	var right := Vector3(cos(view.yaw), 0, -sin(view.yaw))
	var forward := Vector3(-sin(view.yaw), 0, -cos(view.yaw))
	view.pan(Vector2(-right.dot(diff), forward.dot(diff) * sin(view.pitch)) / units)

func controlled() -> void:
	print("P3 CONTROLADO posições e necessidades de partida, pedidos e contatos reais")
	for dog: bool in [true, false]:
		await setup()
		var actor := favo if dog else acacia
		var other := acacia if dog else favo
		other.position = Vector3(4.5, 0.02, -2.5)
		actor.position = Vector3(-4.28, 0.02, -3.66) if dog else Vector3(-2.55, 0.02, 0.1)
		view.zoom(0.60)
		frame_point(actor.position.lerp(life.ball.position, 0.35))
		await settle()
		var origin := actor.position
		var accepted := false
		if dog:
			accepted = life.request("ball", actor)
		elif ui.propose(actor):
			await until(func(): return acacia.pose.attention > 0.97, 1.0)
			await shot("10-pedido-a")
			await until(func(): return acacia.pose.ask > 0.94, 0.55)
			await shot("10-pedido-b")
			await wait_signal()
			await shot("10-pedido-c")
			var face := view.unproject_position(actor.global_position + Vector3.UP * actor.body.height * 0.78)
			check(not ui.card.get_global_rect().grow(50).has_point(face) and root.get_visible_rect().encloses(ui.card.get_global_rect()), "cartão fora do rosto com zoom")
			accepted = life.request("ball", actor, "", ui.offer_id)
		var via := actor.detour.size()
		var tag := "09-favo" if dog else "11-acacia"
		check(accepted and (not dog or via > 0), "brincadeira elegível " + actor.name + " desvios=" + str(via))
		if not accepted:
			continue
		var ticket := life.request_serial
		var peak := 0.0
		var phases := {}
		var bad := 0
		var last := origin
		var frames := 0
		var count := 0
		var brake := false
		while terminal(ticket, "ball").is_empty() and frames < 1500:
			await physics_frame
			frames += 1
			var step := Actor.flat(actor.position - last).length()
			peak = maxf(peak, step * 60.0)
			if step > 0.031 or Actor.flat(actor.position - life.flowers.position).length() < actor.body.radius + life.FLOWERS_RADIUS - 0.01:
				bad += 1
			last = actor.position
			phases[actor.gait.phase] = true
			if frames == 180:
				frame_point(life.ball.position)
			if frames % 8 == 0 and count < 16 and actor.gait.speed > 0.1:
				count += 1
				await shot(tag + "-%02d" % count)
			if not brake and actor.gait.phase == &"brake" and actor.detour.is_empty():
				brake = true
				await shot(tag + "-freio")
		print("P3 percurso ", actor.name, " pico=", peak, " fases=", phases.keys(), " quadros=", frames, " violações=", bad, " fim=", terminal(ticket, "ball"))
		check(peak > actor.walk_speed() * 1.30 and phases.has(&"run") and phases.has(&"brake") and bad == 0 and terminal(ticket, "ball").get("cause") == "ball_contact", "corrida, frenagem e contato " + actor.name)
		await shot(tag + "-parada")
		if dog:
			var mood := life.emotions.pet.snapshot()
			view.orbit(Vector2(angle_difference(favo.visual.rotation.y + PI + 0.65, view.yaw) / 0.007, 4))
			frame_point(favo.position)
			var plus := await until(func(): return favo.pose.tail > 0.52, 0.7)
			await shot("10-cauda-a")
			var minus := await until(func(): return favo.pose.tail < -0.52, 0.5)
			await shot("10-cauda-b")
			print("P3 cauda ", plus, " ", minus, " ", mood)
			check(plus and minus and mood.emotion == "Alegria" and mood.event.request_id == ticket, "cauda ligada ao contato real")
			favo.brain.fatigue = 0.84
			favo.begin_rest()
			favo.remaining = 4.0
			await settle()
			check(is_zero_approx(favo.pose.tail) and favo.gait.phase == &"rest" and not life.request("ball", favo), "descanso e recusa soberanos")
		else:
			if await until(func(): return ui.action_button.visible, 3):
				await click(ui.action_button)
			check(await until(func(): return not life.character_play.active(), 5), "fim da devolução")

func lookout_test() -> void:
	check(life.request("explore", acacia), "pedido do Mirante")
	var reached := await until(func(): return acacia.pose.notice > 0.8, 24.0)
	await shot("12-mirante")
	check(reached and not mirante.bubble.visible, "gesto na chegada ao Mirante")
	check(await until(func(): return mirante.bubble.visible, 1), "balão após o gesto")
	await escape()
	var before := view.global_transform
	view.orbit(Vector2(22, 0))
	check(not before.is_equal_approx(view.global_transform) and life.player_requests.is_empty() and not ui.open_now(), "saída e controle da câmera")

func hills() -> void:
	view.zoom(1.9)
	frame_point(Vector3(0, 0, 6))
	var end := Vector3(0.125, 0, 12.125)
	var ground: Ground = terrain.ground_paths()
	acacia.walk_to(end)
	var bad := 0
	var slope := false
	var before := acacia.position
	for i in 1800:
		if acacia.state != &"walk":
			break
		await physics_frame
		if not ground.heights.has(Ground.cell_at(acacia.position)) or before.distance_to(acacia.position) > 0.04:
			bad += 1
		if not slope and acacia.position.z > 7.8:
			slope = true
			await shot("13-rampa")
		before = acacia.position
	await shot("14-sul")
	check(bad == 0 and slope and acacia.is_on_floor() and Actor.flat(acacia.position).distance_to(end) < 0.08, "rampa e chegada ao sul com apoio")
