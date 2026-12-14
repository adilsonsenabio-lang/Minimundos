extends SceneTree

const Scene := preload("res://pilot/ring/ring_lab.tscn")
const Lab := preload("res://pilot/ring/ring_lab.gd")
var failures: Dictionary = {}
var lab: Lab
var capture_path := ""

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			capture_path = argument.trim_prefix("--capture=")
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition and not failures.has(label):
		failures[label] = true
		push_error(label)

func fixture(controlled := true) -> void:
	lab = Scene.instantiate()
	check(lab.folder == Lab.PROFILE, "perfil padrão separado")
	lab.folder = Lab.PROFILE.path_join("smoke-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.add_child(lab)
	check(lab.session.writable and lab.session.source == "novo", "perfil sintético gravável")
	if not controlled:
		return
	lab.cooldown = 200.0
	lab.ring_cooldown = 200.0
	for i in lab.actors.size():
		var actor := lab.actors[i]
		actor.position = lab.ring.position + Vector3(-2.4 if i == 0 else 2.4, 0.02, 0)
		actor.wait_here()
		actor.brain.fatigue = 0.1
		actor.brain.curiosity = 0.9
	await physics_frame
	await physics_frame

func tap(mouse: bool) -> void:
	# Aim for the near rim of the original ring, leaving the hole unclickable.
	var camera := root.get_camera_3d()
	var near := camera.global_position - lab.ring.global_position
	near.y = 0.0
	var point := camera.unproject_position(lab.ring.global_position + near.normalized() * 0.30 + Vector3.UP * 0.07)
	for down: bool in [true, false]:
		var event: InputEvent
		if mouse:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			click.position = point
			click.pressed = down
			event = click
		else:
			var touch := InputEventScreenTouch.new()
			touch.position = point
			touch.pressed = down
			event = touch
		root.push_input(event, true)

func visit(index: int, player: bool) -> void:
	await fixture()
	var actor := lab.actors[index]
	var other := lab.actors[1 - index]
	var from := actor.position
	# Independent exploration outside ring sight stays active while the visit starts.
	other.position = lab.ring.position + Vector3(0.0, 0.01, -4.6)
	other.walk_to(other.position + Vector3.RIGHT * 0.4)
	var other_from := other.position
	lab.ring_cooldown = 0.0
	if player:
		actor.brain.curiosity = 0.20 # Voluntary invitation uses the same safe route.
		tap(index == 0)
		tap(index == 0)
	await physics_frame
	check(lab.observer == actor and not other.partnered, "início exclusivo %s %s" % [actor.actor_id, player])
	check(lab.ring_origin == ("jogador" if player else "autônoma"), "origem")
	var arrived := false
	var facing := false
	var observed_frames := 0
	for tick in 720:
		await physics_frame
		if lab.observer == null:
			break
		check(lab.inside_clearing(actor, actor.position) and not actor.is_on_wall(), "percurso dentro da clareira")
		var gap := Vector2(actor.position.x - lab.ring.position.x, actor.position.z - lab.ring.position.z).length()
		var body: CylinderShape3D = actor.get_node("CollisionShape3D").shape
		check(gap >= Lab.OUTER_RADIUS + body.radius, "separação da geometria")
		if lab.observing:
			arrived = true
			observed_frames += 1
			var direction := (lab.ring.position - actor.position).slide(Vector3.UP).normalized()
			facing = facing or actor.visual.basis.z.dot(direction) > 0.98
			check(actor.state == &"idle" and lab.ring_feedback.visible, "idle e marcador de observação")
			if observed_frames == 30:
				tap_repeatedly(index)
	check(arrived and facing and observed_frames >= 200 and actor.position.distance_to(from) > 0.8, "chegada, orientação e pausa real")
	check(lab.ring_result == "concluída" and not actor.partnered and is_finite(actor.remaining)
			and not lab.ring_feedback.visible, "retorno à rotina")
	check(other.position.distance_to(other_from) > 0.15, "outro ator continua caminhando")
	check(lab.counts.is_empty() and lab.session.duo.profiles[actor.actor_id].memory.ages.is_empty()
			and lab.session.duo.profiles[actor.actor_id].weight == 0.5, "visita sem evento social ou aprendizado")
	await physics_frame
	check(lab.observer == null and not lab.tap_pending, "nenhum pedido repetido enfileirado")
	print(actor.actor_id, " ", lab.ring_origin, " ", lab.ring_result, " · observação ", observed_frames, " ticks")
	lab.free()

func tap_repeatedly(index: int) -> void:
	var before := lab.ring_deadline
	for i in 4:
		tap(index == 0)
	check(lab.ring_deadline == before, "toques não reiniciam a visita")

func obstacle() -> StaticBody3D:
	var wall := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, 1.0, 1.4)
	var shape := CollisionShape3D.new()
	shape.shape = box
	wall.add_child(shape)
	wall.position = lab.ring.position + Vector3(-1.7, 0.5, 0)
	lab.add_child(wall)
	return wall

func cancellations() -> void:
	await fixture()
	var actor := lab.actors[0]
	var other := lab.actors[1]
	other.brain.fatigue = 0.8
	actor.state = &"rest"
	lab.ring_cooldown = 0
	tap(true)
	await physics_frame
	check(lab.ring_result == "indisponível" and actor.state == &"rest" and lab.observer == null, "recusa preserva descanso")
	actor.wait_here()
	var wall := obstacle()
	await physics_frame
	lab.ring_cooldown = 0
	tap(false)
	await physics_frame
	check(lab.observer == null and lab.ring_result == "indisponível", "rota bloqueada antes da escolha")
	wall.free()
	await physics_frame
	lab.ring_cooldown = 0
	lab.request_visit(true)
	check(lab.observer == actor, "rota reaberta")
	wall = obstacle()
	for tick in 180:
		await physics_frame
		if lab.observer == null:
			break
	check(lab.ring_result == "caminho ocupado" and not actor.partnered, "obstáculo durante caminhada libera ator")
	wall.free()
	await physics_frame
	lab.actor_cooldowns.clear()
	lab.ring_cooldown = 0
	lab.request_visit(true)
	check(lab.observer == actor, "início para testar prazo")
	if lab.observer:
		lab.ring_deadline = 0.001
	await physics_frame
	check(lab.ring_result == "prazo esgotado" and not actor.partnered and lab.counts.is_empty(), "timeout libera sem evento social")
	lab.free()

func natural_run() -> void:
	await fixture(false)
	var visits: Dictionary = {}
	var social_completed := false
	var captured := false
	for tick in 10800:
		await physics_frame
		if lab.observing:
			visits[lab.observer.actor_id] = true
			if not capture_path.is_empty() and not captured and lab.ring_deadline < Lab.OBSERVE_TIME - 1.0:
				root.get_camera_3d().zoom(0.55)
				await RenderingServer.frame_post_draw
				captured = root.get_texture().get_image().save_png(capture_path) == OK
				check(captured, "captura da cena padrão")
		social_completed = social_completed or lab.result == "conclusão"
		if visits.size() == 2 and social_completed and (capture_path.is_empty() or captured):
			break
	check(visits.size() == 2 and social_completed, "cena padrão: iniciativa dos dois e conclusão social")
	lab.session.flush()
	var saved := lab.session.storage.inspect(lab.session.storage.path)
	check(saved.state == "valid" and lab.session.confirmed > 0, "memória V1 no perfil sintético")
	print("cena padrão · observação ", visits.keys(), " · conclusão social ", social_completed)
	lab.free()

func run() -> void:
	await natural_run()
	for i in 2:
		await visit(i, false)
		await visit(i, true)
	await cancellations()
	print("ring_smoke: ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
