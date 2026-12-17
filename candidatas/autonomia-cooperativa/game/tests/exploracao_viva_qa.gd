extends "res://tests/ilha_viva_qa.gd"

const Exploration := preload("res://world/living_exploration.gd")
const Ground := preload("res://world/island_ground.gd")

var mirante: Node
var terrain: Node3D
var events: Array[Dictionary] = []


func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await open_island():
		quit(2)
		return
	check(OS.get_name() == "Windows" and Engine.get_version_info().string.begins_with("4.7.2"), "Windows / Godot 4.7.2")
	check(life.experiences.generation == 0 and life.experiences.status == "novo", "perfil isolado vazio")
	await spontaneous()
	if await open_island():
		await focused_interruptions()
	if await open_island():
		await unavailable_routes()
	if await open_island():
		await accepted_invite(favo)
	if await open_island():
		await accepted_invite(acacia)
	if await open_island():
		print("QA_P3 regressões de controles, bola, argola, Mirante e preferências")
		await morning()
		check(life.experiences.generation == 4, "quatro brincadeiras reais gravadas no perfil do ensaio")
	print("QA_P3 fim falhas=", failures)
	quit(0 if failures == 0 else 1)


func open_island() -> bool:
	if change_scene_to_file(Main) != OK:
		check(false, "abertura da ilha")
		return false
	await scene_changed
	life = current_scene.get_node("MiniLife")
	mirante = current_scene.get_node("MiranteVivo")
	terrain = current_scene.get_node("Terrain")
	if not life.isolated_profile() or not life.exploration:
		check(false, "perfil de teste e Exploração Viva disponíveis")
		return false
	events.clear()
	ui = life.acacia_invites
	acacia = life.actors[0]
	favo = life.actors[1]
	ball_home = life.ball.position
	life.exploration.event_logged.connect(func(event: Dictionary): events.append(event))
	life.interaction_finished.connect(func(event: Dictionary): terminals.append(event))
	life.experience_recorded.connect(func(entry: Dictionary): recorded.append(entry))
	life.ball_contact.connect(func(actor: StringName, _point: Vector3):
		if actor == &"princess":
			contacts += 1)
	terminals.clear()
	recorded.clear()
	contacts = 0
	return true


func spontaneous() -> void:
	print("QA_P3 partida normal sem entradas")
	var samples := {}
	var completed := {}
	var cursor := 0
	var camera: Camera3D = current_scene.get_node("Camera3D")
	var camera_before := camera.global_transform
	var radius: float = terrain.radius * Exploration.P1_REACH
	while life.active_seconds < 260.0 and completed.size() < 2:
		await physics_frame
		for actor: Actor in life.actors:
			if not actor.exploring:
				continue
			var outing: Dictionary = life.exploration.outings[actor.actor_id]
			var serial: int = outing.serial
			var data: Dictionary = samples.get_or_add(serial, {"last": actor.position, "distance": 0.0,
				"max_step": 0.0, "outside": 0, "outside_supported": 0, "unsafe": 0,
				"speech": false, "gesture": false})
			var step: float = actor.position.distance_to(data.last)
			data.distance += step
			data.max_step = maxf(data.max_step, step)
			data.last = actor.position
			if Actor.flat(actor.position).length() > radius:
				data.outside += 1
				if actor.is_on_floor():
					data.outside_supported += 1
			if step > 0.001 and (actor.position.y < -0.12 or not life.exploration.ground.heights.has(Ground.cell_at(actor.position))):
				data.unsafe += 1
			if actor.actor_id == &"princess" and mirante.exploration_line:
				data.speech = mirante.bubble.visible and mirante.bubble.text == "Cheguei à encosta %s." % outing.region
			if actor.actor_id == &"pet" and mirante.exploration_gesture \
					and absf(mirante.favo_visual.rotation.x - mirante.visual_rest) > 0.20:
				data.gesture = true
		while cursor < events.size():
			var event := events[cursor]
			cursor += 1
			if event.evento == "conclusao" and not completed.has(event.ator):
				completed[event.ator] = event
	check(completed.size() == 2, "Acácia e Favo completaram em partida normal")
	for id: String in completed:
		var terminal: Dictionary = completed[id]
		var serial: int = terminal.passeio
		var data: Dictionary = samples[serial]
		var outing := events.filter(func(event: Dictionary): return event.passeio == serial)
		var choice: Dictionary = outing[1]
		var stop: Dictionary = outing.filter(func(event: Dictionary): return event.evento == "parada")[0]
		var destination := Vector3(choice.destino[0], choice.destino[1], choice.destino[2])
		var home := Vector3(terminal.posicao[0], 0, terminal.posicao[2])
		check(outing[0].evento == "inicio" and outing[0].origem == "espontânea"
				and data.outside_supported > 60 and destination.length() > radius + acacia.body.radius + Ground.CLEARANCE
				and data.max_step < 0.15 and data.unsafe == 0, id + " caminhou no terreno novo com apoio")
		check((data.speech and stop.expressao == "fala" and not stop.fala.is_empty()) if id == "princess"
				else (data.gesture and stop.expressao == "gesto" and stop.fala.is_empty()),
				id + " exibiu a expressão correspondente")
		check(home.distance_to(mirante.lookout.position) <= mirante.LOOKOUT_RADIUS
				and outing[-2].evento == "chegada_mirante", id + " voltou caminhando ao Mirante")
		print("QA_P3 passeio ", id, " ", JSON.stringify(data), " destino=", destination, " volta=", home)
	if completed.size() == 2:
		var acacia: Dictionary = completed.princess
		var favo: Dictionary = completed.pet
		check(acacia.regiao != favo.regiao and samples[acacia.passeio].distance > samples[favo.passeio].distance,
				"rotas distintas, percurso de Acácia mais longo")
		# Favo can now be the last to arrive. Observe the next autonomous
		# completion before inspecting the terminal sequence, in either order.
		var serial := 0
		for event: Dictionary in terminals:
			if event.actor == &"pet" and event.id == Exploration.ACTIVITY and event.outcome == "completed":
				serial = event.serial
		await until(func(): return terminals.any(func(e): return e.actor == &"pet" and e.origin == "autonomous" and e.outcome == "completed" and e.serial > serial and e.id != Exploration.ACTIVITY), 70.0)
		var favo_finished := false
		var favo_resumed := false
		for event: Dictionary in terminals:
			if event.actor != &"pet" or event.origin != "autonomous" or event.outcome != "completed":
				continue
			if event.id == Exploration.ACTIVITY:
				favo_finished = true
			elif favo_finished:
				favo_resumed = true
		check(favo_resumed, "Favo voltou a concluir atividades da rotina")
	check(life.experiences.generation == 0, "nenhuma brincadeira fictícia registrada")
	check(camera.global_transform.is_equal_approx(camera_before), "a câmera ficou sob controle do jogador")
	print("QA_P3 catálogo ", life.exploration.catalog)


func focused_interruptions() -> void:
	print("QA_P3 casos preparados de descanso e ações do jogador")
	var rested := {}
	var player := {}
	# Exercise each interruption on its own autonomous outings. An early
	# rest changes subsequent choices, so do not require a second outing
	# by the same character on the same clock.
	var limit := life.active_seconds + 180.0
	while life.active_seconds < limit and rested.size() < 2:
		await physics_frame
		for actor: Actor in life.actors:
			if not actor.exploring or actor.state != &"walk":
				continue
			var id := actor.actor_id
			var serial: int = life.exploration.outings[id].serial
			var before := actor.position
			if not rested.has(id):
				print("QA_P3 prepara necessidade forte para ", id, " no passeio ", serial)
				actor.brain.fatigue = 0.82
				await physics_frame
				await physics_frame
				var proper_rest := actor.state == &"rest" and actor.activity == "rest" \
						and not actor.exploring and Actor.flat(actor.position - before).length() < 0.10
				check(proper_rest and has_event(serial, "interrupcao", "descanso"), String(id) + " descansou onde estava")
				rested[id] = true
	check(life.experiences.generation == 0, "descanso sem crédito")
	if not await open_island():
		return
	limit = life.active_seconds + 180.0
	while life.active_seconds < limit and player.size() < 2:
		await physics_frame
		for actor: Actor in life.actors:
			if not actor.exploring or actor.state != &"walk":
				continue
			var id := actor.actor_id
			var serial: int = life.exploration.outings[id].serial
			if not player.has(id) and not ui.open_now() and not life.observer and life.phase == &"livre" \
					and not life.character_play.active():
				var event := InputEventKey.new()
				event.physical_keycode = KEY_ESCAPE
				event.pressed = true
				root.push_input(event)
				await physics_frame
				check(not actor.exploring and has_event(serial, "interrupcao", "jogador"),
						String(id) + " entregou o controle ao jogador com Esc")
				player[id] = true
	check(rested.size() == 2 and player.size() == 2, "dois casos de descanso e dois de ação do jogador executados")
	check(life.experiences.generation == 0, "interrupções não gravaram brincadeira")


func unavailable_routes() -> void:
	print("QA_P3 casos preparados de destino inválido, retorno e ausência de rota")
	var invalid := false
	var blocked := false
	var deadline := life.active_seconds + 150.0
	while life.active_seconds < deadline and not (invalid and blocked):
		await physics_frame
		for actor: Actor in life.actors:
			if not actor.exploring or actor.state != &"walk":
				continue
			var outing: Dictionary = life.exploration.outings[actor.actor_id]
			var serial: int = outing.serial
			var navigation := life.exploration.ground
			if not invalid:
				var target_cell := Ground.cell_at(outing.point)
				var height: float = navigation.heights[target_cell]
				print("QA_P3 retira a célula do destino selecionado no passeio ", serial)
				navigation.heights.erase(target_cell)
				var handled := await until(func(): return has_event(serial, "destino_indisponivel"), 2.0)
				navigation.heights[target_cell] = height
				var choices := events.filter(func(event: Dictionary): return event.passeio == serial and event.evento == "escolha")
				var substituted: bool = choices.size() == 2 and choices[0].destino != choices[1].destino
				check(handled and substituted, "destino inválido foi trocado por escolha nativa")
				invalid = true
				break
			if has_event(serial, "destino_indisponivel") or outing.phase != "ida":
				continue
			var old_heights: Dictionary = navigation.heights
			var from := actor.position
			var nearby := Ground.cell_at(from)
			var target := Ground.cell_at(outing.point)
			print("QA_P3 isola a célula atual e mantém a célula do destino no passeio ", serial)
			navigation.heights = {nearby: old_heights[nearby], target: old_heights[target]}
			var ended := await until(func(): return not actor.exploring, 3.0)
			navigation.heights = old_heights
			check(ended and has_event(serial, "rota_bloqueada") and has_event(serial, "retorno_sem_rota")
					and has_event(serial, "interrupcao", "sem_rota_de_volta") and actor.position.distance_to(from) < 0.45,
					"rota inválida termina no chão quando o Mirante está inacessível")
			blocked = true
			break
	check(invalid and blocked, "dois casos de navegação executados")
	check(life.experiences.generation == 0, "falhas de rota não gravaram brincadeira")


func accepted_invite(actor: Actor) -> void:
	var id := actor.actor_id
	print("QA_P3 caso preparado de convite aceito durante a saída de ", id)
	var eligible := await until(func(): return actor.exploring and not ui.open_now() \
			and life.offer("explore", actor, true, true).cause == "eligible", 240.0)
	if not eligible:
		check(false, String(id) + " teve oportunidade para convite durante a saída")
		return
	var camera: Camera3D = current_scene.get_node("Camera3D")
	var pick: Area3D = life.get_node("ExplorePick")
	var serial: int = life.exploration.outings[id].serial
	await push_click(camera.unproject_position(pick.global_position))
	var opened := await until(func(): return life.invite_picker.visible, 1.0)
	var picked := opened and life.pending_hit == "ExplorePick"
	if picked:
		var choice := "Acacia" if id == &"princess" else "Favo"
		await click(life.get_node("Status/InvitePicker/Row/Choices/" + choice))
		await physics_frame
		await physics_frame
	check(picked and not actor.exploring and actor.activity == "explore"
			and actor.activity_origin == "player" and has_event(serial, "interrupcao", "convite_aceito"),
			String(id) + " aceitou o convite pelo seletor durante a saída")


func has_event(serial: int, name: String, reason := "") -> bool:
	return events.any(func(event: Dictionary): return event.passeio == serial and event.evento == name \
			and (reason.is_empty() or event.get("motivo") == reason))


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("QA_P3 ", "PASS " if condition else "FAIL ", message)
