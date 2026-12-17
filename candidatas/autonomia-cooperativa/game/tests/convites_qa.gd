extends "res://tests/interacoes_qa.gd"

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("QA_P71 ", "PASS " if condition else "FAIL ", message)

func run() -> void:
	root.size = Vector2i(960, 540)
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	check(life.isolated_profile() and life.experiences.generation == 0 and life.memories.generation == 0
			and OS.get_name() == "Windows" and Engine.get_version_info().string.begins_with("4.7.2"),
			"Windows 4.7.2, perfil QA vazio, " + DisplayServer.get_name())
	await boundary()
	await withdrawal()
	await native_toys()
	for toy in ["ring", "ball"]:
		await delayed_turn(toy)
		await distant(toy)
	await company()
	print("QA_P71 fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)

func ready_pair() -> void:
	await setup()
	acacia.position = Vector3(2.75, 0.02, 1.4)
	favo.position = Vector3(3.2, 0.02, -0.6)
	await settle()

func boundary() -> void:
	await ready_pair()
	life.exploration.survey(acacia)
	# Only the source observation is synthetic. Use the ordinary offer and route checks.
	var point := Vector3(0.125, 0, 12.125)
	d.recent[acacia.actor_id] = {"ponto": Ground.id(Ground.cell_at(point)), "point": point, "regiao": "sul",
			"passeio": 33, "origem": "autonomous", "chegada": life.active_seconds, "limite": life.active_seconds + 140}
	check(ui.propose(acacia), "preparação de bola")
	await wait_signal()
	await settle()
	var token: int = ui.offer_id
	var start := life.active_seconds
	var old_callback: Callable = ui.responses.bindings[ui.accept_button][1]
	check(not ui.propose(favo) and not d.try_offer(acacia), "sem substituição por argola ou encosta")
	await push_click(aim("ring"))
	check(ui.offer_id == token and ui.activity == "ball" and not life.invite_picker.visible, "clique no mundo não substitui cartão")
	life.window_blurred()
	var paused_at := life.active_seconds
	for i in 60:
		await process_frame
	life.window_focused()
	check(life.active_seconds == paused_at and ui.open_now(), "perda de foco simulada suspende relógio por 60 quadros")
	var stable := true
	while life.active_seconds < ui.until - 0.08 and ui.open_now():
		stable = stable and ui.card.is_visible_in_tree() and ui.offer_id == token and ui.activity == "ball" and ui.invited == acacia
		await physics_frame
	check(stable and life.active_seconds - start >= 15 and ui.open_now(), "bola estável até a borda de 20 s")
	var where: Vector2 = ui.accept_button.get_global_rect().get_center()
	mouse(where, true)
	await until(func(): return not ui.open_now(), 1)
	acacia.remaining = INF
	check(not ui.open_now() and life.request_label.text.contains("expirado") and not ui.propose(favo)
			and not d.try_offer(acacia) and ui.next_at > life.active_seconds, "expiração, intervalo entre cartões e cooldown")
	await until(func(): return life.active_seconds > ui.free_after + 0.1, 4)
	check(d.try_offer(acacia), "nova oferta de encosta sul no mesmo botão")
	await settle()
	mouse(ui.accept_button.get_global_rect().get_center(), false)
	old_callback.call()
	ui.answer(true, token)
	check(not life.request("ball", acacia, "", token), "reenvio direto do identificador antigo recusado")
	await settle()
	check(d.phase == "convite" and ui.discovery_offer and ui.offer_id != token and life.player_requests.is_empty()
			and not life.character_play.active() and decisions.is_empty(), "soltura e callbacks antigos não autorizam encosta")
	await click(ui.decline_button)
	check(not ui.open_now() and not d.guide and life.memories.generation == 0 and life.experiences.generation == 0,
			"recusa explícita sem memória")

func withdrawal() -> void:
	await ready_pair()
	check(ui.propose(favo), "preparação de argola")
	favo.brain.fatigue = 0.85
	await settle()
	check(not ui.open_now() and life.request_label.visible and life.request_label.text.contains("descansar")
			and life.message_time > 2 and ui.pet_next > life.active_seconds, "retirada legível por descanso")
	await ready_pair()
	check(ui.propose(acacia), "oferta antes de clique tardio")
	await settle()
	ui.until = life.active_seconds
	ui.answer(true, ui.offer_id)
	check(not ui.open_now() and decisions.is_empty() and life.experiences.generation == 0,
			"clique no exato prazo não inicia atividade")

func native_toys() -> void:
	await fresh()
	var done := {}
	while life.active_seconds < 300 and done.size() < 2:
		await physics_frame
		if not ui.open_now():
			continue
		var toy: String = ui.activity
		if ui.discovery_offer or done.has(toy):
			await click(ui.pet_decline if ui.pet_offer else ui.decline_button)
			continue
		var actor: Actor = ui.invited
		var token: int = ui.offer_id
		var native: Dictionary = life.last_autonomous_decisions[actor.actor_id]
		await settle()
		var result := await play_toy(toy, ui.pet_accept if toy == "ring" else ui.accept_button)
		var matched := terminals.any(func(t): return t.offer_id == token and t.actor == actor.actor_id and t.id == toy and t.outcome == "completed")
		print("QA_P71 espontâneo ", toy, " t=", life.active_seconds, " escolha=", native.action, " conclusão=", result and matched)
		if result and matched and native.action == toy:
			done[toy] = true
	check(done.size() == 2, "duas ofertas espontâneas concluídas em até 300 s " + str(done.keys()))

func delayed_turn(toy: String) -> void:
	await ready_pair()
	var actor := favo if toy == "ring" else acacia
	var prop: Node3D = life.ring if actor == favo else life.ball
	var before := life.experiences.generation
	var memory := life.memories.generation
	check(ui.propose(actor), "oferta preparada " + toy)
	await settle()
	var token: int = ui.offer_id
	check(not life.request("ring" if toy == "ball" else "ball", actor, "", token)
			and not life.request(toy, acacia if actor == favo else favo, "", token)
			and ui.open_now(), "despacho trocado rejeitado " + toy)
	await wait_signal()
	var card: Control = ui.pet_card if actor == favo else ui.card
	var rect := card.get_global_rect()
	drag(MOUSE_BUTTON_MASK_MIDDLE, Vector2(0, 460))
	await capture("convite-" + toy)
	var start := life.active_seconds
	var stable := true
	while life.active_seconds - start < 16.0:
		stable = stable and card.is_visible_in_tree() and card.get_global_rect() == rect and ui.offer_id == token
		await physics_frame
	check(stable and root.get_visible_rect().encloses(rect) and ui.invited == actor and ui.activity == toy,
			"mesmo cartão por 16 s após pan " + toy)
	await click(ui.pet_accept if actor == favo else ui.accept_button)
	await settle()
	var play := life.character_play
	var ticket := play.request_id
	check(ticket > 0 and play.actor == actor and play.toy == toy and not d.guide and decisions.size() == 1
			and decisions[0].offer_id == token and decisions[0].request_id == ticket and decisions[0].id == toy
			and decisions[0].actor == actor.actor_id, "identidade no despacho e início " + toy)
	if not await until(func(): return ui.action_button.visible, 15):
		check(false, "ação disponível " + toy)
		return
	await capture("vez-" + toy)
	var origin := prop.position
	start = life.active_seconds
	stable = true
	while life.active_seconds - start < 16:
		stable = stable and ui.action_button.is_visible_in_tree() and play.request_id == ticket and play.actor == actor
		await physics_frame
	check(stable and life.memories.generation == memory and life.experiences.generation == before
			and not d.guide and not ui.open_now(), "16 s para agir sem crédito antecipado " + toy)
	await click(ui.action_button)
	await until(func(): return not play.active(), 6)
	var event := terminal(ticket, toy)
	var moved := origin.distance_to(prop.position)
	print("QA_P71 ", toy, " oferta=", token, " pedido=", ticket, " deslocamento_m=", moved, " terminal=", event)
	check(not play.active() and event.get("offer_id") == token and event.get("actor") == actor.actor_id
			and event.get("outcome") == "completed" and moved > 0.1 and life.memories.generation == memory + 1
			and life.experiences.generation == before + 1 and recorded.size() == 1
			and recorded[0].id.ends_with("/%s/%d" % [actor.actor_id, ticket])
			and (toy == "ring" or (contacts == 1 and life.ball_motion.is_zero_approx() and life.request_label.text == "Bola devolvida!")),
			"movimento físico e memória única do mesmo pedido " + toy)

func at_shelf(actor: Actor) -> void:
	life.exploration.survey(actor)
	var pt := Vector3(0.125, 0, 12.125)
	pt.y = life.exploration.ground.heights[Ground.cell_at(pt)] + 0.01
	actor.position = pt
	await settle()

func distant(toy: String) -> void:
	await setup()
	var actor := favo if toy == "ring" else acacia
	await at_shelf(actor)
	var ground := life.exploration.ground
	var origin := actor.position
	var cell := Ground.cell_at(origin)
	var saved := ground.heights
	ground.heights = {cell: saved[cell]}
	await push_click(aim(toy))
	await settle()
	var button: Button = hints.choices.get_node("Favo" if actor == favo else "Acacia")
	check(life.invite_picker.visible and button.disabled and button.tooltip_text == "Sem caminho seguro"
			and life.offer(toy, actor, true).cause == "no_safe_path", "origem isolada bloqueia " + toy)
	ground.heights = saved
	await settle()
	var plan := life.offer(toy, actor, true)
	actor.brain.fatigue = 0.60
	check(life.offer(toy, actor, true).cause == "trip_needs_rest", "fadiga real da rota " + toy)
	actor.brain.fatigue = 0.08
	print("QA_P71 rota ", toy, " ", plan, " de ", origin)
	check(plan.cause == "eligible" and plan.travel > 8.0 and actor.dry(plan.goal, actor.body.radius)
			and not button.disabled and life.offer(toy, actor, false).cause == "out_of_reach", "rota distante habilitada só para convite " + toy)
	if button.disabled:
		return
	await click(button)
	var last := origin
	var step := 0.0
	var max_time := life.active_seconds + 45.0
	while life.active_seconds < max_time and not ui.action_button.visible:
		await physics_frame
		step = maxf(step, last.distance_to(actor.position))
		last = actor.position
		if not life.character_play.active() and life.invite_dispatch.is_empty():
			break
	print("QA_P71 caminhada ", toy, " passo_max_m=", step, " fim=", last, " eventos=", terminals)
	check(step < 0.05 and last.distance_to(origin) > 7 and ui.action_button.visible
			and life.character_play.actor == actor and life.character_play.toy == toy, "caminhada distante sem salto " + toy)
	await click(ui.action_button)
	await until(func(): return not life.character_play.active(), 6)
	check(recorded.size() == 1 and actor.brain.walk_effort == 1.0, "conclusão depois da caminhada " + toy)

func company() -> void:
	await setup()
	await at_shelf(favo)
	life.cooldown = 0
	acacia.company = 1
	favo.company = 1
	var paths := life.exploration.ground
	var saved := paths.heights
	var cell := Ground.cell_at(favo.position)
	paths.heights = {cell: saved[cell]}
	check(life.offer("company", acacia, true).cause == "no_safe_path", "companhia valida ambos os trajetos")
	paths.heights = saved
	check(not life.nearby() and life.request("company", acacia, "Acacia"), "companhia entre personagens distantes")
	await until(func(): return not terminals.is_empty(), 42)
	check(not terminals.is_empty() and terminals.back().id == "company" and terminals.back().outcome == "completed"
			and life.offer("company", acacia, true).cause == "activity_cooldown", "companhia concluída e intervalo respeitado")
