extends "res://tests/movimento_qa.gd"

var breeze: Life.PetalCurrent
var pool: Life.PetalCurrent.Petals
var seen_reactions := {}

func run() -> void:
	root.size = Vector2i(960, 540)
	graphical = DisplayServer.get_name() != "headless"
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	var mode := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA")
	hints = life.hints
	breeze = life.current
	pool = breeze.petals
	await settle()
	check(life.isolated_profile() and not pool.active() and pool.multimesh.visible_instance_count == pool.quantidade(), "início sem corrente")
	if mode == "livre":
		await free_session()
	else:
		await unavailable()
	print("CORRENTE ", mode, " fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func activate() -> bool:
	await push_click(aim("flowers"))
	await settle()
	if life.pending_object != "flowers" or not breeze.button.is_visible_in_tree() or breeze.button.disabled:
		check(false, "botão contextual")
		return false
	await shot("02-canteiro")
	await click(breeze.button)
	await settle()
	check(not life.invite_picker.visible and pool.active(), "clique no canteiro e ação sem pedido")
	return pool.active()

func free_session() -> void:
	# Only viewport input. No scene edits, invitations, seed changes or decisions from QA.
	await until(func(): return life.active_seconds >= 1.8, 3)
	await shot("01-ilha")
	check(hints.seen("flowers") and hints.marks.flowers.visible, "canteiro visível na abertura")
	if not await activate():
		return
	var origin := view.global_transform
	var shots := {1.5:"03-brisa", 3.8:"04-corrente", 6.7:"05-descida", 8.6:"06-pouso", 16.0:"07-margem", 60.0:"08-permanencia"}
	var walked_at := -1.0
	var safe := true
	var stable := true
	var max_count := 0
	while life.active_seconds < 205.0:
		await physics_frame
		max_count = maxi(max_count, pool.multimesh.visible_instance_count)
		if pool.active() and not shots.is_empty() and pool.elapsed >= shots.keys()[0]:
			var t: float = shots.keys()[0]
			await shot(shots[t])
			shots.erase(t)
		if walked_at < 0.0 and pool.elapsed > 9.0:
			check(origin.is_equal_approx(view.global_transform), "sem câmera automática")
			if ui.open_now():
				await escape()
			await keypress(KEY_C)
			walked_at = life.active_seconds
			print("CORRENTE rota ", breeze.path)
		if not breeze.path.is_empty():
			var ground = acacia.terrain.ground_paths()
			safe = safe and ground.heights.has(ground.cell_at(view.focus))
		for actor: Actor in life.actors:
			if actor.activity == "petals" or breeze.watching.has(actor.actor_id):
				var phase := String(actor.state)
				var key := String(actor.actor_id) + "-" + phase
				stable = stable and actor.available() and not actor.partnered and actor.activity_origin == "autonomous"
				if not seen_reactions.has(key) and absf(actor.pose.petal_pitch) > 0.1:
					seen_reactions[key] = life.active_seconds
					print("CORRENTE reação ", key, " t=", life.active_seconds, " local=", actor.position, " escolha=", life.last_autonomous_decisions[actor.actor_id])
					await shot("09-" + key)
		if not seen_reactions.has("fala") and mirante.morning_hint.visible and "boiando" in mirante.morning_hint.text:
			seen_reactions.fala = life.active_seconds
			check(pool.landed() and breeze.watching.has(&"princess"), "fala factual após pouso")
			await shot("10-comentario")
	check(breeze.walked and safe and view.focus.distance_to(life.puddle.position) < 2.5, "caminhada por terra até a margem")
	check(stable and shots.is_empty() and max_count == 24 and not pool.active(), "ciclo completo, limite e elegibilidade")
	print("CORRENTE livre t=", life.active_seconds, " reações=", seen_reactions, " terminais=", terminals.filter(func(e): return e.id == "petals"))
	await keypress(KEY_R)
	await settle()
	check(origin.is_equal_approx(view.global_transform), "recentrar após caminhada")

func unavailable() -> void:
	# Controlled eligibility and repeatability only. Never count these as spontaneous.
	print("CORRENTE fonte=", "MultiMesh" if graphical else "transformações calculadas (sem renderização)")
	for actor: Actor in life.actors:
		actor.start_individual("rest", actor.position, 220.0, "autonomous")
	await settle()
	var mesh := pool.multimesh
	var wind = life.get_node("../FirstLife/VentoNaturalP1")
	var initial := life.request_serial
	for cycle in 2:
		if not await activate():
			return
		await push_click(aim("flowers"))
		await settle()
		check(breeze.button.is_visible_in_tree() and breeze.button.disabled, "sem relançamento durante a corrente")
		await escape()
		var last := PackedVector3Array()
		var ok := true
		var max_step := 0.0
		var still := true
		var gust := 0.0
		var start := life.active_seconds
		while pool.active() and life.active_seconds - start < 80.0:
			await process_frame
			gust = maxf(gust, wind.stream_strength)
			ok = ok and pool.multimesh == mesh and mesh.instance_count == 24 and mesh.visible_instance_count <= 24
			for actor: Actor in life.actors:
				still = still and actor.state == &"rest" and actor.pose.petal_pitch == 0.0 and actor.pose.petal_yaw == 0.0
			if pool.elapsed < 0.33 or pool.elapsed > 73.0:
				continue
			for i in pool.GROUP:
				# The dummy rendering server does not retain MultiMesh transforms.
				var tr := mesh.get_instance_transform(pool.LIMITE - pool.GROUP + i) if graphical else pool.stream_sample(i)
				if last.size() <= i:
					last.append(tr.origin)
					ok = ok and tr.origin.distance_to(pool.source) < 0.45
				max_step = maxf(max_step, tr.origin.distance_to(last[i]))
				last[i] = tr.origin
				if pool.landed():
					ok = ok and tr.origin.distance_to(pool.landing) <= 0.76 and tr.basis.x.length() > 0.16
				elif pool.elapsed > 3.8 and pool.elapsed < 4.1:
					ok = ok and tr.origin.y > 1.4
		print("CORRENTE ciclo=", cycle, " passo_m=", max_step, " duração=", life.active_seconds-start, " vento=", gust)
		check(ok and last.size() == 16 and max_step < 0.10 and max_step > 0.01 and gust > 0.99 and wind.stream_strength == 0.0, "16 trajetórias contínuas, rajada e concentração por 65 s")
		check(still and not pool.active() and mesh.visible_instance_count == pool.quantidade() and breeze.visited.is_empty(), "descanso preservado e retorno à copa")
	check(life.request_serial == initial and life.memories.generation == 0 and life.experiences.generation == 0, "sem convite ou escrita nos históricos")
	await eligibility()

func eligibility() -> void:
	# Prepared positions for inspecting options only. Do not start a reaction.
	await setup()
	breeze = life.current
	pool = breeze.petals
	favo.position = Vector3(-1.85, 0.02, 3.2)
	# Keep the ray to the bed clear in this prepared scene.
	acacia.position = Vector3(-3.95, 0.02, 0.55)
	await settle()
	var options := {}
	breeze.suggest(favo, options)
	check(options.is_empty() and not pool.active(), "nova cena sem estímulo anterior")
	if not await activate():
		return
	await until(func(): return pool.elapsed > 0.55, 1.0)
	for actor: Actor in life.actors:
		var context := life.decision_context(actor)
		var candidates: Array = context.options.filter(func(option): return option.id == "petals")
		check(candidates.size() == 1 and candidates[0].eligible(context.snapshot) and candidates[0].category == "flowers"
				and actor.dry(context.choices.petals, actor.body.radius) and not actor.route_to(context.choices.petals).is_empty()
				and actor.activity == "", "opção nativa sem iniciar caminhada " + String(actor.actor_id))
		actor.brain.fatigue = 0.72
		breeze.suggest(actor, options)
		check(options.is_empty(), "fadiga impede sugestão " + String(actor.actor_id))
		actor.brain.fatigue = 0.08
		actor.brain.curiosity = 0.15
		breeze.suggest(actor, options)
		check(options.is_empty(), "pouca curiosidade " + String(actor.actor_id))
	await keypress(KEY_C)
	await until(func(): return pool.elapsed > 1.4, 1.2)
	var here: Vector3 = view.focus
	await keypress(KEY_C)
	await settle()
	check(breeze.path.is_empty() and here.distance_to(view.focus) < 0.08 and pool.active(), "interromper caminhada preserva a brisa")
	await keypress(KEY_R)
	await settle()
	check(view.focus.is_equal_approx(view.initial_focus), "R preservado")
