extends "res://tests/multi_persistent.gd"

const Scene84 := preload("res://pilot/episodic/episodic.tscn")
const Pilot84 := preload("res://pilot/episodic/episodic.gd")
const Memory84 := Pilot84.Memory
var pilot84: Pilot84

func run() -> void:
	var args := OS.get_cmdline_user_args()
	pilot84 = Scene84.instantiate()
	multi = pilot84
	garden = pilot84
	play = pilot84
	lab = pilot84
	root.add_child(pilot84)
	if not pilot84.floral or args.size() != 1:
		quit(2)
		return
	var profile := ProjectSettings.globalize_path(pilot84.folder)
	check(pilot84.session.storage.path.begins_with(profile + "/")
			and pilot84.environmental.path.begins_with(profile + "/")
			and pilot84.floral.path.begins_with(profile + "/"), "três arquivos no perfil exclusivo")
	for memory in pilot84.episodes.values():
		check(memory.count() == 0 and not memory.latest(), "episódios vazios antes do tick")
	pilot84.flower_cooldown = 200.0
	var expected := OS.get_environment("FLOWERS_TEST_ROOT").path_join("expected.json")
	match args[0]:
		"events":
			fifo_and_recency()
			await terminals()
		"choices":
			await contextual_choices()
		"writer":
			await write_three(expected)
		"reader":
			read_three(expected)
		_:
			check(false, "modo desconhecido")
	pilot84.free()
	for file in DirAccess.get_files_at(profile):
		check(file.trim_suffix(".bak") in ["memory.json", "environmental_memory.json", "flower_memory.json"],
				"somente arquivos V1: " + file)
	print(args[0], " ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)

func fifo_and_recency() -> void:
	var memory := Memory84.new()
	memory.remember(&"visit", &"flowers", Memory84.Outcome.COMPLETED, false)
	for age in Memory84.RECENT:
		check(is_equal_approx(memory.familiarity(&"visit", &"flowers"), -0.02 + age * 0.005),
				"decaimento por ordem lógica")
		check(memory.familiarity(&"visit", &"ring") == 0.0, "nenhum sinal por tentativa interrompida")
		memory.remember(&"visit", &"ring", Memory84.Outcome.INTERRUPTED, true)
	check(memory.familiarity(&"visit", &"flowers") == 0.0, "fora da janela recente")
	for i in 33:
		memory.remember(&"rest", &"", Memory84.Outcome.COMPLETED, false)
	var retained: Array[int] = []
	for episode in memory._episodes:
		retained.append(episode.order)
	check(memory.count() == 32 and retained == range(7, 39), "32 ordens consecutivas, descarte FIFO")
	print("FIFO: ", retained.front(), "–", retained.back(), "; contexto −0.020, −0.015, −0.010, −0.005, 0")

func terminals() -> void:
	var acacia := pilot84.actors[0]
	var favo := pilot84.actors[1]
	var acacia_memory := pilot84.episodes[acacia.actor_id]
	var favo_memory := pilot84.episodes[favo.actor_id]
	pilot84.set_physics_process(false)
	for actor in pilot84.actors:
		actor.set_physics_process(false)
	await setup(acacia, pilot84.flowers.position + Vector3(0, 0.03, -2.3))
	pilot84.flower_cooldown = 0.0
	pilot84.request_flowers()
	var visit_id := pilot84.active_flower_visit_id
	check(visit_id != 0 and pilot84.observer == acacia, "tentativa admitida")
	pilot84.finish_flower_visit(visit_id, "concluída")
	for i in 6:
		pilot84._physics_process(0.0)
	check(acacia_memory.count() == 0 and favo_memory.count() == 0, "sem episódio na aproximação ou por tick")
	pilot84.end_visit("cancelada pelo jogador")
	pilot84.finish_flower_visit(visit_id, "cancelada pelo jogador")
	check(acacia_memory.count() == 1 and favo_memory.count() == 0
			and acacia_memory.latest().outcome == Memory84.Outcome.INTERRUPTED
			and acacia_memory.latest().target == &"flowers" and acacia_memory.latest().requested
			and acacia_memory.familiarity(&"visit", &"flowers") == 0.0, "interrupção única e individual")
	check(flower_weights() == Vector2(0.5, 0.5), "interrupção sem reforço floral")

	pilot84.cooldown = 0.0
	pilot84.invite(acacia, true)
	pilot84._physics_process(0.0)
	pilot84.finish("recusa", "hora de descansar")
	check(acacia_memory.count() == 2 and favo_memory.count() == 1
			and acacia_memory.latest().outcome == Memory84.Outcome.REFUSED
			and favo_memory.latest().outcome == Memory84.Outcome.REFUSED
			and acacia_memory.latest().target == &"pet" and favo_memory.latest().target == &"princess",
			"recusa única para cada participante real")
	check(pilot84.session.duo.profiles.princess.weight == 0.5
			and pilot84.session.duo.profiles.pet.weight == 0.5, "recusa sem punição de peso")
	var panel := pilot84.get_node("Diagnostics/Status") as Label
	panel.call("_process", 1.0)
	check("Episódios (RAM)" in panel.text and "Acácia 2/32 · companhia recusado" in panel.text
			and "Favo 1/32" in panel.text, "diagnóstico individual após recusa")
	favo.position = acacia.position + Vector3.RIGHT * 2.0
	favo.wait_here()
	favo.brain.fatigue = 0.1
	favo.company = 0.4
	pilot84.cooldown = 0.0
	pilot84.invite(acacia, true)
	pilot84._physics_process(0.0)
	check(pilot84.phase == &"aproximação", "convite aceito antes da interrupção")
	favo.blocked = true
	pilot84._physics_process(0.0)
	check(acacia_memory.count() == 3 and favo_memory.count() == 2
			and acacia_memory.latest().outcome == Memory84.Outcome.INTERRUPTED
			and favo_memory.latest().outcome == Memory84.Outcome.INTERRUPTED, "companhia interrompida para os dois")
	print("Transições: flores interrompidas só para Acácia; companhia recusada e interrompida para os dois; sem duplicatas.")

func contextual_choices() -> void:
	pilot84.set_physics_process(false)
	for actor in pilot84.actors:
		actor.set_physics_process(false)
	var acacia := pilot84.actors[0]
	var favo := pilot84.actors[1]
	var axis := (pilot84.ring.position - pilot84.flowers.position).normalized()
	var point := (pilot84.ring.position + pilot84.flowers.position) * 0.5 + axis * 0.04 + Vector3.UP * 0.03
	await setup(acacia, point)
	choose_both()
	check(pilot84.observer == acacia and not pilot84.visiting_flowers, "controle: argola vence por 0,010")
	var original := pilot84.last_score
	pilot84.end_visit("fixture")

	# Inject one completed visit without changing the pre-existing V1 weights.
	var memory := pilot84.episodes[acacia.actor_id]
	memory.remember(&"visit", &"ring", Memory84.Outcome.COMPLETED, false)
	await setup(acacia, point)
	var distance := (acacia.position - pilot84.ring.position).slide(Vector3.UP).length()
	var contextual := pilot84.ring_score(acacia, distance, false)
	choose_both()
	check(pilot84.observer == acacia and pilot84.visiting_flowers, "contexto idêntico: sinal muda preferência")
	check(is_equal_approx(original - contextual, 0.02) and pilot84.episodes[favo.actor_id].count() == 0,
			"sinal limitado e isolado")
	pilot84.end_visit("fixture")
	check(pilot84.contextual_visit_score(0.29, acacia.actor_id, &"ring", false) == 0.29
			and pilot84.contextual_visit_score(0.31, acacia.actor_id, &"ring", false) == 0.30
			and pilot84.contextual_visit_score(-0.1, acacia.actor_id, &"ring", true) == -0.1,
			"limiar e ordenação do pedido preservados")
	await setup(acacia, point)
	acacia.brain.fatigue = 0.8
	choose_both()
	check(not pilot84.observer, "fadiga veta mesmo com episódio")
	await setup(acacia, point)
	pilot84.actor_cooldowns[acacia.actor_id] = 10.0
	choose_both()
	check(not pilot84.observer, "cooldown veta mesmo com episódio")
	print("Escolha controlada: Argola %.3f → %.3f, Flores escolhidas. Limiar, pedidos, fadiga e cooldown preservados." % [original, contextual])

func write_three(expected: String) -> void:
	check(pilot84.flower_source == "novo" and flower_weights() == Vector2(0.5, 0.5), "perfil floral limpo")
	await write_session(pilot84, expected)
	for id in pilot84.episodes:
		var ring_episodes := 0
		for episode in pilot84.episodes[id]._episodes:
			if episode.target == &"ring":
				ring_episodes += 1
				check(episode.outcome == Memory84.Outcome.COMPLETED and episode.requested == (id == &"pet"),
						"conclusão e origem da argola: " + id)
		check(ring_episodes == 1, "uma conclusão de argola por personagem, sem terminal duplicado: " + id)
	var followup := pilot84.episodes[&"princess"].latest()
	check(followup and followup.action == &"company" and followup.outcome == Memory84.Outcome.COMPLETED
			and followup.requested and pilot84.episodes[&"pet"].latest().target == &"princess",
			"conclusão real de companhia para os dois")
	pilot84.notification(NOTIFICATION_APPLICATION_RESUMED)
	var acacia := pilot84.actors[0]
	await full_flower_visit(0, false)
	var last := pilot84.episodes[acacia.actor_id].latest()
	check(last and last.target == &"flowers" and last.outcome == Memory84.Outcome.COMPLETED
			and is_equal_approx(flower_weights().x, 0.60) and pilot84.flower_generation == 1,
			"conclusão floral real, gravou exatamente um reforço V1")
	pilot84.notification(NOTIFICATION_APPLICATION_PAUSED)
	pilot84.session.flush()
	# Save canonical snapshots from the three stores after pause, without episodic state.
	var out := FileAccess.open(expected, FileAccess.WRITE)
	check(out != null, "snapshot sintético gravável")
	if out:
		out.store_string(JSON.stringify(three_snapshots(), "", true, true))
		out.close()
	print("Três memórias V1 gravadas; episódios em RAM antes de fechar: ",
			pilot84.episodes[&"princess"].count(), "/", pilot84.episodes[&"pet"].count())

func read_three(expected: String) -> void:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(expected))
	check(saved is Array and saved.size() == 3, "snapshot sintético disponível")
	if saved is Array and saved.size() == 3:
		check(saved[0] == three_snapshots()[0], "restauração social integral")
		for i in [1, 2]:
			var actual: Dictionary = three_snapshots()[i]
			for id in actual:
				check(actual[id].weight == saved[i][id].weight and absf(actual[id].wait_s - saved[i][id].wait_s) < 1e-12,
						"peso e espera V1 restaurados %d/%s" % [i, id])
	check(pilot84.active_seconds == 0.0 and pilot84.session.source == "principal"
			and pilot84.source == "principal" and pilot84.flower_source == "principal", "três principais pré-tick")
	for id in pilot84.episodes:
		check(pilot84.contextual_visit_score(0.60, id, &"flowers", false) == 0.60, "sem contribuição após reinício")
	print("Reinício pré-tick: três principais V1 recuperados; episódios e contexto zerados.")

func three_snapshots() -> Array:
	return [snapshots(pilot84)[0], pilot84.snapshot_ring(), pilot84.snapshot_flowers()]
