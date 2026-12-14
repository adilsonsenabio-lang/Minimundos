extends "res://tests/multi_interest_smoke.gd"

const PersistentFlowerScene := preload("res://pilot/multi_persistent/multi_persistent.tscn")
const Pilot79 := preload("res://pilot/multi_persistent/multi_persistent.gd")

func run() -> void:
	var base := OS.get_environment("FLOWERS_TEST_ROOT").replace("\\", "/")
	var args := OS.get_cmdline_user_args()
	var scene: Pilot79 = PersistentFlowerScene.instantiate()
	multi = scene
	garden = scene
	play = scene
	lab = scene
	if args[0] == "choices":
		scene.folder = scene.folder.path_join("choices")
	root.add_child(scene)
	if not scene.floral or base.is_empty():
		quit(2)
		return
	scene.flower_cooldown = 200.0
	var expected := base.path_join("three.json")
	print(args[0], " · ", scene.flower_source, " · ", scene.flower_status, " · G", scene.flower_generation, " · ", scene.snapshot_flowers())
	match args[0]:
		"choices":
			await compare_learned_objects()
		"writer":
			check(scene.flower_source == "novo" and flower_weights() == Vector2(0.5, 0.5), "flores neutras")
			await write_session(scene, base.path_join("pair.json"))
			scene.notification(NOTIFICATION_APPLICATION_RESUMED)
			await full_flower_visit(0, false)
			await full_flower_visit(1, true)
			check(scene.flower_generation == 2, "um commit por reforço")
			await physics_frame
			scene.notification(NOTIFICATION_APPLICATION_PAUSED)
			var frozen := scene.snapshot_flowers()
			var generation := scene.flower_generation
			for i in 6:
				await process_frame
			check(generation == 3 and frozen == scene.snapshot_flowers() and frozen == scene.last_flowers, "pausa confirma e congela")
			scene.notification(NOTIFICATION_APPLICATION_RESUMED)
			for i in 6:
				await physics_frame
			check(scene.flower_generation == generation, "sem gravação por frame")
			scene.session.flush()
			var output := FileAccess.open(expected, FileAccess.WRITE)
			output.store_string(JSON.stringify([scene.snapshot_flowers(), snapshots(scene), generation + 1], "", true, true))
			output.close()
		"reader":
			var saved: Array = JSON.parse_string(FileAccess.get_file_as_string(expected))
			check(scene.active_seconds == 0 and scene.flower_visit_serial == 0 and scene.flower_generation == saved[2], "saída confirmada antes do tick")
			for id in scene.flower_interests:
				var row: Dictionary = saved[0][id]
				check(scene.flower_interests[id].weight == row.weight and absf(scene.flower_wait(id) - row.wait_s) < 1e-12, "restauração floral " + id)
			var pair := snapshots(scene)
			check(pair[0] == saved[1][0], "companhia V1 restaurada")
			var ring: Dictionary = JSON.parse_string(saved[1][1])
			for id in scene.interests:
				check(scene.interests[id].weight == ring[id].weight and absf(scene.remaining_wait(id) - ring[id].wait_s) < 1e-12, "argola V1 restaurada")
			await full_flower_visit(1, true)
			check(scene.flower_interests.pet.reason == "intervalo de aprendizagem ativo", "espera restaurada impede ganho")
		"holder":
			check(scene.flower_writable, "primeiro escritor")
			FileAccess.open(base.path_join("ready"), FileAccess.WRITE).close()
			while not FileAccess.file_exists(base.path_join("release")):
				await process_frame
		"probe":
			var allowed := args[2] == "yes"
			check(scene.flower_source.begins_with(args[1]) and scene.flower_writable == allowed, "política de acesso")
			check(scene.flower_generation == int(args[3]), "geração inicial")
			scene.flower_interests.pet.weight = 0.72
			scene.flush_flowers()
			check(scene.flower_generation == int(args[3]) + int(allowed), "confirmação independente")
		"write_error":
			var generation := scene.flower_generation
			DirAccess.make_dir_absolute(scene.floral.path + ".pending")
			scene.flower_interests.pet.weight = 0.77
			scene.flush_flowers()
			check(not scene.flower_writable and scene.flower_generation == generation and scene.flower_status.begins_with("erro"), "erro sem confirmação")
	scene.free()
	print(args[0], " ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
