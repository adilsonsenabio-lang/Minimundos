extends "res://tests/exploracao_viva_qa.gd"

const Discoveries := preload("res://world/shared_discoveries.gd")

var d: Discoveries
var trace: Array[Dictionary] = []
var view: Camera3D


func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	check(OS.get_name() == "Windows" and Engine.get_version_info().string.begins_with("4.7.2"), "Windows / Godot 4.7.2")
	check(life.experiences.generation == 0 and life.experiences.status == "novo", "perfil descartável vazio")
	await natural()
	await interference()
	print("QA_P4 fim falhas=", failures)
	quit(0 if failures == 0 else 1)


func fresh() -> bool:
	if not await open_island():
		return false
	view = current_scene.get_node("Camera3D")
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA") == "descobertas":
		wide_view()
	d = life.discoveries
	trace.clear()
	d.event_logged.connect(func(entry: Dictionary): trace.append(entry))
	return true


# The initial composition now frames the clearing. Use the mouse wheel to
# include distant shelves before testing the guides and camera stability.
func wide_view() -> void:
	for i in 6:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		root.push_input(wheel, true)

var samples := {}


func track_steps() -> void:
	for actor: Actor in life.actors:
		var sample: Dictionary = samples.get_or_add(actor.actor_id, {"last": actor.position, "step": 0.0, "unsafe": 0, "distance": 0.0})
		if actor.exploring:
			var distance := actor.position.distance_to(sample.last)
			sample.step = maxf(sample.step, distance)
			sample.distance += distance
			if not life.exploration.ground.heights.has(Ground.cell_at(actor.position)):
				sample.unsafe += 1
		sample.last = actor.position


func natural() -> void:
	print("QA_P4 partida contínua, decisões nativas, respostas pelo viewport")
	var done := {}
	var resumed := {}
	physics_frame.connect(track_steps)
	var initial := view.global_transform
	while life.active_seconds < 720.0 and resumed.size() < 2:
		await physics_frame
		for actor: Actor in life.actors:
			var id := actor.actor_id
			if done.has(id) and actor.activity_origin == "autonomous" and not actor.activity.is_empty() and not resumed.has(id):
				print("QA_P4 rotina ", id, " ", actor.activity, " t=", life.active_seconds)
				resumed[id] = true
		# Seek both guides in one session. Decline duplicate guides and
		# answer toy offers at the previous P7 decision time.
		if ui.open_now() and not ui.discovery_offer and ui.until - life.active_seconds <= ui.WAIT - 9.0:
			await click(ui.pet_decline if ui.pet_offer else ui.decline_button)
			continue
		if d.phase == "convite" and done.has(d.guide.actor_id):
			await click(ui.decline_button)
			continue
		if d.phase == "convite":
			check(life.memories.history.princess.size() + life.memories.history.pet.size() == done.size(), "convite sem novo fato P6")
			var actor := d.guide
			var id := actor.actor_id
			var serial: int = d.fact.passeio
			var original := trace.filter(func(e): return e.evento == "descoberta" and e.passeio == serial)
			var native: bool = events.any(func(e): return e.passeio == serial and e.evento == "inicio" and e.origem == "espontânea")
			check(original.size() == 1 and original[0].apoio and native and has_event(serial, "parada") \
					and life.last_autonomous_decisions[id].action == Discoveries.ACTIVITY, "oferta por descoberta nativa única " + str(id))
			if id == &"pet":
				var nod := await until(func(): return mirante.exploration_gesture and absf(mirante.favo_visual.rotation.x - mirante.visual_rest) > 0.30, 0.8)
				check(nod and trace.back().fala == "", "Favo fez o gesto sem fala")
			else:
				check(ui.question.text.contains(d.fact.regiao), "Acácia citou o destino visitado")
			await wait_signal()
			check(ui.card.visible and not ui.pet_card.visible and not ui.action_button.visible and not life.invite_picker.visible, "somente o convite de descoberta")
			await process_frame
			await click(ui.accept_button)
			check(d.phase == "ida" and not ui.action_button.visible and d.shared == done.size(), "aceitar só inicia a caminhada")
		if d.phase == "encontro" and ui.action_button.visible:
			check(life.memories.history.princess.size() + life.memories.history.pet.size() == done.size(), "chegada sem novo fato P6")
			var guide := d.guide
			var id := guide.actor_id
			var here := guide.position
			var sample: Dictionary = samples[id]
			var point: Vector3 = d.fact.point
			check(life.exploration.supported(guide, point) and sample.step < 0.05 and sample.unsafe == 0 \
					and d.shared == done.size(), "chegou andando ao mesmo ponto, ainda sem participação " + str(id))
			print("QA_P4 passos ", id, " ", JSON.stringify(sample), " alvo=", point)
			await process_frame
			await click(ui.action_button)
			check(d.phase.is_empty() and d.shared == done.size() + 1 and not guide.exploring \
					and guide.position.distance_to(here) < 0.05 and not ui.action_button.visible, "clique de observação concluiu uma vez " + str(id))
			done[id] = true
			check(life.memories.history[String(id)].size() == 1 and life.memories.history[String(id)][0].cell == Ground.id(Ground.cell_at(point)), "observação P6 única no ponto de " + str(id))
	physics_frame.disconnect(track_steps)
	check(done.size() == 2 and d.shared == 2 and resumed.size() == 2, "ambos guiaram e retomaram a autonomia")
	check(initial.is_equal_approx(view.global_transform), "nenhum movimento automático de câmera")
	check(life.experiences.generation == 0 and recorded.is_empty(), "nenhum fato de brincadeira")


func await_outing(offer: bool, seconds: float) -> bool:
	var limit := life.active_seconds + seconds
	while life.active_seconds < limit:
		if (offer and d.phase == "convite") or (not offer and favo.exploring):
			return true
		if ui.open_now() and not ui.discovery_offer and ui.until - life.active_seconds <= ui.WAIT - 9.0:
			await click(ui.pet_decline if ui.pet_offer else ui.decline_button)
		else:
			await physics_frame
	return false

func interference() -> void:
	for mode: String in ["recusa", "silencio", "esc", "afastamento", "cansaco", "caminho", "seletor", "prioridade"]:
		print("QA_P4 caso ", mode, " com oferta nativa em cena nova")
		if not await fresh():
			return
		var prior := life.memories.history.duplicate(true)
		for entries: Array in prior.values():
			for item: Dictionary in entries:
				item.erase("recalled")
		# Let early toy offers run the same course as the continuous outing.
		# Long idle waits otherwise eat the whole observation window.
		var started := await await_outing(false, 300.0)
		check(started and not d.recent.has(favo.actor_id), "partida de Favo não vale como descoberta de Favo")
		if not started or not await await_outing(true, 240.0):
			check(false, "convite disponível para " + mode)
			continue
		var actor := d.guide
		var id := actor.actor_id
		await wait_signal()
		var expires := d.deadline
		var serial: int = d.fact.passeio
		var key := Ground.cell_at(d.fact.point)
		var ground := life.exploration.ground
		await process_frame
		if mode == "recusa":
			check(not d.try_offer(actor) and trace.filter(func(e): return e.evento == "oferta").size() == 1, "sem segunda oferta concorrente")
			await click(ui.decline_button)
			check(ended("recusado") and not ui.open_now(), "recusa libera o personagem")
			# Only remove the time gates, preserving the real record and its consumed region.
			d.next_offer.clear()
			d.free_after = 0.0
			check(not d.try_offer(actor) and not ui.open_now() and d.recent[id].passeio == serial, "região já oferecida não insiste")
		elif mode == "silencio":
			var expired := await until(func(): return not d.guide, ui.WAIT + 1.0)
			check(expired and ended("expirou") and life.active_seconds >= expires and not ui.open_now(), "convite ignorado expirou sozinho")
		elif mode == "prioridade":
			print("QA_P4 preparado: libera Acácia para propor bola pelo componente nativo")
			acacia.finish_individual("cancelled", "qa_setup")
			acacia.wait_here()
			acacia.brain.fatigue = 0.05
			ui.next_at = 0.0
			var proposed: bool = ui.propose(acacia)
			check(not proposed and d.phase == "convite" and ui.invited == actor and ui.card.visible \
					and ui.discovery_offer and not d.try_offer(actor), "oferta aberta não pode ser substituída por bola")
			await click(ui.decline_button)
		else:
			await click(ui.accept_button)
			if d.phase != "ida":
				check(false, "partida guiada para " + mode)
				continue
			var start := actor.position
			await until(func(): return start.distance_to(actor.position) > 0.3, 1.0)
			var before := actor.position
			match mode:
				"esc":
					var pose := view.global_transform
					drag(MOUSE_BUTTON_MASK_RIGHT, Vector2(80, 30))
					await process_frame
					check(not pose.is_equal_approx(view.global_transform) and d.guide == actor, "rotação livre durante a caminhada")
					var escape := InputEventKey.new()
					escape.pressed = true
					escape.physical_keycode = KEY_ESCAPE
					root.push_input(escape)
					await physics_frame
					check(ended("jogador") and actor.position.distance_to(before) < 0.1, "Esc interrompe no lugar")
				"afastamento":
					var reached := await until(func(): return ui.action_button.visible, 30.0)
					check(reached and d.phase == "encontro" and d.shared == 0, "chegada sozinha não compartilha")
					var button_point: Vector2 = ui.action_button.get_global_rect().get_center()
					for i in 7:
						var wheel := InputEventMouseButton.new()
						wheel.button_index = MOUSE_BUTTON_WHEEL_UP
						wheel.pressed = true
						root.push_input(wheel, true)
					drag(MOUSE_BUTTON_MASK_MIDDLE, Vector2(0, 460))
					await physics_frame
					await physics_frame
					check(not d.in_view(actor) and not ui.action_button.visible, "guia fora de quadro não permite observar")
					await push_click(button_point)
					var released := await until(func(): return not d.guide, 11.0)
					check(released and ended("sem_observacao"), "encontro expirou sem observação")
				"cansaco":
					print("QA_P4 preparado: necessidade forte na caminhada")
					actor.brain.fatigue = 0.82
					await physics_frame
					await physics_frame
					check(ended("descanso") and actor.state == &"rest" and actor.position.distance_to(before) < 0.1, "descanso no local")
				"caminho":
					print("QA_P4 preparado: isola a célula do guia sem remover o destino")
					var heights := ground.heights
					var here := Ground.cell_at(before)
					ground.heights = {here: heights[here], key: heights[key]}
					var stopped := await until(func(): return not d.guide, 3.0)
					ground.heights = heights
					check(stopped and ended("rota_bloqueada") and actor.position.distance_to(before) < 0.45, "sem caminho e sem salto")
				"seletor":
					var pick: Area3D = life.get_node("ExplorePick")
					await push_click(view.unproject_position(pick.global_position))
					var opened := await until(func(): return life.invite_picker.visible, 1.0)
					check(opened and ended("seletor") and life.pending_hit == "ExplorePick", "Mirante prevalece sobre o guia")
					life.close_invite()
		var after := life.memories.history.duplicate(true)
		for entries: Array in after.values():
			for item: Dictionary in entries:
				item.erase("recalled")
		check(after == prior, "histórico P6 intacto após " + mode)
		check(not actor.exploring and d.shared == 0 and life.experiences.generation == 0 \
				and not ui.action_button.visible and not life.character_play.pressed, "sem crédito nem ação residual após " + mode)


func ended(reason: String) -> bool:
	return not d.guide and trace.back().evento == "encerrada" and trace.back().motivo == reason


func drag(mask: int, offset: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(230, 265)
	motion.relative = offset
	motion.button_mask = mask
	root.push_input(motion, true)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("QA_P4 ", "PASS " if condition else "FAIL ", message)
