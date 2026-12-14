extends "res://tests/flowers_smoke.gd"

const MultiScene := preload("res://pilot/multi_interest/multi_interest.tscn")
const MultiInterest := preload("res://pilot/multi_interest/multi_interest.gd")
var multi: MultiInterest

func run() -> void:
	var base := OS.get_environment("FLOWERS_TEST_ROOT").replace("\\", "/")
	var roaming := OS.get_environment("APPDATA").replace("\\", "/")
	var local := OS.get_environment("LOCALAPPDATA").replace("\\", "/")
	var args := OS.get_cmdline_user_args()
	if base.is_empty() or roaming != base.path_join("roaming") or local != base.path_join("local") \
			or not OS.get_user_data_dir().replace("\\", "/").begins_with(roaming + "/") or args.size() != 1:
		push_error("Perfil Windows sintético obrigatório")
		quit(2)
		return

	multi = MultiScene.instantiate()
	garden = multi
	play = multi
	lab = multi
	check(multi.folder == MultiInterest.MULTI_INTEREST_PROFILE, "namespace isolado")
	var mode := args[0]
	if mode in ["choices", "visits"]:
		multi.folder = multi.folder.path_join(mode)
	root.add_child(multi)
	var path := ProjectSettings.globalize_path(multi.folder)
	check(path.begins_with(roaming + "/") and multi.session.storage.path.begins_with(path + "/")
			and multi.environmental.path.begins_with(path + "/"), "armazenamento no perfil sintético")
	check(multi.active_seconds == 0.0 and multi.flower_visit_serial == 0
			and flower_weights() == Vector2(0.50, 0.50)
			and multi.flower_wait(&"princess") == 0.0 and multi.flower_wait(&"pet") == 0.0,
			"flores iniciam neutras antes do primeiro tick")
	print("Perfil sintético: ", multi.folder, " · flores pré-tick ", flower_weights(), " · espera 0/0")
	multi.flower_cooldown = 200.0
	var snapshot_file := base.path_join("expected.json")
	match mode:
		"choices":
			await compare_learned_objects()
		"visits":
			await verify_visits()
		"writer":
			await full_flower_visit(0, false)
			await full_flower_visit(1, true)
			check(flower_weights().is_equal_approx(Vector2(0.60, 0.55)), "flores aprendidas antes de sair")
			multi.flower_cooldown = 200.0
			await write_session(multi, snapshot_file)
			check(flower_weights().is_equal_approx(Vector2(0.60, 0.55)) and multi.flower_visit_serial == 2,
					"conclusões de argola e companhia não reforçam flores")
			check(multi.session.storage.inspect(multi.session.storage.path).state == "valid"
					and multi.environmental.inspect(multi.environmental.path).state == "valid", "ambos os schemas V1 válidos")
			print("Sessão 1: flores ao fechar ", flower_weights())
		"reader":
			await read_session(multi, snapshot_file)
			check(flower_weights() == Vector2(0.50, 0.50), "somente flores resetam")
			await full_flower_visit(1, true)
			check(flower_weights().is_equal_approx(Vector2(0.50, 0.55)), "flores podem reaprender na nova sessão")
		_:
			check(false, "modo desconhecido")

	multi.free()
	for file in DirAccess.get_files_at(path):
		check(file in ["memory.json", "memory.json.bak", "environmental_memory.json", "environmental_memory.json.bak"],
				"somente arquivos V1: " + file)
	print(mode, " ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)

func flower_weights() -> Vector2:
	return Vector2(multi.flower_interests[&"princess"].weight, multi.flower_interests[&"pet"].weight)

func compare_learned_objects() -> void:
	await full_flower_visit(0, false)
	multi.set_physics_process(false)
	for actor in multi.actors:
		actor.set_physics_process(false)
	var acacia := multi.actors[0]
	var favo := multi.actors[1]
	var interest := multi.flower_interests[acacia.actor_id]
	var learned := interest.weight
	var axis := (multi.ring.position - multi.flowers.position).normalized()
	var middle := (multi.ring.position + multi.flowers.position) * 0.5 + Vector3.UP * 0.03
	var point := middle + axis * 0.04
	for weight in [0.50, learned]:
		await setup(acacia, point)
		interest.weight = weight
		choose_both()
		check(multi.observer == acacia and multi.visiting_flowers == (weight == learned),
				"mesmo contexto: argola neutra, flores aprendidas")
		print("Mesmo contexto · Acácia · flores %.2f · escolheu %s · score %.3f" % [
				weight, multi.last_object, multi.last_score])
		multi.end_visit("fixture")
	check(is_equal_approx(multi.flower_memory(acacia.actor_id), 0.020)
			and multi.flower_memory(favo.actor_id) == 0.0, "contribuições individuais")
	multi.interests[acacia.actor_id].weight = 0.85
	await setup(acacia, point)
	choose_both()
	check(multi.observer == acacia and not multi.visiting_flowers, "memória da argola prevalece")
	multi.end_visit("fixture")
	await setup(acacia, middle - axis * 0.50)
	choose_both()
	check(multi.observer == acacia and multi.visiting_flowers, "distância pode superar a argola aprendida")
	multi.end_visit("fixture")

	await setup(acacia, point)
	acacia.brain.fatigue = 0.80
	choose_both()
	check(not multi.observer, "cansaço veta as duas preferências")
	await setup(acacia, multi.flowers.position + Vector3(0, 0.03, -2.3))
	favo.position = multi.flowers.position + Vector3(0, 0.03, 2.3)
	favo.wait_here()
	favo.brain.fatigue = 0.10
	favo.brain.curiosity = 0.33
	acacia.brain.curiosity = 0.32
	interest.weight = 0.85
	await physics_frame
	await physics_frame
	check(is_equal_approx(multi.flower_score(acacia, 2.3, true), 0.32 - 2.3 / 8.0)
			and multi.flower_score(acacia, 2.3, false) > multi.flower_score(favo, 2.3, false),
			"pedido mantém score base; bônus inverteria ordenação")
	multi.flower_cooldown = 0.0
	multi.tap_collider(multi.flowers)
	check(multi.observer == favo and multi.flower_requested, "pedido escolhe Favo sem bônus e abaixo de 0,30")
	multi.end_visit("cancelada pelo jogador")
	print("Argola aprendida, distância, fadiga e ordem do pedido preservadas.")

func verify_visits() -> void:
	# The approved #75 fixture also exercises the real obstacle and contextual refusals.
	await flower_visits()
	var acacia := multi.flower_interests[&"princess"]
	var favo := multi.flower_interests[&"pet"]
	check(flower_weights().is_equal_approx(Vector2(0.60, 0.60))
			and acacia.reason == "visita interrompida"
			and favo.reason == "intervalo de aprendizagem ativo",
			"cancelamentos e recusas conservam pesos; repetição por ator respeita espera")

	var actor := multi.actors[0]
	await setup(actor, multi.flowers.position + Vector3(0, 0.03, -2.3))
	multi.set_physics_process(true)
	var before := multi.active_seconds
	var remaining := multi.flower_wait(actor.actor_id)
	check(remaining > 0.0, "pausa ensaiada com saldo positivo")
	multi.notification(NOTIFICATION_APPLICATION_PAUSED)
	for frame in 60:
		await process_frame
	check(paused and multi.active_seconds == before and multi.flower_wait(actor.actor_id) == remaining,
			"pausa não consome espera floral")
	multi.notification(NOTIFICATION_APPLICATION_RESUMED)
	while multi.active_seconds < acacia.next_reinforcement:
		await physics_frame
	check(multi.flower_wait(actor.actor_id) == 0.0
			and multi.active_seconds - acacia.next_reinforcement < 0.02, "liberação aos 30 s ativos")
	# Use a real ring visit while the subsequent flower visit is also eligible for learning.
	multi.flower_cooldown = 200.0
	await arrange()
	await complete(0, true)
	check(multi.remaining_wait(actor.actor_id) > 0.0 and multi.flower_wait(actor.actor_id) == 0.0,
			"espera da argola não bloqueia aprendizagem floral")
	await full_flower_visit(0, true)
	check(is_equal_approx(acacia.weight, 0.64) and is_equal_approx(multi.interests[actor.actor_id].weight, 0.55),
			"flor após 30 s reforça com espera da argola ativa")
	multi.flower_cooldown = 200.0
	while multi.flower_wait(actor.actor_id) > 0.0:
		await physics_frame
	acacia.weight = 0.84
	await full_flower_visit(0, false)
	check(acacia.weight == 0.85 and is_equal_approx(favo.weight, 0.60), "teto de 0,85 por ator")
	multi.flower_cooldown = 200.0
	while multi.flower_wait(actor.actor_id) > 0.0:
		await physics_frame
	await full_flower_visit(0, true)
	check(acacia.weight == 0.85 and acacia.reason == "limite de interesse atingido", "teto sem ganho adicional")
	var panel := multi.get_node("Diagnostics/Status") as Label
	panel.call("_process", 1.0)
	check("Flores (temporária)" in panel.text and "+0.070" in panel.text
			and "limite de interesse atingido" in panel.text, "diagnóstico floral")
	print("Pausa com %.2f s restantes · liberação aos 30 s ativos · argola independente · teto %.2f" % [
			remaining, acacia.weight])

func full_flower_visit(index: int, player: bool) -> void:
	var actor := multi.actors[index]
	var other := multi.actors[1 - index]
	await setup(actor, multi.flowers.position + Vector3(0, 0.03, -2.3))
	other.brain.fatigue = 0.10
	other.brain.curiosity = 0.0
	var other_start := other.position
	other.walk_to(other.position + Vector3(0, 0, -0.6))

	var weights := flower_weights()
	var interest := multi.flower_interests[actor.actor_id]
	var old_id := multi.flower_visit_serial
	var previous_weight := interest.weight
	var previous_deadline := interest.next_reinforcement
	var previous_ring_generation := multi.confirmed
	var ring_weights := Vector2(multi.interests[&"princess"].weight, multi.interests[&"pet"].weight)
	var social = multi.session.duo.profiles[actor.actor_id]
	var social_before: Dictionary = social.snapshot()
	social_before.erase("learning_wait_s")
	multi.flower_cooldown = 0.0
	if player:
		actor.brain.curiosity = 0.20
		var screen_point := root.get_camera_3d().unproject_position(multi.flowers.global_position + Vector3.UP * 0.24)
		for pressed in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = screen_point
			click.button_index = MOUSE_BUTTON_LEFT
			click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			click.pressed = pressed
			root.push_input(click, true)
	await physics_frame
	await physics_frame
	var id := multi.active_flower_visit_id
	check(multi.observer == actor and id > old_id and multi.active_visit_id == 0
			and multi.flower_requested == player, "admissão floral, ID próprio e origem")
	if multi.observer != actor:
		return
	multi.finish_flower_visit(id, "concluída")
	multi.finish_flower_visit(old_id, "cancelada pelo jogador")
	multi.tap_collider(multi.flowers)
	multi.tap_collider(multi.proxy)
	multi.tap_collider(other)
	check(multi.observer == actor and multi.active_flower_visit_id == id and flower_weights() == weights
			and multi.phase == &"livre" and not other.partnered and not multi.nearby()
			and "indisponível" in multi.request_feedback, "terminal prematuro, ID passado e cliques não reforçam")
	var duration := 0
	var safe := true
	for tick in 780:
		await physics_frame
		if not multi.observer:
			break
		if multi.observing:
			duration += 1
			safe = safe and multi.at_flower_margin(actor)
			if duration == 2:
				multi.finish_flower_visit(id, "concluída")
				check(multi.observer == actor and flower_weights() == weights, "observação parcial não reforça")
	check(safe and duration >= 299 and multi.flower_result == "concluída"
			and not actor.partnered and is_finite(actor.remaining), "margem segura, observação integral e rotina")
	check(other.position.distance_to(other_start) > 0.20, "outro personagem mantém a rotina")
	var new_social: Dictionary = social.snapshot()
	new_social.erase("learning_wait_s")
	check(new_social == social_before and multi.confirmed == previous_ring_generation
			and ring_weights == Vector2(multi.interests[&"princess"].weight, multi.interests[&"pet"].weight),
			"flor não altera memória social do visitante ou peso/geração da argola")
	var alpha := 0.10 if player else 0.20
	var expected := minf(0.85, previous_weight + alpha * (1.0 - previous_weight)) \
			if multi.active_seconds >= previous_deadline else previous_weight
	check(is_equal_approx(interest.weight, expected) and flower_weights()[1 - index] == weights[1 - index],
			"reforço correto e exclusivo")
	if expected > previous_weight:
		check(is_equal_approx(multi.flower_wait(actor.actor_id), 30.0), "novo saldo de 30 s ativos")
	var after := flower_weights()
	multi.finish_flower_visit(id, "concluída")
	multi.finish_flower_visit(id, "cancelada pelo jogador")
	multi.tap_collider(multi.flowers)
	check(multi.active_flower_visit_id == 0 and multi.flower_visit_serial == id
			and flower_weights() == after and "intervalo" in multi.request_feedback,
			"terminal duplicado e pedido durante intervalo não reforçam")
	print("Flores #%d · %s · %.3f → %.3f · espera %.2f s · observação %.2f s · %s" % [
			id, actor.actor_id, previous_weight, interest.weight, multi.flower_wait(actor.actor_id),
			duration / 60.0, interest.reason])
