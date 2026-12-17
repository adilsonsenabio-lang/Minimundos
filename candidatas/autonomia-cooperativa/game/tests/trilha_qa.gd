extends "res://tests/petalas_qa.gd"

const Trail := Life.PetalCurrent.Trail

func run() -> void:
	root.size = Vector2i(960, 540)
	graphical = DisplayServer.get_name() != "headless"
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	hints = life.hints
	await settle()
	check(life.isolated_profile() and await solo_view(), "Mirante como primeira escolha")
	await escape()
	await keypress(KEY_R)
	await setup()
	breeze = life.current
	pool = breeze.petals
	acacia.position = Vector3(-3.95, 0.02, 0.55)
	await settle()
	for actor: Actor in life.actors:
		actor.start_individual("rest", actor.position, 240.0, "autonomous")
	var serial := life.request_serial
	if await begin_cycle():
		await keypress(KEY_C)
		await until(func(): return breeze.walked, 7.0)
		await settle()
		check(breeze.walked and count_marks() == 3, "três marcas também na margem")
		await shot("01-margem")
		await route(0, 2, "02")
		check(favo.state == &"rest" and acacia.state == &"rest" and favo.pose.petal_gesture == 0, "sozinho com ambos descansando")
		await until(func(): return not pool.active(), 78.0)
		check(not pool.active() and count_marks() == 0 and pool.trail.state == Trail.State.COMPLETED, "fim da corrente sem prorrogação")
		await keypress(KEY_R)
		await settle()
		if await begin_cycle():
			favo.start_individual("explore", Vector3(-1.35, 0, 1.35), 0, "autonomous")
			await settle()
			var goal := favo.destination
			await route(2, 0, "03")
			check(favo.activity == "explore" and favo.destination == goal and favo.pose.petal_gesture == 0, "Favo ocupado segue a própria rota")
			favo.start_individual("rest", favo.position, 200.0, "autonomous")
		await skip_to_fade()
		if await begin_cycle():
			await route(0, 1, "04")
		await skip_to_fade()
		if await begin_cycle():
			await touch_mark(1)
			await escape()
			check(cancelled() and breeze.path.is_empty() and pool.landed(), "Esc cancela só a trilha")
			await settle()
			check(sample(0).is_equal_approx(pool.stream_point(0)), "pouso restaurado no mesh")
		await skip_to_fade()
		if await begin_cycle():
			await touch_mark(2)
			pool.elapsed = pool.FLIGHT + pool.STAY - 2.0
			await settle()
			check(cancelled() and pool.landed(), "prazo insuficiente sem falsa conclusão")
		await skip_to_fade()
		if await begin_cycle():
			await touch_mark(0)
			await touch_mark(1)
			check(await solo_view() and cancelled(), "Mirante interrompe fechamento")
			await escape()
			check(not mirante.watching and life.player_requests.is_empty(), "saída livre do Mirante")
	print("TRILHA pedidos=", life.request_serial - serial, " decisões=", decisions, " gerações=", [life.memories.generation, life.experiences.generation])
	check(life.request_serial == serial and life.memories.generation == 0 and life.experiences.generation == 0, "sem pedido, crédito ou memória")
	await visitors()
	print("TRILHA fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func cancelled() -> bool:
	return pool.trail.state == Trail.State.CANCELLED and count_marks() == 0

func count_marks() -> int:
	return breeze.marks.filter(func(label): return label.visible).size()

func begin_cycle() -> bool:
	if not await activate():
		return false
	check(count_marks() == 0 and not pool.marks_open() and pool.trail.first == -1 and pool.trail.second == -1, "reinício limpo em voo")
	await until(func(): return pool.landed(), 9.0)
	await settle()
	check(count_marks() == 3, "três marcas no pouso")
	return true

func skip_to_fade() -> void:
	# Subsequent fixtures skip only the idle remainder of the same cycle.
	pool.elapsed = pool.FLIGHT + pool.STAY
	await until(func(): return not pool.active(), 3.0)
	await settle()

func touch_mark(i: int) -> void:
	var point := view.unproject_position(breeze.bank_point(i))
	await move_pointer(point)
	check(breeze.marks[i].visible and breeze.aim_mark(point) == i and "trilha" in hints.caption.to_lower(), "mira na marca " + str(i))
	await push_click(point)
	await settle()

func sample(i: int) -> Vector3:
	return pool.multimesh.get_instance_transform(pool.LIMITE - pool.GROUP + i).origin if graphical else pool.stream_point(i)

func route(a: int, b: int, code: String) -> void:
	var before := view.global_transform
	await touch_mark(a)
	var trail := pool.trail
	check(trail.first == a and count_marks() == 2, "primeiro ponto " + str(a))
	await push_click(view.unproject_position(breeze.bank_point(a)))
	await settle()
	check(trail.second == -1 and not life.invite_picker.visible, "repetição não avança")
	await until(func(): return pool.elapsed - trail.start > 1.15, 1.4)
	check(sample(0).distance_to(pool.landing + Trail.BANK[a]) < 0.02 and sample(6).distance_to(pool.landing) < 0.76, "primeira onda no alvo")
	await shot(code + "-ida")
	await touch_mark(b)
	check(trail.second == b and count_marks() == 0, "fechamento via " + str(b))
	await until(func(): return pool.elapsed - trail.turn > 1.81, 2.0)
	check(sample(0).distance_to(pool.landing + Trail.BANK[a]) < 0.02 and sample(6).distance_to(pool.landing + Trail.BANK[b]) < 0.02, "extremos reais da curva " + str([a,b]))
	await shot(code + "-curva")
	await until(func(): return pool.elapsed - trail.turn > 3.03, 1.5)
	var radius := 0.0
	for i in pool.GROUP:
		radius = maxf(radius, sample(i).distance_to(pool.landing))
	check(radius < 0.31, "dezesseis reunidas no pouso")
	await shot(code + "-pouso")
	await until(func(): return not trail.pending(), 1.0)
	await settle()
	check(trail.state == Trail.State.COMPLETED and pool.landed() and before.is_equal_approx(view.global_transform), "conclusão sem captura da câmera")

func visitors() -> void:
	await setup()
	breeze = life.current
	pool = breeze.petals
	acacia.position = Vector3(-3.85, 0.02, 1.55)
	favo.position = Vector3(-1.85, 0.02, 3.2)
	life.environment_retry = {"puddle": INF, "ball": INF}
	life.ring_cooldown = INF
	await settle()
	if not await begin_cycle():
		return
	favo.brain.fatigue = 0.72
	check(not life.decision_context(favo).choices.has("petals"), "Favo cansado")
	favo.brain.fatigue = 0.08
	await touch_mark(0)
	for actor: Actor in [favo, acacia]:
		actor.brain.memory.ages = {"explore": 0}
		life.decide(actor)
		print("TRILHA preparado ", actor.actor_id, " ", life.last_autonomous_decisions[actor.actor_id])
		check(actor.activity == "petals", "escolha nativa preparada " + str(actor.actor_id))
	var both := await until(func(): return favo.pose.petal_gesture > 0.1 and acacia.pose.petal_gesture > 0.1, 5.0)
	check(both and pool.trail.second == -1, "gestos sem tocar a segunda marca")
	await shot("05-gestos")
	await escape()
	check(cancelled() and favo.pose.petal_gesture == 0 and acacia.pose.petal_gesture == 0, "gestos liberados ao cancelar")
	check(life.memories.generation == 0 and life.experiences.generation == 0, "investigação sem memória")
