extends SceneTree

const Brain := preload("res://pilot/lab/brain.gd")
var failures := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok and not failures.has(message):
		failures[message] = true
		push_error(message)

func pose(actor) -> Array:
	return [actor.position, actor.remaining, actor.brain.fatigue, actor.brain.curiosity,
			actor.visual.player.current_animation_position]

func run() -> void:
	var brain := Brain.new(&"princess")
	var here := Vector2.ZERO
	var near := Vector2.RIGHT
	var tired := brain.choose(here, near)
	brain.fatigue = 0.6
	var moderate := brain.choose(here, near)
	check(tired.id == "rest" and moderate.id == "rest" and tired.duration > moderate.duration and moderate.duration > 3.6, "duração contextual")
	brain.fatigue = 0
	brain.curiosity = 1
	check(brain.choose(here, near).id == "explore", "escolha pela necessidade")
	check(brain.choose(here, Vector2(7, 0)).id == "rest", "alvo fora da clareira")

	var lab := preload("res://pilot/lab/lab.tscn").instantiate()
	root.add_child(lab)
	var acacia = lab.get_node("Acacia")
	var favo = lab.get_node("Favo")
	var rested := {}
	var explored := {}
	var split := false
	for tick in 2400:
		await physics_frame
		for actor in [acacia, favo]:
			if actor.state == &"walk":
				explored[actor.actor_id] = true
				check(Vector2(actor.target.x, actor.target.z).length() <= 5.81, "destino seguro")
			if actor.state == &"rest" and actor.remaining > 4:
				rested[actor.actor_id] = true
			check(Vector2(actor.position.x, actor.position.z).length() <= 6 and actor.position.y >= -0.05, "trajeto na clareira")
			check(actor.visual.player.current_animation == actor.visual.clips[actor.state], "animação da ação")
		split = split or (acacia.state == &"rest" and favo.state == &"walk")
		if tick == 120:
			var before := [pose(acacia), pose(favo)]
			lab.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			for frame in 60:
				await physics_frame
			check(paused and before == [pose(acacia), pose(favo)], "pausa de ambos")
			lab.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			await physics_frame
			check(not paused and is_equal_approx(before[0][1] - acacia.remaining, 1.0 / 60), "retoma um tick sem compensação")
	check(split and rested.size() == 2 and explored.size() == 2, "ciclo independente da dupla")
	check(acacia.brain.memory != favo.brain.memory, "memórias individuais")
	check("utilidade" in lab.get_node("Diagnostics/Status").text, "diagnóstico")
	print("lab_smoke: ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
