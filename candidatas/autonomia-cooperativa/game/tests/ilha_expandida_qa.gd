extends SceneTree

const Ground := preload("res://world/island_ground.gd")
const MAIN := "res://world/island.tscn"
const WEST := Vector3(-9.1, 0.0, -6.7)
const SOUTH := Vector3(0.1, 0.0, 12.2)
const SOUTHEAST := Vector3(6.5, 0.0, 10.8)
const ARRIVAL := 0.15

var failures := 0
var trace: FileAccess


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(960, 540)
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or change_scene_to_file(MAIN) != OK:
		quit(2)
		return
	await scene_changed
	var life = current_scene.get_node("MiniLife")
	if life.experiences == null or not life.isolated_profile():
		quit(2)
		return
	var actor: CharacterBody3D = life.actors[0]
	var spawn := actor.position
	actor.remaining = INF
	life.actors[1].remaining = INF
	await physics_frame
	await physics_frame

	var terrain: MeshInstance3D = current_scene.get_node("Terrain")
	var first := current_scene.get_node("FirstLife")
	var routes := Ground.new()
	routes.build(terrain.get_world_3d().direct_space_state, terrain.get_node("TerrainBody"),
			first.get_node("Puddle").global_position, actor.body, first.get_node("Protection"))
	var connected := routes.component(spawn)
	print("QA_P2 area ", JSON.stringify({
		"cell_m": Ground.CELL, "bounds_xz": [-Ground.LIMIT, Ground.LIMIT],
		"grid": [Ground.SIDE, Ground.SIDE], "grade_max": Ground.MAX_GRADE,
		"actor_radius": actor.body.radius, "actor_height": actor.body.height,
		"spawn": str(spawn), "physical_cells": routes.physical_count,
		"dry_candidates": routes.heights.size(), "connected_cells": connected.size(),
		"physical_m2": routes.physical_count * Ground.CELL * Ground.CELL,
		"dry_connected_m2": connected.size() * Ground.CELL * Ground.CELL
	}))
	check(routes.physical_count > 0 and connected.size() > 0, "contorno e componente do spawn medidos")
	describe_mesh(terrain.mesh)
	describe_originals()
	if terrain.get("expanded") == true:
		var production = terrain.ground_paths()
		check(production.component(spawn) == connected, "componente medido é o componente do roteador do jogo")
		await verify_controls()
		var folder := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA_OUT")
		trace = FileAccess.open(folder.path_join("rota.csv"), FileAccess.WRITE)
		check(trace != null, "arquivo de amostras da rota")
		if trace:
			trace.store_line("leg,frame,x,y,z,on_floor,normal_x,normal_y,normal_z,objective_x,objective_z")
		var lookout: Vector3 = first.get_node("Approaches/Lookout").position
		lookout = lookout.limit_length(actor.WALK_RADIUS - 0.1)
		for leg: Array in [["oeste", WEST], ["sul", SOUTH], ["mirante", lookout],
				["sudeste", SOUTHEAST], ["spawn", spawn]]:
			if not await walk_leg(actor, leg[0], leg[1], routes):
				break
		if trace:
			trace.close()
		check(flat(actor.position).distance_to(flat(spawn)) < ARRIVAL, "retorno ao spawn sem reposicionamento")
	print("QA_P2 fim falhas=", failures)
	quit(0 if failures == 0 else 1)


func walk_leg(actor: CharacterBody3D, label: String, goal: Vector3, ground: Ground) -> bool:
	var start := actor.position
	var previous := start
	var distance := 0.0
	var max_step := 0.0
	var y_min := start.y
	var y_max := start.y
	var unsupported := 0
	var frames := 0
	var plan: PackedVector3Array = actor.route_to(goal)
	print("QA_P2 plano trecho=", label, " início=", start, " alvo=", goal, " pontos=", plan)
	actor.walk_to(goal)
	while actor.state == &"walk" and frames < 60 * 90:
		await physics_frame
		frames += 1
		var point := actor.position
		var step := previous.distance_to(point)
		distance += step
		max_step = maxf(max_step, step)
		y_min = minf(y_min, point.y)
		y_max = maxf(y_max, point.y)
		if not ground.heights.has(Ground.cell_at(point)):
			unsupported += 1
		if trace:
			var normal := actor.get_floor_normal() if actor.is_on_floor() else Vector3.ZERO
			trace.store_csv_line(PackedStringArray([label, str(frames), str(point.x), str(point.y),
					str(point.z), str(int(actor.is_on_floor())), str(normal.x), str(normal.y), str(normal.z),
					str(actor.target.x), str(actor.target.z)]))
		previous = point
	var arrived := flat(actor.position).distance_to(flat(goal)) < ARRIVAL
	var passed := arrived and max_step < 0.15 and unsupported == 0 and y_min > -0.12
	if not arrived:
		var collision := KinematicCollision3D.new()
		var motion := (flat(goal) - flat(actor.position)).limit_length(0.4)
		var blocked := actor.test_move(actor.global_transform, motion, collision)
		print("QA_P2 diagnóstico alvo=", actor.target, " plano=", actor.route_to(goal),
				" parado=", actor.position, " apoio=", actor.is_on_floor(), " bloqueado=", blocked,
				" normal=", collision.get_normal() if blocked else Vector3.ZERO,
				" corpo=", collision.get_collider() if blocked else null,
				" ponto=", collision.get_position() if blocked else Vector3.ZERO)
	print("QA_P2 rota ", JSON.stringify({"leg": label, "start": str(start), "end": str(actor.position),
		"goal": str(goal), "arrived": arrived, "frames": frames, "distance_m": distance,
		"largest_step_m": max_step, "min_y": y_min, "max_y": y_max, "unsupported_frames": unsupported}))
	check(passed, "passagem física " + label)
	return passed


func verify_controls() -> void:
	await process_frame
	await process_frame
	var hint: Label = current_scene.get_node("MiranteVivo").morning_hint
	var bounds := root.get_visible_rect()
	print("QA_P2 ajuda visor=", bounds, " rótulo=", hint.get_global_rect(), " visível=", hint.visible)
	check(hint.visible and bounds.encloses(hint.get_global_rect()) and hint.text.contains("Clique para interagir")
			and hint.text.contains("direito para girar") and hint.text.contains("Roda"),
			"ajuda inicial visível no viewport e com as três instruções")
	var life = current_scene.get_node("MiniLife")
	var camera: Camera3D = current_scene.get_node("Camera3D")
	await capture("abertura")
	var initial := camera.global_transform
	var ball_position: Vector3 = life.ball.position
	var ring_position: Vector3 = life.ring.position
	var point := camera.unproject_position(life.ball.global_position)
	await mouse_button(MOUSE_BUTTON_RIGHT, true, point)
	var drag := InputEventMouseMotion.new()
	drag.position = point + Vector2(40, -14)
	drag.global_position = drag.position
	drag.relative = Vector2(40, -14)
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	root.push_input(drag, true)
	await process_frame
	await mouse_button(MOUSE_BUTTON_RIGHT, false, drag.position)
	check(not camera.global_transform.is_equal_approx(initial) and life.ball.position == ball_position
			and life.ring.position == ring_position and not life.invite_picker.visible,
			"arrasto direito sobre a bola só gira a câmera")
	camera.reset_view()
	point = camera.unproject_position(life.ball.global_position)
	await mouse_button(MOUSE_BUTTON_LEFT, true, point)
	await mouse_button(MOUSE_BUTTON_LEFT, false, point)
	await physics_frame
	await physics_frame
	print("QA_P2 clique posição=", point, " alvo=", life.pending_hit, " seletor=", life.invite_picker.visible)
	check(life.invite_picker.visible and life.pending_object == "ball" and life.pending_hit == "Ball",
			"clique esquerdo por raio seleciona a bola")
	life.close_invite()
	if DisplayServer.get_name() != "headless":
		camera.orbit(Vector2(PI / 0.007, -30.0))
		await capture("encostas")
		camera.orbit(Vector2(PI / 0.014, -15.0))
		await capture("cachoeiras")
		camera.reset_view()


func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA_OUT")
	var picture := root.get_texture().get_image()
	check(picture != null and picture.save_png(folder.path_join(name + ".png")) == OK, "captura " + name)


func mouse_button(button: int, down: bool, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.button_mask = (1 << (button - 1)) if down else 0
	event.pressed = down
	event.position = point
	event.global_position = point
	root.push_input(event, true)
	await process_frame


func describe_originals() -> void:
	var transforms := {}
	for path: String in [".", "Terrain", "FirstLife/BlossomTree", "FirstLife/LakeAndFalls",
			"FirstLife/Lookout", "FirstLife/Ball", "FirstLife/Puddle", "FirstLife/Rest",
			"FirstLife/Approaches/Lookout", "MiniLife/Ring", "MiniLife/Acacia", "MiniLife/Favo",
			"MiniLife/RestPick", "MiniLife/ExplorePick", "Sun", "Camera3D"]:
		var node := current_scene.get_node_or_null(path) as Node3D
		if node:
			transforms[path] = str(node.global_transform)
	var preview = current_scene.get_node("VisualPreviewV1")
	var film: MeshInstance3D = preview.curtain.film
	var sun: DirectionalLight3D = current_scene.get_node("Sun")
	print("QA_P2 acervo ", JSON.stringify({"transforms": transforms,
		"lake_mesh": var_to_bytes(preview.lake_mesh.mesh.get_faces()).hex_encode().sha256_text(),
		"upper_faces": preview.upper_triangles,
		"sun_shadows": sun.shadow_enabled, "shadow_opacity": sun.shadow_opacity,
		"fall_film_world_bounds": str(film.global_transform * film.get_aabb())}))


func describe_mesh(mesh: Mesh) -> void:
	var faces := mesh.get_faces()
	var edges := {}
	var degenerate := 0
	for i in range(0, faces.size(), 3):
		if (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length_squared() < 0.000000000001:
			degenerate += 1
		for edge in 3:
			var a := str(Vector3i((faces[i + edge] * 100000.0).round()))
			var b := str(Vector3i((faces[i + (edge + 1) % 3] * 100000.0).round()))
			var key := a + "/" + b if a < b else b + "/" + a
			edges[key] = int(edges.get(key, 0)) + 1
	var boundary := 0
	var shared := 0
	for count: int in edges.values():
		if count == 1:
			boundary += 1
		elif count > 2:
			shared += 1
	print("QA_P2 malha ", JSON.stringify({"triangles": faces.size() / 3, "open_edges": boundary,
		"edges_over_two_faces": shared, "degenerate": degenerate, "bounds": str(mesh.get_aabb())}))
	check(degenerate == 0 and shared == 0, "malha sem faces degeneradas nem arestas com mais de duas faces")


static func flat(point: Vector3) -> Vector3:
	return Vector3(point.x, 0, point.z)


func check(passed: bool, label: String) -> void:
	if not passed:
		failures += 1
	print("QA_P2 ", "OK " if passed else "FALHA ", label)
