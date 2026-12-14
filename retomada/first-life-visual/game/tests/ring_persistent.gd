extends "res://tests/ring_learning_smoke.gd"

const PersistentScene := preload("res://pilot/ring/ring_persistent.tscn")
const Persistent := preload("res://pilot/ring/ring_persistent.gd")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var base := OS.get_environment("RING_TEST_ROOT").replace("\\", "/")
	var actual := OS.get_user_data_dir().replace("\\", "/")
	if base.is_empty() or not actual.begins_with(base + "/"):
		push_error("APPDATA sintético obrigatório")
		quit(2)
		return
	var scene: Persistent = PersistentScene.instantiate()
	play = scene
	lab = scene
	root.add_child(scene)
	var mode := args[0]
	print(mode, " · ", scene.source, " · ", scene.write_status, " · geração ", scene.confirmed, " · ", scene.snapshot_ring())
	var snapshot_file := base.path_join("expected.json")
	match mode:
		"writer":
			check(scene.source == "novo" and scene.writable, "perfil neutro")
			await arrange()
			await complete(0, false)
			await arrange()
			await complete(1, true, play.visit_serial)
			check(scene.confirmed == 2, "somente dois reforços gravados")
			scene.deliver("company", "princess", "autonomous", "completed", "completed")
			scene.notification(NOTIFICATION_APPLICATION_PAUSED)
			var expected := [JSON.stringify(scene.snapshot_ring(), "", true, true),
					JSON.stringify(scene.session.duo.snapshot(scene.session.confirmed), "", true, true)]
			for frame in 10:
				await process_frame
			check(JSON.stringify(scene.snapshot_ring(), "", true, true) == expected[0], "pausa preserva saldos")
			var out := FileAccess.open(snapshot_file, FileAccess.WRITE)
			out.store_string(JSON.stringify(expected, "", true, true))
			out.close()
		"reader":
			var expected: Array = JSON.parse_string(FileAccess.get_file_as_string(snapshot_file))
			check(scene.active_seconds == 0 and scene.visit_serial == 0, "antes da primeira decisão")
			check(JSON.stringify(scene.snapshot_ring(), "", true, true) == expected[0], "restauração ambiental exata")
			check(JSON.stringify(scene.session.duo.snapshot(scene.session.confirmed), "", true, true) == expected[1], "restauração social integral")
			check(scene.source == "principal" and scene.writable, "principal válido")
			await arrange()
			await complete(0, true)
			check(scene.interests[&"princess"].reason == "intervalo de aprendizagem ativo", "espera restaurada bloqueia reforço")
		"holder":
			check(scene.writable, "primeiro escritor")
			FileAccess.open(base.path_join("ready"), FileAccess.WRITE).close()
			while not FileAccess.file_exists(base.path_join("release")):
				await process_frame
		"probe":
			check(scene.source.begins_with(args[1]) and scene.writable == (args[2] == "yes"), "política de recuperação")
			check(scene.confirmed == int(args[3]), "geração escolhida")
			scene.interests[&"pet"].weight = 0.72
			scene.flush_environment()
			check(scene.confirmed == int(args[3]) + int(scene.writable), "gravação conforme proteção")
	scene.free()
	print(mode, " ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
