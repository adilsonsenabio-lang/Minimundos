extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	var life = current_scene.get_node("MiniLife")
	var m = current_scene.get_node("MiranteVivo")
	var a = life.actors[0]
	var f = life.actors[1]
	a.global_position = Vector3(3.6, 0, 1.7)
	f.global_position = Vector3(-2.9, 0, 1.2)
	a.remaining = 15.0
	f.remaining = 15.0
	a.brain.fatigue = 0.1
	a.brain.curiosity = 0.95
	# Only the previous activity is a fixture; the request and walking are native.
	life.publish("puddle", a, "player", "completed", "observed_dry_bank")
	life.tap_collider(life.get_node("ExplorePick"))
	life.submit_invite(&"princess")
	await physics_frame
	await physics_frame
	if a.activity != "explore":
		push_error("A interface não iniciou a exploração")
		quit(1)
		return
	for i in range(600):
		await physics_frame
		if m.bubble.visible:
			var distance: float = m.flat_distance(a, m.lookout)
			var walked: float = a.global_position.distance_to(Vector3(3.6, 0, 1.7))
			if walked > 1.2 and distance <= m.LOOKOUT_RADIUS and m.bubble.text == "Parei pra olhar a poça.":
				print("PASS rota nativa até o mirante: frames=", i + 1, " percurso=", walked, " distância final=", distance)
				quit(0)
				return
			break
	push_error("Rota ou reação não observada")
	quit(1)
