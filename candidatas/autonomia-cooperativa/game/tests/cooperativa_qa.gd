extends "res://tests/interacoes_qa.gd"

const Wire := preload("res://ai/island_transport.gd")
var inbox := {}
var records := {}
var meadow: Node3D

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		print("COOP FAIL ", message)

func capture_packet(packet: Dictionary, reply: Callable, source: String) -> void:
	inbox[packet.actor + source] = {"packet": packet, "reply": reply}

func send(source: String, fields: Dictionary, actor := "princess") -> String:
	var item: Dictionary = inbox[actor + source]
	var data := {"version": 2, "ticket": item.packet.ticket}
	data.merge(fields)
	var msg := {"message": {"content": JSON.stringify(data)}}
	var local := source == "qwen"
	var envelope: Dictionary = msg if local else {"choices": [msg]}
	return item.reply.call(Wire.extract(JSON.stringify(envelope).to_utf8_buffer(), local))

func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	for mode in ["nativa", "qwen", "groq", "ambos", "inversa", "conflito", "veto", "isolamento", "obsoleto"]:
		await exercise_event(mode)
	if records.has("ambos") and records.has("inversa"):
		check(records.ambos == records.inversa, "invariância da ordem")
		check(records.ambos.peak > records.qwen.peak * 1.12, "ritmos físicos distintos")
		check(records.ambos.point.distance_to(records.groq.point) > 0.4, "mudança física de destino")
	print("QA_cooperativa fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func exercise_event(mode: String) -> void:
	await setup()
	inbox.clear()
	meadow = current_scene.get_node("FirstLifeMeadow")
	var plant: Dictionary = meadow.plants[0]
	var center: Vector3 = plant.head.global_position
	acacia.position = Vector3(-0.60, 0.025, -1.55)
	favo.position = Vector3(3.45, 0.025, -1.15)
	if mode == "isolamento":
		favo.position = Vector3(7, 0.025, 6)
		acacia.brain.curiosity = 0.10
	for actor in [acacia, favo]:
		actor.company = 0.25
	await settle()
	var bridge := life.advisers
	if mode != "nativa":
		for source: String in ["qwen", "groq"]:
			bridge.sources[source] = capture_packet.bind(source)
	var ai := acacia.seed_interest
	var pet := favo.seed_interest
	await push_click(view.unproject_position(center))
	await settle()
	check(meadow.bursts == 1 and meadow.seeds.size() == 12 and not plant.head.visible and life.request_serial == 0, "clique na flor " + mode)
	if mode == "isolamento":
		await until(func(): return not ai.waiting, 1.0)
		check(ai.decision.get("action") == "ignorar" and pet.number == 0 and inbox.is_empty(), "pouca curiosidade e fora de alcance")
		return
	if not ai.waiting or not pet.waiting:
		check(false, "percepção " + mode + " " + str([ai.number, pet.number, center, acacia.position, favo.position]))
		return
	if mode != "nativa":
		if inbox.size() != 4:
			check(false, "consultas independentes " + str(inbox.keys()))
			return
		var packet: Dictionary = inbox.princessqwen.packet
		check(packet == inbox.princessgroq.packet and packet.ticket != inbox.petgroq.packet.ticket, "ticket individual")
		if mode == "inversa":
			check(send("groq", {"style":"investigar"}) == "aceito", "jeito primeiro")
		if mode != "groq":
			check(send("qwen", {"destination":"perto"}) == "aceito", "destino " + mode + str(packet.eligible))
		await physics_frame
		if mode in ["ambos","groq","veto","obsoleto"]:
			check(send("groq", {"style":"investigar"}) == "aceito", "jeito " + mode)
		if mode == "conflito":
			check(send("groq", {"destination":"aqui"}) == "aceito", "disputa")
		if mode == "veto":
			acacia.brain.fatigue = 0.83
		if mode == "obsoleto":
			life.request_serial += 1
		check(send("qwen", {"action":"observar","destination":"perto"}, "pet") == "id_inelegível", "par impossível")
		check(send("groq", {"style":"teleporte"}, "pet") == "id_inelegível", "gesto proibido")
	await until(func(): return not ai.waiting and not pet.waiting, 1.0)
	var d1 := ai.decision
	var d2 := pet.decision
	if d1.is_empty() or d2.is_empty():
		check(false, "decisões " + mode)
		return
	check(d1.burst == d2.burst and d2.wish.origem == "nativa" and d2.status == "investigar", "Favo independente " + str(d2))
	if mode == "veto":
		check(d1.action == "rest" and acacia.state == &"rest" and ai.history.is_empty(), "veto da fadiga")
		return
	var expected := ["perto" if mode in ["ambos","inversa","qwen"] else "aqui",
			"investigar" if mode in ["ambos","inversa","groq"] else "contemplar"]
	check([d1.destino, d1.status] == expected, "escolha " + mode + str(d1))
	if mode == "obsoleto":
		check(d1.wish.consulta.resultado == "contexto_mudou", "obsolescência")
		acacia.finish_individual("cancelled", "qa")
		check(ai.history.is_empty(), "sem experiência por interrupção")
		return
	if mode == "conflito":
		check(d1.wish.consulta.resultado == "conflito", "decisão nativa no conflito")
		return
	if mode in ["ambos","inversa"]:
		check(d1.wish.origem == "groq+qwen", "duas fontes na execução")
	var peak := 0.0
	var pitch := 0.0
	var stop: Vector3 = acacia.position
	var deadline := life.active_seconds + 5.5
	while acacia.activity == "seeds" and life.active_seconds < deadline:
		peak = maxf(peak, acacia.gait.speed)
		if ai.watching:
			stop = acacia.flat(acacia.position)
			if absf(acacia.pose.gaze_pitch) > absf(pitch):
				pitch = acacia.pose.gaze_pitch
		await physics_frame
	records[mode] = {"peak": snappedf(peak, 0.01), "point": stop.snapped(Vector3.ONE * 0.01), "pitch": snappedf(pitch, 0.01)}
	print("COOP ", mode, " ", d1.destino, " ", d1.status, " ", records[mode], " Favo=", d2.destino, "/", d2.status)
	check(stop.distance_to(d1.goal) < 0.10 and (pitch > 0.1 if expected[1] == "investigar" else pitch < -0.05), "chegada e gesto " + mode)
	check(ai.history.size() == 1 and not is_same(ai.history, pet.history) and life.experiences.generation == 0 and life.memories.generation == 0, "memória individual " + mode + str([ai.observed, ai.history, pet.history, life.active_seconds]))
	if mode == "nativa":
		check(pet.history.is_empty() and pet.watching, "Favo ainda observa sem herdar resultado")
		await until(func(): return not pet.watching, 2.0)
		check(pet.history.size() == 1 and pet.history[0].style == "investigar", "Favo confirma o próprio gesto")
		var after: Dictionary = ai.assess(acacia).eligible[0]
		check(after.style != d1.native.style, "resultado confirmado altera preferência futura")
