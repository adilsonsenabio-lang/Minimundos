extends "res://tests/ring_smoke.gd"

const LearningScene := preload("res://pilot/ring/ring_learning.tscn")
const Learning := preload("res://pilot/ring/ring_learning.gd")
const Duo := preload("res://pilot/memory/duo.gd")
var play: Learning

func fixture(controlled := true) -> void:
	play = LearningScene.instantiate()
	lab = play
	check(play.folder == Learning.LEARNING_PROFILE, "namespace próprio")
	if controlled:
		play.folder = play.folder.path_join("smoke-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.add_child(play)
	for interest in play.interests.values():
		check(interest.weight == 0.50 and interest.outcome == "—", "sessão ambiental começa neutra")
	if controlled:
		await arrange()

func arrange() -> void:
	play.cooldown = 200.0
	play.ring_cooldown = 200.0
	play.actor_cooldowns.clear()
	play.ring.position = play.home
	for i in 2:
		var actor := play.actors[i]
		actor.position = play.home + Vector3(-2.4 if i == 0 else 2.4, 0.02, 0)
		actor.wait_here()
		actor.brain.fatigue = 0.1
		actor.brain.curiosity = 0.9
	await physics_frame
	await physics_frame

func complete(index: int, player: bool, old_id := 0) -> void:
	var actor := play.actors[index]
	var other := play.actors[1 - index]
	other.position = play.home + Vector3(0, 0.02, -4.6)
	other.walk_to(other.position + Vector3.RIGHT * 0.4)
	play.ring_cooldown = 0.0
	if player:
		actor.brain.curiosity = 0.20
		tap(index == 0)
		tap(index == 0)
	await physics_frame
	check(play.observer == actor and not other.partnered and play.ring_origin == ("jogador" if player else "autônoma"), "admissão exclusiva e origem")
	var id := play.active_visit_id
	check(id > old_id, "ID de admissão monotônico")
	play._finish_visit(id, "concluída")
	if old_id != 0:
		play._finish_visit(old_id, "caminho ocupado")
	check(play.observer == actor and play.active_visit_id == id, "conclusão prematura e callback anterior ignorados")
	tap_repeatedly(index)
	for tick in 720:
		await physics_frame
		if play.observer == null:
			break
	check(play.ring_result == "concluída" and not actor.partnered and is_finite(actor.remaining)
			and is_equal_approx(play.ring.position.distance_to(play.home), play.slide_distance), "deslizamento e retorno reais")
	var interest := play.interests[actor.actor_id]
	var weight := interest.weight
	play._finish_visit(id, "concluída")
	play.end_visit("concluída")
	check(play.active_visit_id == 0 and interest.weight == weight and play.visit_serial == id, "terminal duplicado ignorado")
	print("visita %d · %s · %s · %.3f · %s · %.3f m" % [id, actor.actor_id, play.ring_origin, weight, interest.reason,
			play.ring.position.distance_to(play.home)])

func reinforcement() -> void:
	await fixture()
	var acacia := play.interests[&"princess"]
	var favo := play.interests[&"pet"]
	await complete(0, false)
	check(is_equal_approx(acacia.weight, 0.60) and favo.weight == 0.50, "autônoma +20% e isolamento")
	var wait_until := acacia.next_reinforcement
	var old_id := play.visit_serial
	await arrange()
	await complete(0, true, old_id)
	check(is_equal_approx(acacia.weight, 0.60) and acacia.next_reinforcement == wait_until
			and acacia.reason == "intervalo de aprendizagem ativo", "conclusão antes de 30 s sem reforço")
	await arrange()
	await complete(1, true, play.visit_serial)
	check(is_equal_approx(favo.weight, 0.55) and is_equal_approx(acacia.weight, 0.60), "clique +10% e espera independente")
	await arrange()
	var before_pause := play.active_seconds
	play.notification(NOTIFICATION_APPLICATION_PAUSED)
	for tick in 90:
		await process_frame
	check(paused and play.active_seconds == before_pause and acacia.next_reinforcement == wait_until, "pausa não consome espera ativa")
	play.notification(NOTIFICATION_APPLICATION_RESUMED)
	while play.active_seconds < wait_until:
		await physics_frame
	check(play.active_seconds - wait_until < 0.02, "fronteira de 30s ativos")
	await arrange()
	await complete(0, true, play.visit_serial)
	check(is_equal_approx(acacia.weight, 0.64), "reforço liberado após 30 s")
	print("pausa · relógio ativo %.3f permaneceu fixo; espera por ator confirmada" % before_pause)
	# Seed only the near-cap value; the actual visit and reinforcement remain the runtime path.
	acacia.weight = 0.84
	while play.active_seconds < acacia.next_reinforcement:
		await physics_frame
	await arrange()
	await complete(0, false, play.visit_serial)
	check(acacia.weight == 0.85 and is_equal_approx(favo.weight, 0.55), "teto 0,85 e isolamento")
	play.free()

func decision() -> void:
	await fixture()
	var actor := play.actors[0]
	var other := play.actors[1]
	var interest := play.interests[actor.actor_id]
	other.brain.fatigue = 0.8
	# Rerun the same physics decision with the same actor and context, changing only interest.
	play.set_physics_process(false)
	for member in play.actors:
		member.set_physics_process(false)
	actor.brain.curiosity = 0.59
	var scores: Array[float] = []
	var admitted: Array[bool] = []
	for weight in [0.50, 0.60]:
		interest.weight = weight
		play.ring_cooldown = 0.0
		var distance := (actor.position - play.ring.position).slide(Vector3.UP).length()
		scores.append(play.ring_score(actor, distance, false))
		play._physics_process(1.0 / 60.0)
		admitted.append(play.observer == actor)
	check(admitted == [false, true] and scores[0] < 0.30 and scores[1] >= 0.30, "mesmo contexto: peso altera admissão real")
	play.end_visit("prazo esgotado")
	check(is_equal_approx(interest.weight, 0.60) and interest.outcome == "prazo esgotado" and not actor.partnered, "cancelamento sem ganho nem punição")
	await arrange()
	interest.weight = 0.85
	other.brain.fatigue = 0.8
	actor.state = &"rest"
	play.ring_cooldown = 0.0
	play._physics_process(1.0 / 60.0)
	check(play.observer == null and actor.state == &"rest", "descanso veta peso alto")
	play.ring_cooldown = 0.0
	play.request_visit(true)
	check(play.ring_result == "indisponível" and interest.weight == 0.85, "recusa por clique sem reforço")
	actor.wait_here()
	var wall := obstacle()
	await physics_frame
	play.ring_cooldown = 0.0
	play._physics_process(1.0 / 60.0)
	check(play.observer == null and interest.weight == 0.85, "rota bloqueada veta peso alto")
	print("decisão real · 0,50 => %.3f (%s) · 0,60 => %.3f (%s) · descanso/rota vetam 0,85" % [
			scores[0], admitted[0], scores[1], admitted[1]])
	wall.free()
	play.free()

func interrupted_route() -> void:
	await fixture()
	var actor := play.actors[0]
	play.actors[1].brain.fatigue = 0.8
	play.ring_cooldown = 0.0
	play.request_visit(true)
	check(play.observer == actor, "início com rota livre")
	obstacle()
	for tick in 180:
		await physics_frame
		if play.observer == null:
			break
	var interest := play.interests[actor.actor_id]
	check(interest.outcome == "caminho ocupado" and interest.weight == 0.50 and not actor.partnered,
			"obstáculo real interrompe sem reforço")
	print("obstáculo após admissão · %s · %.3f" % [interest.outcome, interest.weight])
	play.free()

func natural_and_save() -> void:
	await fixture(false)
	check(play.session.source == "novo" and play.session.writable, "perfil social sintético novo")
	var captured := false
	var social_completed := false
	var learned: Dictionary = {}
	for tick in 10800:
		await physics_frame
		social_completed = social_completed or play.result == "conclusão"
		for id in play.interests:
			if play.interests[id].weight > 0.50:
				learned[id] = true
		if not capture_path.is_empty() and not captured and social_completed and learned.size() == 2:
			await RenderingServer.frame_post_draw
			if "último resultado concluída" in play.get_node("Diagnostics/Status").text:
				captured = root.get_texture().get_image().save_png(capture_path) == OK
		if social_completed and learned.size() == 2 and (capture_path.is_empty() or captured):
			break
	check(social_completed and learned.size() == 2, "cena padrão: convivência social e aprendizagem dos dois")
	check(capture_path.is_empty() or captured, "captura do painel ambiental")
	play.free()
	var storage := Learning.Session.Storage.new(Learning.LEARNING_PROFILE)
	var saved := storage.inspect(storage.path)
	check(saved.state == "valid" and Duo.valid(saved.doc), "save social contém somente esquema V1")
	if saved.state == "valid":
		var doc: Dictionary = saved.doc.minilife_duo
		print("cena padrão · aprenderam %s · social %s · V1 %s · geração %d · seq %d · companhia %.6f/%.6f" % [
				learned.keys(), social_completed, saved.state, doc.generation, doc.last_seq,
				doc.actors.princess.company_weight, doc.actors.pet.company_weight])

func reopen() -> void:
	await fixture(false)
	var saved := play.session.storage.inspect(play.session.storage.path)
	check(saved.state == "valid" and Duo.valid(saved.doc) and play.session.confirmed > 0, "V1 válido no segundo processo")
	if saved.state == "valid":
		var doc: Dictionary = saved.doc.minilife_duo
		var restored := play.session.duo.snapshot(play.session.generation)
		check(JSON.parse_string(JSON.stringify(restored, "", true, true)) == saved.doc, "snapshot social integral restaurado")
		check(doc.actors.princess.social_counts.completed > 0 and doc.actors.pet.social_counts.completed > 0,
				"conclusões sociais sobrevivem à reabertura")
		print("reabertura · ambiental %.2f/%.2f · V1 %s · geração %d · seq %d · companhia %.6f/%.6f" % [
				play.interests[&"princess"].weight, play.interests[&"pet"].weight, saved.state, doc.generation, doc.last_seq,
				doc.actors.princess.company_weight, doc.actors.pet.company_weight])
	play.free()

func run() -> void:
	if "--reopen" in OS.get_cmdline_user_args():
		await reopen()
	else:
		await reinforcement()
		await decision()
		await interrupted_route()
		await natural_and_save()
	print("ring_learning_smoke: ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
