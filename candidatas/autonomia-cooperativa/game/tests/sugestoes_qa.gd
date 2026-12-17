extends "res://tests/interacoes_qa.gd"

const Wire := preload("res://ai/island_transport.gd")
var replies := {}
var packets := {}

func simulated(packet: Dictionary, reply: Callable, source: String) -> void:
	packets[source] = packet
	replies[source] = reply

func respond(source: String, id: String, wrong_actor := false) -> String:
	var packet: Dictionary = packets[source]
	var ticket: String = packet.ticket
	if wrong_actor:
		ticket = ticket.replace("princess", "pet")
	var msg := {"message": {"content": JSON.stringify({"version": 2, "ticket": ticket, "action": id})}}
	var local := source == "qwen_simulado"
	var envelope: Dictionary = msg if local else {"choices": [msg]}
	return replies[source].call(Wire.extract(JSON.stringify(envelope).to_utf8_buffer(), local))

func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	print("SIMULADOS de Qwen e Groq. Sem rede.")
	check_contract()
	for mode in ["offline", "ausente", "inválido", "excesso", "expirado", "venceu_na_fila", "ator", "mudou", "ocupação", "dupla", "concorrente", "groq", "qwen", "descanso"]:
		await exercise(mode)
	await pet_choice()
	await demo_choice()
	print("QA_sugestoes fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func demo_choice() -> void:
	await setup()
	var bridge := life.advisers
	bridge.enable_demo("ambos")
	var options := [{"action":"observar", "destination":"aqui", "style":"contemplar"},
			{"action":"observar", "destination":"aqui", "style":"investigar"},
			{"action":"seguir", "destination":"perto", "style":"contemplar"},
			{"action":"seguir", "destination":"perto", "style":"investigar"}]
	var context := {"actor":"princess", "session":"demo", "revision":1, "eligible":options, "blocked":false}
	bridge.begin(context, "seeds")
	var slot: Dictionary = bridge.pending.princess
	check(slot.votes.is_empty(), "demonstração assíncrona sem resposta imediata")
	await create_timer(0.18, false, true).timeout
	check(slot.votes.keys() == ["Qwen_sim"], "primeira contribuição parcial")
	await create_timer(0.12, false, true).timeout
	var result := bridge.collect(context, options[0])
	check(result.choice == options[3] and result.origem == "Groq_sim+Qwen_sim", "duas contribuições na demonstração offline")

func check_contract() -> void:
	var native := {"action":"observar", "destination":"aqui", "style":"contemplar"}
	var options := [native, {"action":"seguir", "destination":"perto", "style":"contemplar"},
			{"action":"seguir", "destination":"perto", "style":"investigar"}]
	var sent := {"eligible": options, "ticket": "pet-1"}
	var rejected := 0
	for field in ["version", "ticket", "action", "destination", "style", "extra"]:
		for value in [null, false, true, 1, [], {}, 3.5, "bad"]:
			var reply := {"version":2, "ticket":"pet-1", "action":"seguir"}
			reply[field] = value
			if Contract.contribution(JSON.stringify(reply), sent).reason != "aceito":
				rejected += 1
	for token in ["2.", "02", "2,"]:
		var raw := '{"ticket":"pet-1","action":"seguir","version":%s}' % token
		if Contract.contribution(raw, sent).reason == "formato":
			rejected += 1
	check(rejected == 51, "51 respostas com tipo, valor, campo ou formato inválido")
	var variants := []
	for option: Dictionary in options:
		for mask in range(1, 8):
			var fields := {}
			for index in Contract.FIELDS.size():
				var field: String = Contract.FIELDS[index]
				if mask & (1 << index):
					fields[field] = option[field]
			variants.append(fields)
	var stable := 0
	for a in variants:
		for b in variants:
			var ab := Contract.combine({"q":a, "g":b}, options, native)
			var ba := Contract.combine({"g":b, "q":a}, options, native)
			if ab == ba and ab.choice in options:
				stable += 1
	check(stable == 441, "441 pares de projeções elegíveis nas duas ordens")

func pet_choice() -> void:
	await setup()
	life.ring_cooldown = INF
	life.flower_cooldown = INF
	life.environment_retry = {"puddle": INF}
	life.exploration.next_choice[favo.actor_id] = INF
	favo.position = Vector3(2.75, 0.02, 0.015)
	favo.brain.memory.ages = {"ball": 3}
	await settle()
	var source := "qwen_simulado"
	packets.clear()
	replies.clear()
	life.advisers.sources[source] = simulated.bind(source)
	favo.remaining = 0.55
	await physics_frame
	await physics_frame
	if not replies.has(source):
		check(false, "prévia automática de Favo")
		return
	check(packets[source].actor == "pet" and respond(source, "explore") == "aceito", "resposta de Favo entre quadros")
	await until(func(): return life.last_autonomous_decisions.has(&"pet"), 1.0)
	var decision: Dictionary = life.last_autonomous_decisions.get(&"pet", {})
	check(decision.get("action") == "explore" and decision.wish.origem == source and favo.state == &"walk"
			and not life.last_autonomous_decisions.has(&"princess"), "SIMULADO Favo pelo relógio normal, sem interferência em Acácia")

func exercise(mode: String) -> void:
	await setup()
	var bridge := life.advisers
	check(bridge.sources.is_empty() and life.isolated_profile(), "perfil offline " + mode)
	life.ring_cooldown = INF
	life.flower_cooldown = INF
	life.environment_retry = {"puddle": INF}
	ui.next_at = INF
	life.exploration.next_choice[acacia.actor_id] = INF
	acacia.position = Vector3(2.75, 0.02, 1.28)
	acacia.brain.memory.ages = {"ball": 3}
	await settle()
	replies.clear()
	packets.clear()
	var local := "qwen_simulado"
	var cloud := "groq_simulado"
	if mode != "offline":
		bridge.sources = {local: simulated.bind(local), cloud: simulated.bind(cloud)}
	acacia.remaining = 0.9
	var draw := acacia.brain.scorer.random.state
	bridge.preview(acacia)
	check(draw == acacia.brain.scorer.random.state and acacia.remaining == 0.9, "sem espera nem sorteio extra")
	if mode != "offline":
		if replies.size() != 2:
			check(false, "faltou empate elegível " + mode + " " + str(life.decision_context(acacia).choices))
			return
		check(packets[local] == packets[cloud] and packets[local].eligible.size() == 2, "mesmas alternativas")
	match mode:
		"inválido":
			check(respond(local, "rest") == "id_inelegível" and replies[cloud].call("{") == "formato", mode)
		"excesso":
			check(replies[local].call(" ".repeat(257)) == "formato", "limite de tamanho")
			check(replies[cloud].call('{"version":2,"ticket":"%s","action":"ball","action":"explore"}' % packets[cloud].ticket) == "formato", "chave repetida")
		"venceu_na_fila":
			respond(local, "explore")
			bridge.pending.princess.sent.sent_ms -= Contract.TTL_MS
		"expirado":
			bridge.pending.princess.sent.sent_ms -= Contract.TTL_MS
			check(respond(cloud, "explore") == "expirado", mode)
		"ator":
			check(respond(local, "explore", true) == "formato", mode)
		"mudou":
			respond(local, "explore")
			life.request_serial += 1
		"ocupação":
			respond(cloud, "explore")
			life.invite_picker.show()
		"descanso":
			respond(local, "explore")
			acacia.brain.fatigue = 0.86
		"dupla":
			check(respond(local, "ball") == "aceito" and respond(local, "explore") == "duplicado", mode)
		"concorrente":
			check(respond(local, "explore") == "aceito" and respond(cloud, "ball") == "aceito", mode)
		"groq":
			check(respond(local, "rest") == "id_inelegível" and respond(cloud, "explore") == "aceito", mode)
		"qwen":
			respond(local, "explore")
	life.decide(acacia)
	var decision: Dictionary = life.last_autonomous_decisions.princess
	var vary := mode in [ "groq", "qwen"]
	var expected := "explore" if vary else ("rest" if mode == "descanso" else "ball")
	check(decision.action == expected and acacia.activity == expected and decision.wish.camada == "nativa"
			and (not vary or decision.wish.origem == (cloud if mode == "groq" else local))
			and life.experiences.generation == 0, "SIMULADO " + mode + " " + str(decision.wish))
	if mode in ["ocupação", "descanso", "mudou", "venceu_na_fila"]:
		check(decision.wish.consulta.resultado != "aceito", "diagnóstico do descarte")
	if mode != "offline":
		check(respond(cloud, "explore") == "encerrado", "resposta depois da decisão descartada")
