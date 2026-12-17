extends "res://tests/movimento_qa.gd"

func run() -> void:
	root.size = Vector2i(960, 540)
	graphical = DisplayServer.get_name() != "headless"
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	hints = life.hints
	await settle()
	check(life.isolated_profile() and life.memories.generation == 0, "perfil vazio")
	if await until(func(): return ui.pet_offer, 16):
		var token: int = ui.offer_id
		check(await until(func(): return favo.pose.glance > 0.92, 0.4) and not ui.pet_card.visible, "olhar antes da faixa")
		await shot("olhar")
		check(await until(func(): return favo.pose.beckon > 0.85, 0.6) and not ui.pet_card.visible, "chamado antes da faixa")
		await shot("chamado")
		await wait_signal()
		check(ui.pet_card.visible and ui.offer_id == token and ui.until - life.active_seconds > 19.75, "mesma oferta e tempo integral")
		await shot("faixa")
		await click(ui.pet_accept)
		await sequence("natural")
	else:
		print("ARGOLA inconclusivo sem oferta espontânea")
	await ready_pair()
	view.orbit(Vector2(190, -24))
	view.zoom(0.50)
	frame_point(life.ring.position)
	check(life.request("ring", favo), "pedido controlado em outro ângulo")
	await sequence("lateral")
	for mode in ["expirar", "cansaço", "bloqueio", "esc", "esc_passos", "obstáculo"]:
		await interrupt_case(mode)
	print("ARGOLA fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func unique_ring(body: Node3D) -> bool:
	return life.ring == body and life.proxy == body and body.is_visible_in_tree() \
			and life.find_children("RingVisual*", "Node3D", true, false).size() == 1 \
			and body.find_children("Segment*", "CollisionShape3D", false, false).size() == 12 \
			and life.targets.ring.get_parent() == body

func sequence(tag: String) -> void:
	if not await until(func(): return ui.action_button.visible, 12):
		check(false, "janela de ação " + tag)
		return
	var body := life.ring
	var play := life.character_play
	var ticket := play.request_id
	var count := life.experiences.generation
	var facts := life.memories.generation
	var start := body.transform
	var dog := favo.position
	var dog_x := view.unproject_position(favo.global_position).x
	var start_gap := absf(view.unproject_position(body.global_position).x - dog_x)
	var camera := view.global_transform
	var point: Vector2 = ui.action_button.get_global_rect().get_center()
	var seen := {}
	var anchor_error := 0.0
	var turn := 0.0
	var travel := 0.0
	var carrying_frames := 0
	var last_yaw: float = favo.visual.rotation.y
	var last := dog
	var valid := true
	var angle := 0.0
	var slide := 0.0
	var low := INF
	var points := PackedVector3Array()
	for segment in body.find_children("Segment*", "CollisionShape3D", false, false):
		for vertex in segment.shape.points:
			points.append(segment.transform * vertex)
	await shot(tag + "-01-vez")
	mouse(point, true)
	await shot(tag + "-02-clique")
	mouse(point, false)
	await process_frame
	await push_click(point)
	for i in 430:
		await physics_frame
		if not play.active():
			break
		var phase := life.ring_result
		for vertex in points:
			low = minf(low, (body.global_transform * vertex).y)
		valid = valid and unique_ring(body) and ticket == play.request_id and not ui.action_button.visible \
				and life.experiences.generation == count and life.memories.generation == facts
		if phase == "deslocamento":
			slide = body.position.distance_to(start.origin)
			angle = start.basis.get_rotation_quaternion().angle_to(body.basis.get_rotation_quaternion())
			valid = valid and favo.position.distance_to(dog) < 0.01 and is_equal_approx(body.position.y, start.origin.y)
			if tag == "natural":
				valid = valid and absf(view.unproject_position(body.global_position).x - dog_x) > start_gap
			if slide < 0.27:
				continue
		elif phase == "coleta" and play.elapsed < 0.47:
			continue
		elif phase == "transporte":
			carrying_frames += 1
			var lip := play.muzzle.global_transform * play.LIP
			anchor_error = maxf(anchor_error, lip.distance_to(body.global_transform * play.RIM))
			turn += absf(angle_difference(last_yaw, favo.visual.rotation.y))
			travel += last.distance_to(favo.position)
			last_yaw = favo.visual.rotation.y
			last = favo.position
			valid = valid and favo.pose.carrying and favo.position.distance_to(body.position) > 0.65
			if turn < 0.42:
				continue
			if travel > 0.15:
				phase = "passo"
		elif phase == "devolução" and play.elapsed < 0.24:
			continue
		last_yaw = favo.visual.rotation.y
		last = favo.position
		if not seen.has(phase):
			seen[phase] = true
			print("ARGOLA ", tag, " ", phase, " t=", life.active_seconds, " cão=", dog if phase == "deslocamento" else favo.position, " corpo=", body.position)
			await shot(tag + "-%02d-" % (seen.size() + 2) + phase)
	print("ARGOLA ", tag, " deslize=", slide, " rad=", angle, " giro=", turn, " transporte=", travel, " quadros=", carrying_frames, " erro_m=", anchor_error, " evento=", terminal(ticket,"ring"))
	print("ARGOLA ", tag, " altura mínima=", low)
	check(points.size() == 144 and low >= 0.0, "doze segmentos acima do chão em todas as fases")
	check(valid and slide > 0.60 and angle > 2.4 and camera.is_equal_approx(view.global_transform), "impulso anterior à busca, objeto único e câmera livre")
	check(seen.keys() == ["deslocamento","busca","coleta","transporte","passo","devolução","pausa final"] and carrying_frames > 15 and turn > 0.45 and travel > 0.20 and anchor_error < 0.085, "coleta, focinho, giro, passos e entrega")
	check(not play.active() and not favo.partnered and not favo.pose.carrying and unique_ring(body)
			and not favo.get_collision_exceptions().has(body) and not play.fetching
			and body.position.is_equal_approx(life.slide_goal) and body.basis.y.is_equal_approx(Vector3.UP)
			and body.position.distance_to(life.home) <= life.HOME_RADIUS and body.position.distance_to(start.origin) > 0.30
			and terminal(ticket, "ring").get("outcome") == "completed"
			and terminals.filter(func(e): return e.request_id == ticket and e.id == "ring").size() == 1
			and life.experiences.generation == count + 1 and life.memories.generation == facts + 1,
			"duplo clique, uma entrega e um fato verdadeiro")
	var released := body.global_transform
	var lip_before := play.muzzle.global_transform * play.LIP
	if terminal(ticket, "ring").get("shared_ring", false):
		check(await until(func(): return favo.pose.bounce > 0.9 and favo.pose.wagging, 0.8)
				and life.emotions.pet.snapshot().event.serial == terminal(ticket, "ring").serial, "retorno corporal ligado à entrega")
	else:
		print("ARGOLA ", tag, " inconclusivo sem alegria elegível")
	await shot(tag + "-10-fim")
	await until(func(): return lip_before.distance_to(play.muzzle.global_transform * play.LIP) > 0.10, 1.2)
	var separation := lip_before.distance_to(play.muzzle.global_transform * play.LIP)
	print("ARGOLA ", tag, " focinho após soltura=", separation, " aro=", body.global_position.distance_to(released.origin))
	check(separation > 0.10 and body.global_transform.is_equal_approx(released) and unique_ring(body)
			and not favo.pose.carrying and not favo.get_collision_exceptions().has(body), "aro independente do focinho após entrega")

func interrupt_case(mode: String) -> void:
	await ready_pair()
	if not life.request("ring", favo) or not await until(func(): return ui.action_button.visible, 10):
		check(false, "preparo " + mode)
		return
	var start := life.ring.transform
	var play := life.character_play
	var ticket := play.request_id
	var before := life.experiences.generation
	var facts := life.memories.generation
	var point: Vector2 = ui.action_button.get_global_rect().get_center()
	match mode:
		"expirar":
			mouse(point, true)
			await until(func(): return not play.active(), 21)
			mouse(point, false)
		"cansaço":
			favo.brain.fatigue = 0.8
			await push_click(point)
		"bloqueio":
			# Simulate a newly flooded lane after acceptance.
			favo.puddle = life.ring.position
			await push_click(point)
		"obstáculo":
			await click(ui.action_button)
			check(await until(func(): return life.ring.position.distance_to(start.origin) > 0.15, 0.35), "impulso antes de obstrução")
			# Inject between ticks so the physics space sees the new collider
			# before the first subsequent sweep.
			await process_frame
			var stopped := life.ring.transform
			# Place the ball across the remaining path, clear of the current rim.
			var obstacle := life.slide_goal + (life.slide_goal - start.origin).normalized() * 0.48
			obstacle.y = life.ball.position.y
			life.ball.position = obstacle
			life.ball.force_update_transform()
			await settle()
			print("ARGOLA obstáculo antes=", stopped.origin, " depois=", life.ring.position,
					" bola=", life.ball.position, " evento=", terminal(ticket, "ring"))
			check(life.ring.transform.is_equal_approx(stopped)
					and terminal(ticket, "ring").get("cause") == "caminho ocupado", "colisão interrompe deslize")
		"esc", "esc_passos":
			await click(ui.action_button)
			check(await until(func(): return life.ring_result == "transporte", 4), "Esc durante transporte")
			if mode == "esc_passos":
				var origin := favo.position
				check(await until(func(): return favo.position.distance_to(origin) > 0.41, 2)
						and life.ring_result == "transporte", "interrupção após giro e passos")
			await escape()
	await settle()
	check(not play.active() and not favo.partnered and not favo.pose.carrying and unique_ring(life.ring)
			and life.ring.basis.y.is_equal_approx(Vector3.UP) and favo.get_collision_exceptions().is_empty()
			and terminal(ticket, "ring").get("outcome") == "cancelled"
			and (mode in ["esc", "esc_passos", "obstáculo"] or life.ring.transform.is_equal_approx(start))
			and life.ring.position.distance_to(life.home) <= life.HOME_RADIUS
			and life.ring.position.distance_to(favo.position) > favo.body.radius + life.OUTER_RADIUS
			and life.experiences.generation == before and life.memories.generation == facts, "interrupção segura " + mode)
