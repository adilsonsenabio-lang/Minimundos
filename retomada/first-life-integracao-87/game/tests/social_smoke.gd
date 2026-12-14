extends SceneTree

const Scene := preload("res://pilot/social/social.tscn")
var failures := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok and not failures.has(label):
		failures[label] = true
		push_error(label)

func touch(index: int, point: Vector2, down: bool, device := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	event.device = device
	root.push_input(event, true)

func run() -> void:
	var lab := Scene.instantiate()
	root.add_child(lab)
	var a = lab.actors[0]
	var f = lab.actors[1]
	for tick in 4:
		await physics_frame
	check(lab.counts.get("convite/pet") == 1 and lab.counts.get("recusa/princess") == 1, "Favo convida e Acácia prioriza descanso")
	a.wait_here()
	a.brain.fatigue = 0.1
	a.company = 0.98
	f.company = 0.5
	lab.cooldown = 0.0
	for tick in 3:
		await physics_frame
	check(lab.counts.get("convite/princess") == 1 and lab.counts.get("aceite/pet") == 1, "iniciativa de Acácia e aceite")
	lab.invite(f, true)
	check(not lab.counts.has("convite/jogador"), "bloqueia convite cruzado")
	var held := [lab.deadline, a.position, f.position]
	lab.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	for tick in 20:
		await physics_frame
	check(held == [lab.deadline, a.position, f.position], "pausa")
	lab.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await physics_frame
	check(is_equal_approx(held[0] - lab.deadline, 1.0 / 60.0), "retoma um tick")
	var initial_gap: float = a.position.distance_to(f.position)
	var stroll: Array = []
	var oriented := false
	for tick in 750:
		await physics_frame
		check(a.position.distance_to(f.position) >= 1.04, "separação")
		if lab.phase == &"passeio" and stroll.is_empty():
			stroll = [a.position, f.position]
			check(a.position.distance_to(f.position) < initial_gap - 0.4, "aproximação física")
		if lab.phase == &"companhia":
			var direction: Vector3 = (f.position - a.position).normalized()
			oriented = oriented or (a.visual.basis.z.dot(direction) > 0.98 and f.visual.basis.z.dot(-direction) > 0.98)
		if lab.result == "conclusão":
			break
	check(oriented and stroll.size() == 2 and a.position.distance_to(stroll[0]) > 0.5 and f.position.distance_to(stroll[1]) > 0.5, "passeio real e orientação mútua")
	check(lab.result == "conclusão" and not a.partnered and not f.partnered and is_finite(a.remaining) and is_finite(f.remaining), "retorno à IA")

	for actor in lab.actors:
		actor.wait_here()
		actor.brain.fatigue = 0.1
		actor.company = 0.5
	var camera := root.get_camera_3d()
	var point := camera.unproject_position(f.get_node("CollisionShape3D").global_position)
	touch(0, point, true)
	touch(1, point + Vector2.RIGHT * 30, true)
	touch(1, point, false)
	touch(0, point, false)
	touch(0, point, true)
	var drag := InputEventScreenDrag.new()
	drag.position = point + Vector2.RIGHT * 20
	root.push_input(drag, true)
	touch(0, point, false)
	touch(0, point, true, InputEvent.DEVICE_ID_EMULATION)
	touch(0, point, false, InputEvent.DEVICE_ID_EMULATION)
	check(not lab.tap_pending, "ignora pan, arrasto e emulação")
	for actor in [f, a]:
		lab.cooldown = 0.0
		point = camera.unproject_position(actor.get_node("CollisionShape3D").global_position)
		touch(0, point, true)
		touch(0, point, false)
		touch(0, point, false)
		await physics_frame
		check(lab.inviter == actor and lab.origin == "jogador" and lab.get_node("Feedback").visible, "seleção pelo toque e confirmação")
		lab.deadline = 0.001
		await physics_frame
		check(lab.result == "cancelamento" and not a.partnered and not f.partnered, "timeout libera a dupla")
	check(lab.counts.get("convite/jogador") == 2, "um evento por toque")
	var entries: int = lab.counts.size()
	for repeat in 10005:
		lab.record("convite", "jogador")
	check(lab.counts.size() == entries and lab.counts["convite/jogador"] == 9999, "agregados limitados")
	var fresh := Scene.instantiate()
	check(fresh.counts.is_empty(), "nova sessão vazia")
	fresh.free()
	print("social_smoke: ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
