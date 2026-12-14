extends "res://tests/ring_learning_smoke.gd"

const PilotScene := preload("res://pilot/personality/personality.tscn")
const Pilot := preload("res://pilot/personality/personality.gd")

func run() -> void:
	var base := OS.get_environment("PERSONALITY_TEST_ROOT").replace("\\", "/")
	var app := OS.get_environment("APPDATA").replace("\\", "/")
	var local := OS.get_environment("LOCALAPPDATA").replace("\\", "/")
	var actual := OS.get_user_data_dir().replace("\\", "/")
	var args := OS.get_cmdline_user_args()
	if base.is_empty() or app != base.path_join("roaming") or local != base.path_join("local") \
			or not actual.begins_with(app + "/") or args.size() != 1:
		push_error("APPDATA e LOCALAPPDATA sintéticos obrigatórios")
		quit(2)
		return
	var scene: Pilot = PilotScene.instantiate()
	play = scene
	lab = scene
	check(scene.folder == Pilot.PERSONALITY_PROFILE, "namespace próprio")
	var mode := args[0]
	if mode == "decisions":
		scene.folder = scene.folder.path_join("decisions")
	elif mode == "observe":
		scene.folder = scene.folder.path_join("observe")
	root.add_child(scene)
	var directory := ProjectSettings.globalize_path(scene.folder)
	check(scene.session.storage.path.begins_with(directory + "/")
			and scene.environmental.path.begins_with(directory + "/"), "ambos os arquivos no namespace")
	print("Isolamento: APPDATA e LOCALAPPDATA sintéticos; ambas as memórias em ", scene.folder)
	var snapshot_file := base.path_join("expected.json")
	match mode:
		"decisions":
			await choices(scene)
		"observe":
			await observe(scene)
		"writer":
			await write_session(scene, snapshot_file)
		"reader":
			await read_session(scene, snapshot_file)
		_:
			check(false, "modo desconhecido")
	scene.free()
	print(mode, " ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)

func choices(scene: Pilot) -> void:
	await arrange()
	scene.set_physics_process(false)
	for actor in scene.actors:
		actor.set_physics_process(false)
		actor.company = 0.70
		actor.brain.curiosity = 0.59
	var acacia := scene.actors[0]
	var favo := scene.actors[1]
	var acacia_profile := scene.personalities[&"princess"]
	var favo_profile := scene.personalities[&"pet"]
	var neutral := Pilot.Personality.new(0.0, 0.0)
	scene.personalities[&"princess"] = neutral
	scene.cooldown = 0.0
	scene._physics_process(0.0)
	var neutral_company := scene.company_score(acacia)
	check(scene.phase == &"livre" and is_equal_approx(neutral_company, 0.70), "controle social neutro")
	scene.personalities[&"princess"] = acacia_profile
	scene._physics_process(0.0)
	var biased_company := scene.company_score(acacia)
	check(scene.phase == &"convite" and scene.inviter == acacia
			and is_equal_approx(biased_company, 0.73) and is_equal_approx(scene.company_score(favo), 0.70),
			"Acácia cruza limiar social em contexto equivalente")
	print("Companhia: neutro %.3f, Acácia %.3f, Favo %.3f; convite de %s" % [
			neutral_company, biased_company, scene.company_score(favo), scene.inviter.actor_id])
	favo.brain.fatigue = 0.8
	scene._physics_process(0.0)
	var social = scene.session.duo.profiles
	check(scene.result == "recusa" and social.princess.weight == 0.50, "recusa por fadiga sem reforço")
	favo.brain.fatigue = 0.1
	social.pet.weight = 0.75
	scene.cooldown = 0.0
	scene._physics_process(0.0)
	check(scene.inviter == favo and scene.phase == &"convite", "memória de Favo supera tendência social")
	print("Companhia: memória de Favo %+.3f, total %.3f; convite de %s" % [
			scene.session.duo.company_memory(&"pet"), scene.company_score(favo), scene.inviter.actor_id])
	scene._physics_process(0.0)
	check(scene.phase == &"aproximação" and scene.observer == null, "companhia aceita")
	scene.ring_cooldown = 0.0
	scene.request_visit(true)
	check(scene.observer == null, "companhia veta argola solicitada")
	scene.ring_cooldown = 200.0
	favo.blocked = true
	scene._physics_process(0.0)
	check(scene.result == "cancelamento" and not favo.partnered and social.pet.weight == 0.75,
			"bloqueio cancela companhia sem mudar peso")
	await arrange()
	for actor in scene.actors:
		actor.company = 0.70
		actor.brain.curiosity = 0.59
	var near_favo := favo.position
	favo.position += Vector3.RIGHT * 12.0
	scene.cooldown = 0.0
	scene._physics_process(0.0)
	check(scene.phase == &"livre", "distância veta companhia")
	favo.position = near_favo
	acacia.state = &"rest"
	scene._physics_process(0.0)
	check(scene.inviter == favo and scene.phase == &"convite", "descanso veta Acácia como iniciadora")
	scene._physics_process(0.0)
	check(scene.result == "recusa", "descanso do parceiro preserva recusa")
	await arrange()
	for actor in scene.actors:
		actor.brain.curiosity = 0.59
	var distance := (favo.position - scene.ring.position).slide(Vector3.UP).length()
	scene.personalities[&"pet"] = neutral
	scene.ring_cooldown = 0.0
	scene._physics_process(0.0)
	var neutral_ring := scene.ring_score(favo, distance, false)
	check(scene.observer == null and is_equal_approx(neutral_ring, 0.29), "controle ambiental neutro")
	scene.personalities[&"pet"] = favo_profile
	scene.ring_cooldown = 0.0
	scene._physics_process(0.0)
	var biased_ring := scene.ring_score(favo, distance, false)
	check(scene.observer == favo and not acacia.partnered and is_equal_approx(biased_ring, 0.32),
			"Favo cruza limiar ambiental em contexto equivalente")
	check(not scene.nearby(), "visita mantém exclusão social")
	print("Argola: neutro %.3f, Favo %.3f; visita de %s" % [neutral_ring, biased_ring, scene.observer.actor_id])
	scene.end_visit("prazo esgotado")
	await arrange()
	acacia.brain.curiosity = 0.59
	favo.brain.curiosity = 0.59
	scene.interests[&"princess"].weight = 0.75
	scene.ring_cooldown = 0.0
	scene._physics_process(0.0)
	check(scene.observer == acacia, "memória de Acácia supera tendência ambiental")
	print("Argola: memória de Acácia %+.3f, total %.3f; visita de %s" % [
			scene.ring_memory(&"princess"), scene.ring_score(acacia, distance, false), scene.observer.actor_id])
	scene.end_visit("prazo esgotado")
	await arrange()
	acacia.brain.curiosity = 0.21
	favo.brain.curiosity = 0.20
	scene.ring_cooldown = 0.0
	scene.request_visit(true)
	check(scene.observer == acacia and scene.ring_origin == "jogador"
			and is_equal_approx(scene.ring_score(favo, distance, true), -0.10), "jogador usa ordenação original")
	scene.end_visit("prazo esgotado")
	await arrange()
	acacia.state = &"rest"
	favo.state = &"rest"
	scene.ring_cooldown = 0.0
	scene.request_visit(true)
	check(scene.observer == null and scene.ring_result == "indisponível", "descanso veta argola solicitada")
	acacia.wait_here()
	var wall := obstacle()
	await physics_frame
	scene.ring_cooldown = 0.0
	scene._physics_process(0.0)
	check(scene.observer == null, "rota ocupada veta argola mesmo com preferência aprendida")
	wall.free()
	print("Vetos: distância, descanso/fadiga, rota, exclusão social/argola; recusa, cancelamento e pedido preservados.")
	var panel := scene.get_node("Diagnostics/Status") as Label
	panel.call("_process", 1.0)
	check("base + memória + tendência" in panel.text and "+0.030" in panel.text, "painel expõe as parcelas")

func observe(scene: Pilot) -> void:
	var invitations := {}
	var states := {}
	var visits := {}
	var social_completed := false
	for tick in 5400:
		await physics_frame
		if scene.phase == &"convite":
			invitations[scene.inviter.actor_id] = true
		if scene.observer:
			visits[scene.observer.actor_id] = true
			check(scene.phase == &"livre", "observação: exclusão mútua")
		social_completed = social_completed or scene.result == "conclusão"
		for actor in scene.actors:
			if not actor.partnered:
				states["%s/%s" % [actor.actor_id, actor.state]] = true
	print("90 s simulados: iniciaram companhia ", invitations.keys(), "; visitaram argola ",
			visits.keys(), "; estados individuais ", states.keys(), "; companhia concluída ", social_completed)
	for id in [&"princess", &"pet"]:
		check(states.has("%s/walk" % id) and states.has("%s/rest" % id), "exploração e descanso: " + id)
	check(social_completed and visits.size() == 2, "convivência e argola para os dois")

func write_session(scene: Pilot, snapshot_file: String) -> void:
	check(scene.source == "novo" and scene.session.source == "novo" and scene.writable, "sessão nova")
	await arrange()
	await complete(0, false)
	await arrange()
	await complete(1, true, play.visit_serial)
	check(is_equal_approx(scene.interests[&"princess"].weight, 0.60)
			and is_equal_approx(scene.interests[&"pet"].weight, 0.55), "reforços ambientais independentes")
	await player_company(scene)
	var social = scene.session.duo.profiles
	check(scene.result == "conclusão" and scene.origin == "jogador" and social.princess.counts.completed == 1
			and is_equal_approx(social.princess.weight, 0.55) and is_equal_approx(social.pet.weight, 0.55),
			"pedido social conclui e reforça os dois")
	scene.notification(NOTIFICATION_APPLICATION_PAUSED)
	var expected := snapshots(scene)
	print("Pausa · social ", expected[0], " · ambiental ", expected[1])
	for i in 4:
		await process_frame
	check(expected == snapshots(scene), "pausa preserva os dois saldos")
	var out := FileAccess.open(snapshot_file, FileAccess.WRITE)
	check(out != null, "snapshot sintético gravável")
	if out:
		out.store_string(JSON.stringify(expected))
		out.close()

func read_session(scene: Pilot, snapshot_file: String) -> void:
	var actual := snapshots(scene)
	var expected: Variant = JSON.parse_string(FileAccess.get_file_as_string(snapshot_file))
	check(scene.active_seconds == 0.0 and scene.visit_serial == 0 and scene.source == "principal"
			and scene.session.source == "principal", "restauração antes do primeiro tick")
	check(expected is Array and expected.size() == 2, "snapshot da sessão anterior")
	if expected is Array and expected.size() == 2:
		check(actual[0] == expected[0], "snapshot social integral")
		var saved_ring: Dictionary = JSON.parse_string(expected[1])
		for id: String in saved_ring:
			check(scene.interests[id].weight == saved_ring[id].weight, "peso ambiental exato: " + id)
			# JSON decimal conversion can round the last digit of the relative wait.
			check(absf(scene.remaining_wait(id) - saved_ring[id].wait_s) < 1e-12,
					"saldo ambiental restaurado: " + id)
	print("Antes do primeiro tick · social ", actual[0], " · ambiental ", actual[1])
	await arrange()
	await complete(1, true)
	check(is_equal_approx(scene.interests[&"pet"].weight, 0.55)
			and scene.interests[&"pet"].reason == "intervalo de aprendizagem ativo", "espera ambiental restaurada")

	await player_company(scene)
	var social = scene.session.duo.profiles
	check(scene.result == "conclusão" and social.pet.counts.completed == 2
			and is_equal_approx(social.pet.weight, 0.55) and is_equal_approx(social.princess.weight, 0.55),
			"espera social restaurada")
	print("Após reabrir · novo passeio e nova argola durante a espera conservaram os pesos.")

func player_company(scene: Pilot) -> void:
	await arrange()
	scene.actors[0].position = Vector3(-0.39, 0.06, -0.22)
	scene.actors[1].position = Vector3(-1.15, 0.06, 3.42)
	scene.actors[0].company = 0.40
	scene.actors[1].company = 0.40
	await physics_frame
	scene.cooldown = 0.0
	scene.invite(scene.actors[1], true)
	for tick in 750:
		await physics_frame
		if scene.result == "conclusão":
			break

func snapshots(scene: Pilot) -> Array:
	return [JSON.stringify(scene.session.duo.snapshot(scene.session.confirmed), "", true, true),
			JSON.stringify(scene.snapshot_ring(), "", true, true)]
