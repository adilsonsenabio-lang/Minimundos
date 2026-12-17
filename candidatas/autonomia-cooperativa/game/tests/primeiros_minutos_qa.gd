extends "res://tests/convites_qa.gd"

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("MINUTOS ", "PASS " if condition else "FAIL ", message)

func run() -> void:
	root.size = Vector2i(960, 540)
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	var mode := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA")
	hints = life.hints
	life.request_decided.connect(func(t: Dictionary): decisions.append(t))
	await settle()
	check(life.isolated_profile() and life.experiences.generation == 0 and life.memories.generation == 0
			and OS.get_name() == "Windows" and Engine.get_version_info().string.begins_with("4.7.2"),
			"Windows 4.7.2, perfil vazio, " + DisplayServer.get_name())
	if mode == "abertura":
		await capture("abertura")
		for key: String in life.targets:
			check(hints.seen(key) and hints.marks[key].visible == (key in ["explore", "flowers"] or (key in ["ball", "ring"] and hints.available[key])), key + " " + str(aim(key)))
		await until(func(): return acacia.state == &"rest" and favo.state == &"walk", 3)
		await capture("primeira-escolha")
		await push_click(aim("princess"))
		await settle()
		check(not decisions.is_empty() and decisions.back().get("cause") == "resting" and acacia.state == &"rest"
				and life.experiences.generation == 0 and life.memories.generation == 0, "recusa em perfil vazio sem crédito")
		await until(func(): return ui.pet_offer, 10)
		await settle()
		await click(ui.pet_decline)
		await push_click(aim("explore"))
		await settle()
		await click(hints.choices.get_node("Favo"))
		await settle()
		var ticket := life.request_serial
		var start := favo.position
		await until(func(): return favo.position.distance_to(start) > 0.25, 2)
		await escape()
		check(terminal(ticket, "explore").get("outcome") == "cancelled" and favo.position.distance_to(start) > 0.2
				and life.player_requests.is_empty() and not mirante.lookout_gesture and life.memories.generation == 0,
				"Esc deixa o caminho do Mirante sem encenar chegada")
	elif mode == "companhia":
		await company_p2()
	elif mode == "mirante":
		await alternative_path()
	else:
		await agency()
	print("MINUTOS ", mode, " fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func agency() -> void:
	var refused := false
	var replay := false
	var solo := false
	var ball_done := false
	var recall_seen := false
	while life.active_seconds < 300 and not ((replay or solo) and ball_done):
		await physics_frame
		if not solo and life.character_play.autonomous_revisit:
			var visit: Dictionary = life.last_autonomous_decisions.pet
			solo = true
			check(refused and visit.get("ring_revisit", false) and visit.experience.final == "ring"
					and recorded[0].id == visit.experience.evidence.back() and life.rested_after_ring == recorded[0].id
					and life.experiences.considered.pet == recorded[0].id and life.character_play.request_id == 0
					and life.observer == favo and not ui.open_now(), "revisita solo após descanso com prova da partida")
		if not recall_seen:
			recall_seen = await observe_ball_recall()
		if not refused and favo.state == &"rest" and not ui.open_now() and recorded.size() == 1 and hints.seen("pet"):
			var before := favo.brain.fatigue
			print("MINUTOS repouso t=", life.active_seconds, " fadiga=", before, " prova=", recorded[0].id)
			await push_click(aim("pet"))
			await settle()
			refused = not decisions.is_empty() and decisions.back().get("cause") == "resting"
			check(refused and favo.state == &"rest" and favo.brain.fatigue < before and not ui.open_now()
					and recorded.size() == 1 and life.memories.generation == 1, "recusa sem novo fato, descanso continua")
			await capture("pausa")
		if ui.open_now():
			await settle()
			print("MINUTOS ",life.active_seconds, " ",ui.activity, " ",ui.invited.actor_id)
			if ui.pet_offer and not ui.memory_id.is_empty():
				var prior: Dictionary = life.last_autonomous_decisions.pet
				var token: int = ui.offer_id
				var proof: String = ui.memory_id
				print("MINUTOS decisão ", prior, " t=", life.active_seconds, " fadiga=", favo.brain.fatigue)
				# The ball may finish before this rematch. Verify the ring
				# evidence independently, and no new record during the offer.
				var count := recorded.size()
				check(refused and recorded.filter(func(e): return e.id == proof).size() == 1 and recorded[0].id == proof and prior.experience.evidence.back() == proof
						and prior.ring_offer == token and prior.experience.final == "ring" and favo.available()
						and terminals.any(func(e): return e.actor == &"pet" and e.id == "rest" and e.outcome == "completed")
						and life.experiences.considered.pet == proof, "oferta após repouso fundada na argola compartilhada")
				await until(func(): return life.active_seconds > ui.until - 19.0, 2.2)
				check(favo.visual.position.y > ui.visual_origin.y + 0.05 and ui.label.text.contains("Outra rodada"), "salto de Favo e sinal de nova rodada")
				await capture("outra-rodada")
				check(ui.open_now() and not life.character_play.active() and recorded.size() == count, "aguarda decisão")
				await escape()
				replay = not ui.open_now() and recorded.size() == count and ui.pet_next > life.active_seconds
				check(replay, "saída sem insistência ou crédito")
			elif ui.activity == "ball" and not ball_done:
				await wait_signal()
				await capture("oferta-bola")
				ball_done = await play_toy("ball", ui.accept_button)
				check(ball_done, "iniciativa de Acácia e devolução")
				await capture("fim-bola")
			elif ui.pet_offer and recorded.is_empty():
				await wait_signal()
				await capture("oferta-argola")
				check(await play_toy("ring", ui.pet_accept), "argola inicial")
				print("MINUTOS retorno ", favo.brain.fatigue, " ", life.emotions.pet.snapshot())
				await capture("fim-argola")
			else:
				await click(ui.pet_decline if ui.pet_offer else ui.decline_button)
	var repeated := false
	while life.active_seconds < 180:
		await physics_frame
		if ui.open_now():
			repeated = repeated or (ui.pet_offer and not ui.memory_id.is_empty())
			await escape()
		elif not recall_seen:
			recall_seen = await observe_ball_recall()
	if not replay:
		print("MINUTOS inconclusivo sem reconvite espontâneo, revisita solo=", solo)
	if not recall_seen:
		print("MINUTOS inconclusivo sem oportunidade de lembrança")
	# Expressing an existing fact also commits a new generation.
	var facts := life.memories.history
	print("MINUTOS sessão t=", life.active_seconds, " brinquedos=", life.experiences.generation, " companhia=", facts)
	check(not repeated and (replay != solo) and ball_done and refused and life.experiences.generation == 2
			and facts.pet.size() == 1 and facts.pet[0].fact == "slid_ring"
			and facts.princess.size() == 1 and facts.princess[0].fact == "returned_ball"
			and life.memories.generation == (3 if facts.princess[0].recalled else 2),
			"partida contínua com as duas brincadeiras e uso único da lembrança")

func observe_ball_recall() -> bool:
	if not life.recall.box or life.recall.current.get("actor") != "princess" or acacia.pose.recall < 0.95:
		return false
	check(acacia.pose.get_skeleton() != null and life.recall.current.fact == "returned_ball" and life.recall.current in life.memories.history.princess
			and not life.recall.current.recalled and life.recall.box.get_node("Detail").text.contains("devolveu a bola"), "gesto de Acácia com fato elegível antes do consumo")
	await capture("lembranca-bola")
	return true

func alternative_path() -> void:
	if not await until(func(): return ui.pet_offer, 25):
		check(false, "sem oportunidade de ignorar a argola")
		return
	var expiry: float = ui.until
	await until(func(): return not ui.open_now(), 22)
	check(life.active_seconds >= expiry and life.request_label.text.contains("expirado")
			and life.experiences.generation == 0 and life.memories.generation == 0, "argola expirada sem memória")
	await until(func(): return life.message_time <= 0.0, 3)
	await capture("alternativa")
	for visitor: Actor in [acacia, favo]:
		var key := String(visitor.actor_id)
		var limit := life.active_seconds + 80
		while life.active_seconds < limit:
			await physics_frame
			if ui.open_now():
				await escape()
			elif hints.seen("explore") and life.offer("explore", visitor, true, true).cause == "eligible":
				break
		var dest := life.offer("explore", visitor, true, true)
		print("MINUTOS convite ", key, " t=", life.active_seconds, " de=", visitor.position, " plano=", dest)
		if dest.cause != "eligible":
			check(false, "oportunidade ausente " + key)
			continue
		await push_click(aim("explore"))
		await settle()
		var choice: Button = hints.choices.get_node("Favo" if visitor == favo else "Acacia")
		if life.pending_object != "explore" or choice.disabled:
			check(false, "seletor do Mirante " + key)
			return
		await click(choice)
		await settle()
		var ticket := life.request_serial
		var last := visitor.position
		var step := 0.0
		var distance := 0.0
		var dry := true
		limit = life.active_seconds + 45
		while terminal(ticket, "explore").is_empty() and life.active_seconds < limit:
			await physics_frame
			var moved := last.distance_to(visitor.position)
			distance += moved
			step = maxf(step, moved)
			last = visitor.position
			dry = dry and (visitor.dry(last, visitor.body.radius) or terrain.ground_paths().heights.has(Ground.cell_at(last)))
		var result := terminal(ticket, "explore")
		print("MINUTOS chegada ", key, " t=", life.active_seconds, " metros=", distance, " passo_max=", step, " ", result)
		check(result.get("outcome") == "completed" and result.actor == visitor.actor_id and dry and step < 0.05
				and distance > 0.25 and Actor.flat(last - dest.goal).length() < 0.25, "rota segura " + key)
		if visitor == acacia:
			check(await until(func(): return acacia.pose.notice > 0.9, 0.65) and not mirante.bubble.visible, "gesto antes da fala")
			await capture("mirante-gesto")
			await until(func(): return mirante.bubble.visible, 1.0)
			print("MINUTOS fala ", mirante.bubble.text)
			check(mirante.bubble.visible and mirante.line_left > 0 and not mirante.bubble.text.contains("bola")
					and (mirante.bubble.text == mirante.fact or mirante.bubble.text.contains("cascata")), "fala factual no Mirante")
			check(await until(func(): return acacia.pose.notice > 0.9, 0.8), "Acácia indica a vista durante o balão")
			await capture("mirante-acacia")
		else:
			var nodded := await until(func(): return mirante.gesture_left > 0.0 and absf(favo.visual.rotation.x - mirante.visual_rest) > 0.3, 0.8)
			check(nodded and not mirante.exploration_gesture, "gesto silencioso no Mirante")
			await capture("mirante-favo")
		await escape()
		check(acacia.pose.notice == 0 and mirante.line_left == 0 and mirante.gesture_left == 0, "Esc dispensa momento " + key)
	await push_click(aim("ring"))
	await settle()
	check(life.pending_object == "ring" and life.experiences.generation == 0 and life.memories.generation == 0,
			"outra atividade livre sem registro de brinquedo nem de observação")
	await escape()


func keypress(code: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.keycode = code
		key.pressed = down
		root.push_input(key)
		await process_frame

func solo_view() -> bool:
	await push_click(aim("explore"))
	await settle()
	if not mirante.solo.is_visible_in_tree() or mirante.solo.disabled:
		return false
	await click(mirante.solo)
	await settle()
	return mirante.watching and not life.invite_picker.visible

func company_p2() -> void:
	# Compare the Mirante exposure at a fixed solar time. The running day
	# cycle otherwise changes light_energy independently of the camera.
	var daylight: Node = current_scene.get_node("FirstLifeDaylight")
	if daylight.running:
		await keypress(KEY_F7)
	check(not daylight.running, "F7 fixa a hora para medir a restauração da luz")
	var before := view.global_transform
	var energy: float = mirante.sun.light_energy
	await capture("entrada")
	check(await solo_view(), "vista disponível desde o começo")
	await until(func(): return mirante.elapsed > 1.8, 2.5)
	await capture("mirante-primeiro")
	check(life.request_serial == 0 and life.experiences.generation == 0 and life.memories.generation == 0, "primeira escolha sem brinquedo ou pedido")
	var during := view.global_transform
	await escape()
	check(not mirante.watching and view.global_transform.is_equal_approx(during)
			and not before.is_equal_approx(during) and mirante.sun.light_energy == energy, "Esc imediato preserva pose intermediária e restaura luz")
	await keypress(KEY_R)
	check(await solo_view(), "reentrada sem brinquedo")
	await until(func(): return mirante.elapsed > 1.45, 2)
	await capture("cachoeira")
	var yaw: float = view.yaw
	drag(MOUSE_BUTTON_MASK_RIGHT, Vector2(15, 0))
	await settle()
	check(not mirante.watching and is_equal_approx(view.yaw, yaw - 0.105) and life.player_requests.is_empty(), "órbita assume a vista sem salto")
	await keypress(KEY_R)
	if not await until(func(): return ui.pet_offer, 12):
		check(false, "inconclusivo sem oferta de argola")
		return
	var token: int = ui.offer_id
	var start: float = ui.gesture_start
	await until(func(): return life.active_seconds - start >= 0.34, 0.5)
	var offset := life.ring.global_position - favo.global_position
	check(ui.signaling and not ui.pet_card.visible and not ui.card.visible and hints.caption == ""
			and absf(angle_difference(favo.visual.rotation.y, atan2(offset.x, offset.z))) < 0.02
			and favo.pose.glance > 0.9 and favo.pose.get_skeleton() != null, "olhar à argola antes da indicação")
	await capture("olhar")
	life.window_blurred()
	var clock := life.active_seconds
	for i in 30:
		await process_frame
	life.window_focused()
	check(clock == life.active_seconds and ui.offer_id == token and ui.signaling, "foco simulado preserva fase e oferta")
	await until(func(): return life.active_seconds - start >= 0.82, 0.65)
	check(not ui.pet_card.visible and favo.pose.beckon > 0.8 and favo.visual.position.y > ui.visual_origin.y + 0.15
			and absf(angle_difference(favo.visual.rotation.y, view.yaw)) < 0.02, "retorno à câmera e salto antes da faixa")
	await capture("chamado")
	await wait_signal()
	check(ui.pet_accept.has_focus() and ui.until - life.active_seconds > 19.9 and ui.pet_card.size.y < 70, "foco e janela integral de 20 s")
	var point: Vector2 = ui.pet_accept.get_global_rect().get_center()
	mouse(point, true)
	life.window_blurred()
	life.window_focused()
	mouse(point, false)
	await settle()
	check(ui.open_now() and ui.offer_id == token and life.player_requests.is_empty(), "soltura após perda de foco não aceita")
	await keypress(KEY_E)
	await settle()
	check(not ui.open_now() and not decisions.is_empty() and decisions.back().offer_id == token and life.character_play.active()
			and favo.pose.beckon == 0 and favo.visual.position == ui.visual_origin, "E inicia o mesmo pedido e limpa gesto")
	await escape()
	await keypress(KEY_R)
	var restored := view.global_transform
	var size_before := view.size
	check(await solo_view(), "vista após cancelar a brincadeira")
	await until(func(): return not mirante.watching, 10)
	check(not mirante.watching and view.global_transform.is_equal_approx(restored) and is_equal_approx(view.size, size_before)
			and mirante.sun.light_energy == energy and life.experiences.generation == 0 and life.memories.generation == 0 and d.shared == 0,
			"fim natural devolve câmera e luz sem crédito")
