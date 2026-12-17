extends "res://tests/interacoes_qa.gd"

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("AUTONOMIA ", "PASS " if condition else "FAIL ", message)

func run() -> void:
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or not await fresh():
		quit(2)
		return
	check(OS.get_name() == "Windows" and Engine.get_version_info().string.begins_with("4.7.2")
			and life.experiences.generation == 0 and life.memories.generation == 0, "Windows, Godot 4.7.2 e perfil vazio")
	var camera := view.global_transform
	var last := {}
	var step := 0.0
	var unsafe := 0
	var overlap := 0
	var off_floor := 0
	var visited := {"princess": {}, "pet": {}}
	var returns := {}
	var reactions := {}
	var frames := 0
	var cursor := 0
	var interval := 0
	var still := true
	var ground: Ground = terrain.ground_paths()
	# This observation never sends input or changes the world, camera or drives.
	while life.active_seconds < 120.0:
		await physics_frame
		frames += 1
		still = still and view.global_transform.is_equal_approx(camera) and root.get_camera_3d() == view
		for actor: Actor in life.actors:
			var here := actor.position
			step = maxf(step, here.distance_to(last.get(actor.actor_id, here)))
			last[actor.actor_id] = here
			if frames > 10:
				if not actor.is_on_floor():
					off_floor += 1
				if here.y < -0.12 or not ground.heights.has(Ground.cell_at(here)):
					unsafe += 1
				if Actor.flat(here - life.puddle.position).length() < Actor.PUDDLE_RADIUS + actor.body.radius - 0.01:
					overlap += 1
			if not actor.reaction.is_empty() and absf(actor.pose.gaze_roll) > 0.07:
				reactions[actor.reaction.intent] = true
		if Actor.flat(acacia.position - favo.position).length() < acacia.body.radius + favo.body.radius - 0.01:
			overlap += 1
		while cursor < events.size():
			var event := events[cursor]
			cursor += 1
			if event.evento == "parada":
				visited[event.ator][event.regiao] = event.posicao
				check(event.ator != &"pet" or event.fala == "", "Favo sem fala")
			elif event.evento == "conclusao":
				returns[event.ator] = event.posicao
		while interval < terminals.size():
			var event := terminals[interval]
			interval += 1
			if event.outcome == "completed" and event.id in ["ball", "flowers", "ring", "puddle", "explore"]:
				var key: String = event.id
				if key == "explore":
					key = life.last_autonomous_decisions[event.actor].get("destino", "explore")
				visited[event.actor][key] = Exploration.coordinates(life.targets[event.actor].position)
		if frames in [100, 205, 965, 1090, 1850, 3450, 4830, 6450]:
			if DisplayServer.get_name() != "headless":
				RenderingServer.force_draw(false)
				var image := root.get_texture().get_image()
				var folder := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA_OUT")
				check(image != null and image.save_png(folder.path_join("rotina-%04d.png" % frames)) == OK, "captura da rotina")
	print("ROTINA ", JSON.stringify({"visor": DisplayServer.get_name(), "quadros": frames, "segundos": life.active_seconds,
			"chegadas": visited, "retornos": returns, "gestos": reactions, "maior_passo": step,
			"fora": unsafe, "sem_piso": off_floor, "sobreposicoes": overlap}))
	check(still and life.request_serial == 0 and recorded.is_empty() and life.memories.generation == 0,
			"câmera inicial, sem comandos ou créditos compartilhados")
	check(step < 0.075 and unsafe == 0 and overlap == 0 and off_floor == 0, "passos, chão, poça e separação")
	check(visited.pet.size() >= 2 and visited.princess.size() >= 2, "dois destinos concluídos por personagem")
	check(returns.size() == 2, "ambos voltaram ao Mirante")
	check(terminals.any(func(e): return e.id == "rest" and e.outcome == "completed"), "descanso concluído")
	check(reactions.has("brincar") and reactions.has("investigar") and reactions.has("contemplar"), "gestos das três intenções")
	print("QA_autonomia fim falhas=", failures)
	quit(0 if failures == 0 else 1)
