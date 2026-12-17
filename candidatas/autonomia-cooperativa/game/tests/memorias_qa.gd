extends "res://tests/interacoes_qa.gd"

const Memory := preload("res://world/companion_memory.gd")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("QA_P6 ", "PASS " if condition else "FAIL ", message)

func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	var mode := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA")
	root.size = Vector2i(960, 540)
	check(OS.get_name() == "Windows" and Engine.get_version_info().string.begins_with("4.7.2"), "Windows / Godot 4.7.2 / " + DisplayServer.get_name())
	check(life.isolated_profile() and "/perfis-p51/teste/Ilha-Viva-P51-" in life.memories.path.replace("\\", "/") \
			and life.memories.path != life.experiences.path, "depósitos separados no perfil de teste P4")
	match mode:
		"memorias": await complete()
		"rever": await reopen()
		"invalida": await invalid_profile()
		_: check(false, "modo desconhecido")
	print("QA_P6 ", mode, " fim falhas=", failures)
	quit(0 if failures == 0 else 1)

func complete() -> void:
	check(life.memories.status == "novo" and life.memories.writable and life.memories.generation == 0, "sem histórico inicial")
	await invitation_cases()
	check(life.memories.generation == 0, "recusas, silêncio e turnos abandonados sem gravação P6")
	await setup()
	acacia.begin_rest()
	acacia.remaining = INF
	check(not life.request("ball", acacia) and decisions.back().cause == "resting" and life.memories.generation == 0, "recusa nativa durante descanso")
	await meeting()
	var m := life.memories
	check(d.shared == 1 and m.generation == 1 and m.history.pet.size() == 1 and m.history.princess.is_empty(), "uma observação de Favo, nenhuma de Acácia")
	if m.history.pet.is_empty():
		return
	var e: Dictionary = m.history.pet[0]
	check(e.fact == Memory.OBSERVED and trace.back().evento == "compartilhada" and trace.back().ponto == e.cell \
			and trace.back().regiao == e.region and life.recall.shown == 0, "ponto e região confirmados pelo guia, sem lembrança imediata")
	d.observe()
	check(m.generation == 1, "segundo clique sem encontro ignorado")
	await object_case("ring")
	check(life.memories.generation == 2 and life.memories.history.pet.back().fact == "slid_ring" \
			and life.memories.history.princess.is_empty(), "argola exclusiva de Favo após deslizamento")
	await object_case("ball")
	check(life.memories.generation == 3 and life.memories.history.princess.size() == 1 \
			and life.memories.history.princess[0].fact == "returned_ball", "bola exclusiva de Acácia após devolução")
	await setup()
	await observe_lookout(mirante, view)
	check(life.memories.generation == 3 and life.memories.writable and life.recall.shown == 0, "Mirante preservado, três fatos pendentes no disco")
	print("QA_P6 fatos ", JSON.stringify(life.memories.history))

func reopen() -> void:
	var m := life.memories
	check(m.writable and m.status == "principal" and m.generation == 3 and m.history.princess.size() == 1 \
			and m.history.pet.size() == 2 and life.experiences.generation == 2, "novo processo leu três fatos P6 e dois brinquedos")
	if m.generation != 3:
		return
	var shot := life.recall
	var pose := view.global_transform
	var step := m.candidate("pet", 10)
	check(step.get("fact") == Memory.OBSERVED and m.history.pet.back().fact == "slid_ring", "alternativa elegível atrás da argola mais recente")
	check(m.candidate("princess", 0).is_empty() and m.candidate("pet", 0).is_empty(), "intervalo inicial também na reabertura")
	var seen := {}
	var first_time := -INF
	physics_frame.connect(sample_routine)
	while life.active_seconds < 120 and seen.size() < 2:
		await physics_frame
		if shot.current.get("actor") == "princess" and life.active_seconds - shot.started < 0.02:
			print("QA_P6 início da lembrança ", life.active_seconds, " ", acacia.state, " ", acacia.activity)
		if shot.current.is_empty() or not shot.current.recalled or seen.has(shot.current.actor):
			continue
		var actor: String = shot.current.actor
		seen[actor] = true
		check(life.active_seconds - first_time >= shot.SPACING and shot.current.recalled and not life.p1_mirante_visible() \
				and not ui.open_now() and not life.invite_picker.visible, "intervalo e prioridade de interface " + actor)
		first_time = life.active_seconds
		check(shot.box.is_visible_in_tree() and root.get_visible_rect().encloses(shot.box.get_global_rect()) \
				and shot.box.mouse_filter == Control.MOUSE_FILTER_IGNORE, "expressão visível e sem captura " + actor)
		if actor == "princess":
			var line: Label = shot.box.get_node("Detail")
			check(shot.current.fact == "returned_ball" and line.text.contains("devolveu a bola"), "Acácia lembra a devolução")
		else:
			var port: SubViewport = shot.box.get_node("Landscape")
			var point := Memory.location(step.region, int(step.cell))
			check(shot.current.seq == step.seq and port.get_camera_3d() != null \
					and port.get_camera_3d().unproject_position(point).distance_to(Vector2(port.size) / 2) < 1 \
					and shot.box.find_children("*", "Label", true, false).is_empty(), "Favo pensa na encosta correta em silêncio")
		print("QA_P6 expressão ", actor, " t=", first_time, " fato=", JSON.stringify(shot.current))
		await capture("lembranca-" + actor)
	check(seen.size() == 2 and shot.shown == 2 and m.generation == 5, "duas recordações durante a rotina autônoma")
	check(view.global_transform.is_equal_approx(pose) and root.get_camera_3d() == view \
			and life.experiences.generation == 2 and recorded.is_empty(), "câmera principal preservada e nenhum novo jogo registrado")
	check(await until(func(): return shot.box == null, 4.0), "expressão breve")
	await until(func(): return life.active_seconds > first_time + shot.COOLDOWN + 2, 50)
	check(shot.shown == 2 and m.generation == 5, "sem repetição depois do cooldown")
	physics_frame.disconnect(sample_routine)
	var baseline := routine
	routine = []
	check_schema(m)
	await fresh()
	check(life.memories.status == "principal" and life.memories.generation == 5 \
			and life.memories.candidate("princess", 60).is_empty() and life.memories.candidate("pet", 60).is_empty(), "consumo persistido, sem repetição ao recarregar")
	physics_frame.connect(sample_routine)
	await until(func(): return life.active_seconds > 61, 62)
	physics_frame.disconnect(sample_routine)
	check(routine.size() == 120 and baseline == routine and life.recall.shown == 0,
			"120 amostras idênticas de ações, convites e necessidades com e sem expressão")
	await freeze_actors()
	acacia.brain.fatigue = 0.83
	life.decide(acacia)
	check(acacia.activity == "rest" and acacia.brain.scorer.factors.keys() == ["rest"] \
			and not life.request("ball", acacia), "necessidade forte e recusa prevalecem com histórico")

func check_schema(m: Memory) -> void:
	var doc: Dictionary = m.inspect(m.path).doc
	for kind in ["actor", "cell", "region", "fact", "seq", "extra", "limit", "version", "type"]:
		var changed := doc.duplicate(true)
		var data: Dictionary = changed[m.envelope]
		var entry: Dictionary = data.history.pet[0]
		match kind:
			"actor": entry.actor = "princess"
			"cell": entry.cell = 0
			"region": entry.region = "inventada"
			"fact": entry.fact = "arrived"
			"seq": entry.seq = data.history.princess[0].seq
			"extra": entry.text = "texto externo"
			"limit": data.history.pet.resize(Memory.CAPACITY + 1)
			"version": data.version = 2
			"type": entry.recalled = 1
		check(not m.valid_document(changed), "esquema rejeita " + kind)

func invalid_profile() -> void:
	var m := life.memories
	if m.status != "novo" or not m.writable or FileAccess.file_exists(m.path):
		check(false, "requer teste descartável vazio")
		return
	check(m.history == {"pet": [], "princess": []} and life.experiences.generation == 0, "outro perfil não herdou fatos")
	var invalid := FileAccess.open(m.path, FileAccess.WRITE)
	invalid.store_string("{")
	invalid.close()
	await fresh()
	check(not life.memories.writable and life.memories.generation == 0, "JSON truncado protegido")
	await until(func(): return life.active_seconds >= 18, 19)
	check(life.recall.shown == 0 and life.last_autonomous_decisions.size() == 2 \
			and FileAccess.get_file_as_string(life.memories.path) == "{", "rotina sem fatos inventados nem sobrescrita")

	# Continue on the protected profile with real new events in RAM only.
	await fresh()
	var shot := life.recall
	await staged_play("ball", acacia)
	await freeze_actors()
	if not await until(func(): return shot.shown == 1, 12):
		check(false, "primeira devolução lembrada na mesma cena")
		return
	var first_line: String = shot.box.get_node("Detail").text
	var earliest := shot.started + shot.COOLDOWN
	for i in Memory.CAPACITY:
		await staged_play("ball", acacia)
	await freeze_actors()
	var retained: Array = life.memories.history.princess
	check(retained.size() == Memory.CAPACITY and retained.front().seq == 3 and retained.back().seq == 8 \
			and life.memories.history.pet.is_empty(), "sete devoluções físicas mantêm só as seis últimas de Acácia")
	await until(func(): return life.active_seconds >= earliest - 0.5, shot.COOLDOWN)
	check(shot.shown == 1 and not shot.box and life.active_seconds < earliest, "novos fatos respeitam o intervalo pessoal")
	var again := await until(func(): return shot.shown == 2, 5.0)
	check(again and shot.started >= earliest and shot.box.get_node("Detail").text != first_line \
			and life.memories.candidate("princess", life.active_seconds).is_empty(), "outra fala factual, sem fila de repetições")
	check(FileAccess.get_file_as_string(life.memories.path) == "{", "novos fatos em RAM preservam original inválido")

var routine := []

func sample_routine() -> void:
	var step := roundi(life.active_seconds * 60.0)
	if step < 1 or step > 3600 or step % 30 != 0:
		return
	var sample := [step, life.phase, ui.open_now(), d.phase]
	for actor: Actor in life.actors:
		sample.append([actor.state, actor.activity, actor.brain.fatigue, actor.brain.curiosity,
				life.last_autonomous_decisions.get(actor.actor_id, {}).get("action", "")])
	routine.append(sample)