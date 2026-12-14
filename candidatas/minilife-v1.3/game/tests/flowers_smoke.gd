extends "res://tests/personality_smoke.gd"

const FlowersScene := preload("res://pilot/flowers/flowers.tscn")
const Flowers := preload("res://pilot/flowers/flowers.gd")
const Actor := preload("res://pilot/social/social_actor.gd")
var garden: Flowers

func run() -> void:
	var base := OS.get_environment("FLOWERS_TEST_ROOT").replace("\\", "/")
	var args := OS.get_cmdline_user_args()
	if base.is_empty() or args.size() != 1:
		quit(2)
		return
	garden = FlowersScene.instantiate()
	play = garden
	lab = garden
	check(garden.folder == Flowers.FLOWERS_PROFILE, "namespace exclusivo")
	var mode := args[0]
	if mode in ["choices", "visits"]:
		garden.folder = garden.folder.path_join(mode)
	root.add_child(garden)
	var path := ProjectSettings.globalize_path(garden.folder)
	check(garden.session.storage.path.begins_with(path + "/") and garden.environmental.path.begins_with(path + "/"),
			"ambos os arquivos no perfil sintético")
	print("Isolamento sintético: ", garden.folder)
	garden.flower_cooldown = 200.0
	var snapshot_file := base.path_join("expected.json")
	match mode:
		"choices":
			await compare_objects()
		"visits":
			await flower_visits()
		"writer":
			await write_session(garden, snapshot_file)
		"reader":
			await read_session(garden, snapshot_file)
		_:
			check(false, "modo desconhecido")
	garden.free()
	print(mode, " ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)

func setup(actor: Actor, point: Vector3) -> void:
	garden.cooldown = 200.0
	garden.ring_cooldown = 200.0
	garden.flower_cooldown = 200.0
	garden.actor_cooldowns.clear()
	var other: Actor = garden.actors[1 - garden.actors.find(actor)]
	other.position = Vector3(0, 0.03, -3.0)
	other.wait_here()
	other.brain.fatigue = 0.80
	actor.position = point
	actor.wait_here()
	actor.brain.fatigue = 0.10
	actor.brain.curiosity = 0.85
	await physics_frame
	await physics_frame

func choose_both() -> void:
	garden.ring_cooldown = 0.0
	garden.flower_cooldown = 0.0
	garden._physics_process(0.0)

func compare_objects() -> void:
	garden.set_physics_process(false)
	for actor in garden.actors:
		actor.set_physics_process(false)
	var acacia := garden.actors[0]
	var favo := garden.actors[1]
	acacia.company = 0.70
	favo.company = 0.70
	check(is_equal_approx(garden.company_score(acacia), 0.73)
			and is_equal_approx(garden.company_score(favo), 0.70), "tendência de companhia aprovada")
	var axis := (garden.ring.position - garden.flowers.position).normalized()
	var middle := (garden.ring.position + garden.flowers.position) * 0.5 + Vector3.UP * 0.03
	var near_flowers := middle - axis * 0.06
	await setup(acacia, near_flowers)
	choose_both()
	check(garden.visiting_flowers and garden.observer == acacia, "flores vencem com pesos neutros")
	var natural := garden.last_score
	garden.end_visit("fixture")
	await setup(acacia, near_flowers)
	choose_both()
	check(garden.visiting_flowers and garden.observer == acacia, "mesmo contexto repete vencedor sem alternância")
	garden.end_visit("fixture")
	await setup(acacia, near_flowers)
	garden.interests[acacia.actor_id].weight = 0.75
	garden.session.duo.profiles.princess.weight = 0.80
	var distance := (near_flowers - garden.flowers.position).slide(Vector3.UP).length()
	check(is_equal_approx(garden.flower_score(acacia, distance, false), natural), "pesos não entram no score das flores")
	choose_both()
	check(garden.observer == acacia and not garden.visiting_flowers and garden.active_visit_id > 0,
			"memória ambiental vence no mesmo contexto")
	print("Acácia: flores %.3f, argola aprendida %.3f" % [natural, garden.last_score])
	garden.end_visit("fixture")
	await setup(favo, near_flowers)
	choose_both()
	check(garden.observer == favo and not garden.visiting_flowers,
			"+.03 de Favo vence no mesmo contexto")
	print("Favo: argola com tendência %.3f" % garden.last_score)
	garden.end_visit("fixture")
	await setup(favo, near_flowers - axis * 0.6)
	choose_both()
	check(garden.observer == favo and garden.visiting_flowers, "distância supera tendência")
	garden.end_visit("fixture")
	garden.interests[acacia.actor_id].weight = 0.50
	var winners := {}
	for i in 12:
		await setup(acacia, middle)
		choose_both()
		check(garden.last_reason == "empate · sorteio", "empate explícito")
		winners[garden.last_object] = true
		garden.end_visit("fixture")
	check(winners.size() == 2, "empate admite os dois objetos")
	print("Empates no mesmo contexto: ", winners.keys())

func flower_visits() -> void:
	for i in 2:
		await full_flower_visit(i, false)
		await full_flower_visit(i, true)
	var actor := garden.actors[0]
	var other := garden.actors[1]
	var point := garden.flowers.position + Vector3(0, 0.03, -2.3)
	garden.set_physics_process(false)
	await setup(actor, point)
	actor.state = &"rest"
	garden.flower_cooldown = 0.0
	garden.tap_collider(garden.flowers)
	check(not garden.observer and "sem visitante" in garden.request_feedback and actor.state == &"rest",
			"descanso e fadiga recusam pedido")
	actor.wait_here()
	var wall := StaticBody3D.new()
	var hitbox := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.0, 0.2)
	hitbox.shape = box
	wall.add_child(hitbox)
	garden.add_child(wall)
	wall.position = point + Vector3(0, 0.50, 0.75)
	await physics_frame
	await physics_frame
	garden.flower_cooldown = 0.0
	garden.tap_collider(garden.flowers)
	check(not garden.observer and "rota segura" in garden.request_feedback, "obstáculo recusa antes da admissão")
	wall.position += Vector3.RIGHT * 8.0
	await physics_frame
	await physics_frame
	garden.flower_cooldown = 0.0
	garden.tap_collider(garden.flowers)
	check(garden.observer == actor, "pedido admitido antes do bloqueio")
	wall.position -= Vector3.RIGHT * 8.0
	garden.set_physics_process(true)
	for tick in 180:
		await physics_frame
		if not garden.observer:
			break
	check(garden.flower_result == "caminho ocupado" and not actor.partnered, "colisão real cancela e libera")
	wall.free()
	garden.set_physics_process(false)
	for outcome in ["pausa para descansar", "prazo esgotado", "afastamento da margem", "cancelada pelo jogador"]:
		await setup(actor, point)
		var before := snapshots(garden)
		garden.flower_cooldown = 0.0
		garden.tap_collider(garden.flowers)
		match outcome:
			"pausa para descansar":
				actor.brain.fatigue = 0.67
			"prazo esgotado":
				garden.ring_deadline = 0.0
			"afastamento da margem":
				garden.observing = true
			"cancelada pelo jogador":
				var escape := InputEventKey.new()
				escape.physical_keycode = KEY_ESCAPE
				escape.pressed = true
				garden._unhandled_key_input(escape)
		garden._physics_process(0.0)
		check(garden.flower_result == outcome and not garden.observer and not actor.partnered, outcome)
		check(before == snapshots(garden), "cancelamento sem aprendizagem: " + outcome)
	await setup(actor, point)
	garden.cooldown = 0.0
	garden.invite(other, true)
	garden.flower_cooldown = 0.0
	garden.tap_collider(garden.flowers)
	check(not garden.observer and garden.phase == &"convite", "companhia reserva antes das flores")
	garden._physics_process(0.0)
	print("Vetos: descanso, intervalo, bloqueio físico antes/depois, fadiga, prazo, afastamento, Escape e companhia.")

func full_flower_visit(index: int, player: bool) -> void:
	var actor := garden.actors[index]
	var other := garden.actors[1 - index]
	var point := garden.flowers.position + Vector3(0, 0.03, -2.3)
	await setup(actor, point)
	other.brain.fatigue = 0.10
	other.brain.curiosity = 0.0
	var other_start := other.position
	other.walk_to(other.position + Vector3(0, 0, -0.6))
	var ring_before := garden.snapshot_ring()
	var social_before: Dictionary = garden.session.duo.profiles[actor.actor_id].snapshot()
	var start_tick := garden.active_seconds
	var camera := root.get_camera_3d()
	garden.flower_cooldown = 0.0
	if player:
		actor.brain.curiosity = 0.20
		var screen_point := camera.unproject_position(garden.flowers.global_position + Vector3.UP * 0.24)
		for pressed in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = screen_point
			click.button_index = MOUSE_BUTTON_LEFT
			click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			click.pressed = pressed
			root.push_input(click, true)
	await physics_frame
	await physics_frame
	check(garden.visiting_flowers and garden.observer == actor and garden.active_visit_id == 0,
			"admissão exclusiva de flores %s/%s" % [actor.actor_id, player])
	check((garden.last_reason == "pedido do jogador") == player, "origem da visita")
	garden.tap_collider(other)
	garden.tap_collider(garden.proxy)
	garden.tap_collider(garden.flowers)
	check(garden.phase == &"livre" and not garden.nearby() and not other.partnered and not garden.playing
			and garden.observer == actor and "indisponível" in garden.request_feedback,
			"toques durante a visita não iniciam nem enfileiram ações")
	var safe := true
	var pause_ticks := 0
	var radius: float = actor.get_node("CollisionShape3D").shape.radius + Flowers.FLOWERS_RADIUS
	for tick in 780:
		await physics_frame
		if not garden.observer:
			break
		safe = safe and garden.inside_clearing(actor, actor.position) and not actor.is_on_wall() \
				and (actor.position - garden.flowers.position).slide(Vector3.UP).length() > radius
		if garden.observing and garden.flower_feedback.visible and actor.state == &"idle":
			pause_ticks += 1
	check(safe and pause_ticks >= 299 and garden.flower_result == "concluída"
			and not actor.partnered and is_finite(actor.remaining), "margem, pausa idle e retorno")
	check(other.position.distance_to(other_start) > 0.20, "outro ator continua sua rotina")
	check(ring_before == garden.snapshot_ring() and social_before == garden.session.duo.profiles[actor.actor_id].snapshot(),
			"visita não aplica reforço nem evento individual ou social ao visitante")
	garden.tap_collider(garden.flowers)
	check(garden.observer == null and "intervalo" in garden.request_feedback, "intervalo entre visitas")
	print("%s / %s: margem segura, observação %.2f s, visita %.2f s, outro ator livre, sem reforço" % [
			actor.actor_id, garden.last_reason, pause_ticks / 60.0, garden.active_seconds - start_tick])
