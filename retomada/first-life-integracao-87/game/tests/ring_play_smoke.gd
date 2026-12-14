extends "res://tests/ring_smoke.gd"

const PlayScene := preload("res://pilot/ring/ring_play.tscn")
const Play := preload("res://pilot/ring/ring_play.gd")
var play: Play

func fixture(controlled := true) -> void:
	play = PlayScene.instantiate()
	lab = play
	check(play.folder == Play.PLAY_PROFILE, "namespace V2 independente")
	play.folder = Play.PLAY_PROFILE.path_join("smoke-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.add_child(play)
	check(play.session.writable and play.session.source == "novo", "perfil sintético gravável")
	if controlled:
		play.cooldown = 200.0
		play.ring_cooldown = 200.0
		for i in 2:
			var actor := play.actors[i]
			actor.position = play.home + Vector3(-2.4 if i == 0 else 2.4, 0.02, 0)
			actor.wait_here()
			actor.brain.fatigue = 0.1
			actor.brain.curiosity = 0.9
	await physics_frame
	await physics_frame

func ring_hit(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 0.01)
	return play.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == play.proxy

func visit(index: int, player: bool) -> void:
	await fixture()
	var actor := play.actors[index]
	var other := play.actors[1 - index]
	other.position = play.home + Vector3(0, 0.02, -4.6)
	other.walk_to(other.position + Vector3.RIGHT * 0.4)
	var other_start := other.position
	var visual := play.ring.get_node("RingVisual") as Node3D
	var segments := play.proxy.shape_owner_get_owner(play.proxy.get_shape_owners()[0]) as CollisionShape3D
	check(play.proxy is AnimatableBody3D and play.proxy.get_shape_owners().size() == 12, "12 segmentos no corpo animável")
	play.ring_cooldown = 0.0
	if player:
		actor.brain.curiosity = 0.20
		tap(index == 0)
		tap(index == 0)
	await physics_frame
	check(play.observer == actor and not other.partnered, "início exclusivo")
	check(play.ring_origin == ("jogador" if player else "autônoma"), "origem")
	var pause_frames := 0
	var moving_frames := 0
	var previous := play.ring.position
	var follower_start := actor.position
	for tick in 720:
		await physics_frame
		if play.observer == null:
			break
		var current := play.ring.position
		var step := current.distance_to(previous)
		check(is_zero_approx(current.y) and current.distance_to(play.home) <= Play.HOME_RADIUS, "chão e alcance")
		var cylinder: CylinderShape3D = actor.get_node("CollisionShape3D").shape
		check((current - actor.position).slide(Vector3.UP).length() > Play.OUTER_RADIUS + cylinder.radius, "sem contato com o seguidor")
		if play.observing and not play.playing:
			pause_frames += 1
			follower_start = actor.position
			check(current == play.home and actor.state == &"idle" and play.ring_feedback.visible, "pausa com sinal discreto")
		if step > 0.0:
			moving_frames += 1
			check(step <= actor.walk_speed() / 60.0 + 0.0001, "passos físicos contínuos")
			check(visual.global_position.is_equal_approx(play.ring.global_position)
					and segments.global_position.is_equal_approx(visual.global_position)
					and ring_hit(current + Vector3.RIGHT * 0.3), "malha e colisão sincronizadas durante deslocamento")
			if moving_frames == 3:
				tap_repeatedly(index)
		previous = current
	var distance := play.home.distance_to(play.ring.position)
	var followed := follower_start.distance_to(actor.position)
	var old_rim := play.home + (play.home - play.ring.position).normalized() * 0.30
	check(pause_frames >= 60 and moving_frames > 8 and is_equal_approx(distance, play.slide_distance), "pausa e deslizamento completo")
	check(followed > 0.44 and followed < 0.76, "acompanhamento curto")
	check(not ring_hit(old_rim) and not ring_hit(play.ring.position), "colisão saiu da origem e mantém o furo")
	check(play.ring_result == "concluída" and not actor.partnered and is_finite(actor.remaining)
			and not play.ring_feedback.visible, "retorno à rotina")
	check(other.position.distance_to(other_start) > 0.15, "outro ator segue sua rotina")
	check(play.counts.is_empty() and play.session.duo.profiles[actor.actor_id].memory.ages.is_empty()
			and play.session.duo.profiles[actor.actor_id].weight == 0.5, "brincadeira sem evento social ou aprendizado")
	await physics_frame
	check(play.observer == null and not play.tap_pending and play.ring_cooldown > 0.0, "repetição sem fila")
	print(actor.actor_id, " ", play.ring_origin, " ", play.ring_result, " · argola %.3f m · ator %.3f m · pausa %d ticks" % [distance, followed, pause_frames])
	play.free()

func wait_for_slide() -> void:
	for tick in 420:
		await physics_frame
		if play.playing or play.observer == null:
			return

func slide_obstructions() -> void:
	await fixture()
	var actor := play.actors[0]
	var other := play.actors[1]
	other.brain.fatigue = 0.8
	play.ring_cooldown = 0.0
	play.request_visit(true)
	var wall := obstacle()
	# The wall closes both tangents and the outward lane just beyond the initial rim.
	wall.rotation.y = PI * 0.5
	wall.position = play.home + Vector3(0.05, 0.5, 0.49)
	var opposite := wall.duplicate() as StaticBody3D
	opposite.position.z -= 0.98
	play.add_child(opposite)
	var forward := obstacle()
	forward.position = play.home + Vector3(0.49, 0.5, 0)
	await wait_for_slide()
	check(not play.playing and play.observer == null and play.ring.position == play.home
			and play.ring_result == "caminho ocupado", "obstáculos nos destinos recusam o deslizamento")
	wall.free()
	opposite.free()
	forward.free()
	await physics_frame
	actor.wait_here()
	play.actor_cooldowns.clear()
	play.ring_cooldown = 0.0
	play.request_visit(true)
	await wait_for_slide()
	check(play.playing, "rota liberada para testar entrada de outro ator")
	var direction := (play.slide_goal - play.home).normalized()
	var side := direction.cross(Vector3.UP)
	if side.dot(actor.position - play.home) > 0:
		side = -side # Enter from the ring side, away from the follower's lane.
	other.position = play.slide_goal + direction * 0.15 + side * 1.3
	other.walk_to(other.position - side * 1.2)
	other.stride *= 2.2
	var other_start := other.position
	for tick in 180:
		await physics_frame
		if play.observer == null:
			break
	var stopped := play.ring.position
	await physics_frame
	var traveled := stopped.distance_to(play.home)
	check(traveled > 0.01 and traveled < play.slide_distance and stopped == play.ring.position
			and play.ring_result == "caminho ocupado" and not actor.partnered, "entrada dinâmica interrompe em posição segura")
	check(other.position.distance_to(other_start) > 0.15 and not other.partnered, "entrada pelo controlador do outro ator")
	print("obstáculos · partida 0 m · argola %.3f m · outro ator %.3f m · %s" % [traveled, other.position.distance_to(other_start), play.ring_result])
	play.free()

func bounds_and_contact() -> void:
	await fixture()
	var actor := play.actors[0]
	var collision := KinematicCollision3D.new()
	var start := actor.global_transform.translated(Vector3.UP * 0.035)
	check(actor.test_move(start, Vector3.RIGHT * 2.4, collision) and collision.get_collider() == play.proxy,
			"o corpo do ator colide com a borda física")
	var limit := minf(Play.Actor.Brain.Snapshot.RADIUS, actor.terrain.radius * actor.terrain.clearing_ratio - 1.0)
	play.set_physics_process(false)
	play.observer = actor
	play.ring.position = Vector3.RIGHT * (limit - Play.OUTER_RADIUS - 0.15)
	actor.position = play.ring.position + Vector3.LEFT * 1.25
	await physics_frame
	check(not play.lanes_clear(Vector3.RIGHT * 0.65, Vector3.ZERO), "margem veta o destino da argola")
	play.ring.position = Vector3.ZERO
	actor.position = Vector3.RIGHT * (limit - 0.7)
	await physics_frame
	check(not play.lanes_clear(Vector3.LEFT * 0.65, Vector3.RIGHT * 0.65), "margem veta o destino do personagem")
	print("contato físico e margens · argola e personagem verificados")
	play.free()

func natural_run() -> void:
	await fixture(false)
	var completed: Dictionary = {}
	var social_completed := false
	var active_id := &""
	var captured := false
	for tick in 10800:
		await physics_frame
		if play.playing:
			active_id = play.observer.actor_id
			if not capture_path.is_empty() and not captured and play.ring_result == "deslocamento" \
					and play.ring.position.distance_to(play.slide_goal) < 0.38:
				root.get_camera_3d().zoom(0.55)
				await RenderingServer.frame_post_draw
				captured = root.get_texture().get_image().save_png(capture_path) == OK
		elif active_id != &"":
			if play.ring_result == "concluída":
				completed[active_id] = true
			active_id = &""
		social_completed = social_completed or play.result == "conclusão"
		if completed.size() == 2 and social_completed and (capture_path.is_empty() or captured):
			break
	check(completed.size() == 2 and social_completed, "cena padrão: os dois concluem e convivem socialmente")
	check(capture_path.is_empty() or captured, "captura de execução")
	play.session.flush()
	var saved := play.session.storage.inspect(play.session.storage.path)
	check(saved.state == "valid" and play.session.confirmed > 0, "memória V1 salva no perfil V2")
	print("cena padrão · conclusões ", completed.keys(), " · conclusão social ", social_completed, " · memória ", saved.state)
	play.free()

func run() -> void:
	for i in 2:
		await visit(i, false)
		await visit(i, true)
	await cancellations()
	await slide_obstructions()
	await bounds_and_contact()
	await natural_run()
	print("ring_play_smoke: ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
