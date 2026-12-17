extends "res://tests/interacoes_qa.gd"

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("QA_P7 ", "PASS " if condition else "FAIL ", message)

func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	root.size = Vector2i(960, 540)
	check(life.isolated_profile() and OS.get_name() == "Windows" and Engine.get_version_info().string.begins_with("4.7.2") \
			and life.memories.generation == 0 and life.experiences.generation == 0,
			"perfil vazio P7 / " + DisplayServer.get_name() + " / " + Engine.get_version_info().string)
	await initiative("pet", "ball")
	await initiative("princess", "puddle")
	await initiative("princess", "flowers")
	await rest_and_cancel()
	await synthetic()
	for mode in ["fechar", "ignorar", "cansaço", "indisponível", "aceitar"]:
		await alternative(mode)
	await remembered_choice()
	print("QA_P7 fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func initiative(key: String, id: String) -> void:
	if key == "princess":
		await setup()
		acacia.position = Vector3(-2.65, 0.02, -0.23 if id == "flowers" else 0.05)
		await settle()
		acacia.remaining = 0.0
	else:
		hints = life.hints
	var actor: Actor = life.targets[key]
	var last := actor.position
	var dist := 0.0
	var step := 0.0
	var unsafe := 0
	var saw := false
	var arrived := false
	var camera_start := view.global_transform
	var count := terminals.size()
	var limit := life.active_seconds + 13
	var event := {}
	while life.active_seconds < limit and event.is_empty():
		await physics_frame
		var moved := Actor.flat(actor.position - last).length()
		dist += moved
		step = maxf(moved, step)
		last = actor.position
		if not actor.dry(last, actor.body.radius):
			unsafe += 1
		if id == "flowers" and life.observing and life.observer == actor:
			arrived = life.at_flower_margin(actor)
		if id == "puddle" and actor.state == &"observe":
			arrived = actor.dry(actor.position, actor.body.radius)
		if not saw and hints.wish.get("actor") == key and hints.wish.id == id and dist > 0.18:
			saw = actor.state == &"walk" and life.last_autonomous_decisions[actor.actor_id].action == id \
					and (hints.caption == hints.wish.line and mirante.morning_hint.visible or hints.thought != null and not mirante.morning_hint.visible) \
					and (hints.thought != null or mirante.morning_hint.text == hints.caption) and life.request_serial == 0
			if saw:
				if key == "pet":
					check(hints.thought != null and hints.thought.mouse_filter == Control.MOUSE_FILTER_IGNORE \
							and hints.thought.get_node("Landscape").get_camera_3d() != view \
							and life.recall.current.is_empty(), "pensamento silencioso do alvo sem consumir lembrança")
				print("QA_P7 intenção ", key, " ", hints.caption, " curiosidade=", actor.brain.curiosity,
						" destino=", actor.destination, " decisão=", life.last_autonomous_decisions[actor.actor_id].wish)
				await capture("iniciativa-" + id)
				drag(MOUSE_BUTTON_MASK_RIGHT, Vector2(38, 0))
		for t: Dictionary in terminals.slice(count):
			if t.actor == actor.actor_id and t.id == id:
				event = t
	if id == "ball":
		arrived = event.get("cause") == "ball_contact" and not life.ball_motion.is_zero_approx()
	print("QA_P7 trajeto ", key, " metros=", dist, " maior_passo=", step, " fora=", unsafe, " terminal=", event)
	check(saw and root.get_camera_3d() == view and not view.global_transform.is_equal_approx(camera_start),
			"intenção em curso e câmera livre " + key)
	check(arrived and dist > 0.55 and step < 0.075 and unsafe == 0 and event.get("outcome") == "completed" \
			and event.origin == "autonomous" and event.request_id == 0, "trajeto e conclusão factual " + key)
	var previous: Dictionary = life.last_autonomous_decisions[actor.actor_id]
	check(await until(func(): return not is_same(previous, life.last_autonomous_decisions[actor.actor_id]), 1.5) \
			and hints.wish.is_empty() and life.memories.generation == 0 and life.experiences.generation == 0,
			"nova decisão sem repetir indicação ou registrar jogo compartilhado " + key)

func rest_and_cancel() -> void:
	await setup()
	acacia.brain.fatigue = 0.86
	acacia.remaining = 0.0
	await settle()
	await push_click(aim("princess"))
	await settle()
	check(acacia.activity == "rest" and acacia.brain.scorer.factors.keys() == ["rest"] \
			and decisions.back().cause == "resting" and life.request_label.text.contains("Estou descansando") \
			and not ui.open_now(), "descanso prioritário e recusa de Acácia")
	await capture("descanso")
	favo.brain.fatigue = 0.82
	await push_click(aim("pet"))
	await settle()
	check(decisions.back().cause == "needs_rest" and life.request_badge.form == "resting" \
			and life.request_badge.visible and not ui.open_now(), "gesto silencioso de descanso de Favo")
	await capture("favo-pausa")
	await setup()
	acacia.position = Vector3(-2.65, 0.02, -0.35)
	await settle()
	acacia.remaining = 0
	await settle()
	var before: float = life.flower_interests.princess.weight
	var started := life.observer == acacia and life.visiting_flowers
	await escape()
	check(started and not life.observer and not acacia.partnered and hints.wish.is_empty() \
			and terminals.back().outcome == "cancelled" and life.memories.generation == 0 \
			and life.flower_interests.princess.weight == before, "Esc durante percurso sem memória ou reforço")

func alternative(mode: String) -> void:
	await setup()
	var pet := mode in ["ignorar", "aceitar", "indisponível"]
	var actor := favo if pet else acacia
	var toy := "ring" if pet else "ball"
	favo.position = Vector3(3.2, 0.02, -0.6)
	acacia.position = Vector3(2.75, 0.02, 1.4)
	life.cooldown = 0
	# Separate the two silhouettes before clicking through the real picking ray.
	if pet:
		view.orbit(Vector2(160, 0))
	actor.company = 0.04
	await settle()
	var rng := actor.rng.state
	var draw := actor.brain.scorer.random.state
	await push_click(aim(String(actor.actor_id)))
	await settle()
	await wait_signal()
	var offered: bool = decisions.size() == 1 and decisions[0].decision == "refused" \
			and decisions[0].cause == "company_interest" and decisions[0].id == "company" \
			and ui.invited == actor and ui.pet_offer == pet and not ui.alternative.is_empty() \
			and hints.caption.contains(ui.alternative) and life.offer(toy, actor, false).cause == "eligible" \
			and life.player_requests.is_empty() and not life.character_play.active() \
			and actor.rng.state == rng and actor.brain.scorer.random.state == draw
	check(offered, "recusa real, alternativa opcional sem sorteio extra " + mode)
	if not offered:
		print("QA_P7 diagnóstico ", decisions, " oferta=", life.offer(toy, actor, false), " cartão=", ui.open_now())
		return
	if mode in ["fechar", "ignorar"]:
		await capture("alternativa-" + String(actor.actor_id))
	match mode:
		"fechar":
			await escape()
			await push_click(aim("princess"))
			await settle()
		"ignorar":
			await until(func(): return not ui.open_now(), ui.WAIT + 1.0)
		"cansaço":
			actor.brain.fatigue = 0.8
			await settle()
		"indisponível":
			life.ring_cooldown = 5.0
			await settle()
		"aceitar":
			check(await play_toy(toy, ui.pet_accept) and life.memories.generation == 1 \
					and life.memories.history.pet[0].fact == "slid_ring", "clique explícito e um fato após o deslizamento")
			return
	await until(func(): return life.active_seconds > 10.5, 11)
	check(not ui.open_now() and not life.character_play.active() and life.player_requests.is_empty() \
			and life.memories.generation == 0 and life.experiences.generation == 0 \
			and decisions.all(func(t): return t.decision == "refused"), "sem insistência ou crédito " + mode)

func synthetic() -> void:
	await setup()
	var actor := acacia
	life.ring_cooldown = INF
	life.environment_retry = {"puddle": INF}
	life.flower_cooldown = INF
	var context := {}
	var experience := {}
	var baseline := {}
	var scorer := actor.brain.scorer
	for n in 50:
		actor.position = Vector3(2.75, 0.02, 2.05 - n * 0.055)
		actor.brain.memory.ages = {"ball": 3}
		var state := actor.rng.state
		context = life.decision_context(actor)
		actor.rng.state = state
		var native := scorer.choose(context.snapshot, context.options, actor.brain.memory, context.weights)
		if native and native.id in ["explore", "ball"] and scorer.factors.has("ball") and scorer.factors.has("explore") \
				and absf(scorer.factors.explore.total - scorer.factors.ball.total) < 0.009:
			experience = {"final": native.id, "reason": "sem_evidência"}
			baseline = life.wishes.choose(actor, context, experience)
			break
	check(not baseline.is_empty(), "dois candidatos reais próximos para resposta sintética offline")
	if baseline.is_empty():
		return
	var target := "explore" if baseline.id == "ball" else "ball"
	var draw := scorer.random.state
	print("QA_P7 SINTÉTICO desligado=", baseline, " proposta=", target, " fatores=", scorer.factors)
	for mode in ["inválido", "fora", "timeout", "válido"]:
		life.wishes.adapter = func(sent: Dictionary):
			if mode == "timeout":
				OS.delay_msec(Contract.TTL_MS + 1)
			if mode == "inválido":
				return "{"
			return JSON.stringify({"version": 1, "ticket": sent.ticket, "id": "rest" if mode == "fora" else target})
		var answer := life.wishes.choose(actor, context, experience)
		var expected: String = {"inválido": "formato", "fora": "id_inelegível", "timeout": "expirado", "válido": "aceito"}[mode]
		check(answer.get("suggestion") == expected and answer.id == (target if mode == "válido" else baseline.id) \
				and scorer.random.state == draw, "SINTÉTICO " + mode + " " + str(answer))
	life.wishes.adapter = Callable()
	check(life.wishes.choose(actor, context, experience) == baseline, "desligado idêntico após replay")
	var sent := life.wishes.binding(actor, ["ball", "explore"])
	sent.sent_ms = 1000
	var raw := JSON.stringify({"version": 1, "ticket": sent.ticket, "id": target})
	for field in ["actor", "revision", "session"]:
		var current := sent.duplicate(true)
		current[field] = "alterado"
		var reply := Contract.resolve("online", raw, sent, current, baseline.id, 1100)
		check(reply.value == baseline.id and reply.reason == "contexto_mudou", "SINTÉTICO vínculo " + field)

func remembered_choice() -> void:
	await meeting()
	if not check_observation():
		return
	await setup()
	life.ring_cooldown = INF
	life.environment_retry = {"puddle": INF}
	life.flower_cooldown = INF
	await until(func(): return life.active_seconds >= 6.0, 7)
	var seq: int = life.memories.history.pet.back().seq
	var scorer := favo.brain.scorer
	var matched := false
	# Locate an actual close call, preserving the same route draw for decide().
	for n in 64:
		favo.position = Vector3(2.75, 0.02, 2.05 - n * 0.055)
		favo.brain.memory.ages = {"ball": 3}
		var state := favo.rng.state
		var context := life.decision_context(favo)
		favo.rng.state = state
		var native := scorer.choose(context.snapshot, context.options, favo.brain.memory, context.weights)
		if not native or native.id != "ball" or not scorer.factors.has("explore"):
			continue
		var gap: float = scorer.factors.ball.total - scorer.factors.explore.total
		if gap <= 0.0 or gap >= life.wishes.MEMORY_MARGIN:
			continue
		life.decide(favo)
		var decision: Dictionary = life.last_autonomous_decisions.pet
		print("QA_P7 memória seq=", seq, " base=", decision.experience.base, " desempate=", decision.wish)
		matched = decision.experience.base == "ball" and decision.wish.get("seq") == seq \
				and decision.wish.id == "explore" and life.wishes.observation("pet") == 0 \
				and favo.state == &"walk" and not ui.open_now()
		break
	check(matched, "fato P6 real e reaberto desempata uma vez entre rotas nativas")

func check_observation() -> bool:
	var valid: bool = d.shared == 1 and not life.memories.history.pet.is_empty() \
			and life.memories.history.pet.back().fact == "observed_together"
	check(valid, "observação confirmada pelo botão junto a Favo")
	return valid
