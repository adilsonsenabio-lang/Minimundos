extends SceneTree

var failures := {}

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
		failures[message] = true
		push_error(message)

func run() -> void:
	var pilot := preload("res://pilot/pilot.tscn").instantiate()
	root.add_child(pilot)
	var a = pilot.get_node("Acacia")
	var f = pilot.get_node("Favo")
	var actors := [a, f]
	var start := [a.position, f.position]
	var moved := [false, false]
	var rested := [false, false]
	var facing := [false, false]
	var independent := false
	for tick in 2400:
		await physics_frame
		for i in 2:
			var actor = actors[i]
			check(Vector2(actor.position.x, actor.position.z).length() < 6.2, "limite da clareira")
			check(actor.position.y > -0.05 and actor.position.y < 0.15, "altura do piso")
			if tick > 20:
				check(actor.is_on_floor(), "contato com piso")
			check(actor.visual.player.current_animation == actor.visual.clips[actor.state], "clipe ativo")
			moved[i] = moved[i] or actor.position.distance_to(start[i]) > 0.5
			rested[i] = rested[i] or (actor.state == &"rest" and actor.get_real_velocity().length() < 0.05)
			var direction: Vector3 = actor.get_real_velocity()
			if direction.length() > 0.4:
				facing[i] = facing[i] or actor.visual.basis.z.dot(direction.normalized()) > 0.99
		check(a.position.distance_to(f.position) > 1.04, "separação dos corpos")
		independent = independent or (a.state == &"walk" and f.state == &"walk" and a.target != f.target)
		if tick == 120:
			paused = true
			var held := [a.position, f.position, a.remaining, f.remaining, a.visual.player.current_animation_position]
			for frame in 15:
				await physics_frame
			check(held == [a.position, f.position, a.remaining, f.remaining, a.visual.player.current_animation_position], "pausa")
			paused = false
	check(independent and moved.all(func(v): return v) and rested.all(func(v): return v) and facing.all(func(v): return v), "ciclo autônomo da dupla")
	# Put the stationary pet directly across the princess's route.
	f.set_physics_process(false)
	f.position = Vector3(0, 0, 0)
	a.position = Vector3(-2, 0, 0)
	a.start_walk()
	a.target = Vector3(2, 0, 0)
	a.remaining = 10.0
	var hit := false
	var recovered := false
	for tick in 240:
		await physics_frame
		for index in a.get_slide_collision_count():
			hit = hit or a.get_slide_collision(index).get_collider() == f
		if hit and a.target != Vector3(2, 0, 0) and a.position.distance_to(f.position) > 1.3:
			recovered = true
	check(hit and recovered, "colisão e recuperação")
	print("pilot_smoke: ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
