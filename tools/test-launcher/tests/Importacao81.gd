extends "res://tests/multi_interest_smoke.gd"

const Scene81 := preload("res://pilot/multi_persistent/multi_persistent.tscn")

func run() -> void:
	var fixture := OS.get_environment("MM81_FIXTURE").replace("\\", "/")
	var base := OS.get_environment("MINIMUNDOS_LAUNCHER_ROOT").replace("\\", "/")
	if fixture.is_empty() or not FileAccess.file_exists(fixture.path_join("fixture-71")) or base != fixture.path_join("MiniMundos/TestLauncher"):
		quit(2)
		return
	var scene = Scene81.instantiate()
	multi = scene
	garden = scene
	play = scene
	lab = scene
	root.add_child(scene)
	if not scene.floral:
		quit(2)
		return
	var namespace_path := ProjectSettings.globalize_path(scene.folder)
	var social = JSON.parse_string(FileAccess.get_file_as_string(namespace_path.path_join("memory.json"))).minilife_duo
	var ring = JSON.parse_string(FileAccess.get_file_as_string(namespace_path.path_join("environmental_memory.json"))).environmental_memory
	check(scene.active_seconds == 0 and scene.session.source == "principal" and scene.source == "principal", "origens antes do tick")
	check(JSON.parse_string(JSON.stringify(scene.session.duo.snapshot(scene.session.confirmed), "", true, true)).minilife_duo == social, "social completa")
	for id in ring.ring:
		check(scene.interests[id].weight == ring.ring[id].weight and absf(scene.remaining_wait(id) - ring.ring[id].wait_s) < 1e-12, "argola " + id)
	if OS.get_cmdline_user_args()[0] == "writer":
		check(scene.flower_source == "novo" and flower_weights() == Vector2(0.5, 0.5) and scene.flower_wait(&"pet") == 0 and scene.flower_wait(&"princess") == 0, "flores neutras")
		scene.flower_cooldown = 200.0
		await full_flower_visit(0, false)
		check(scene.flower_interests.princess.weight > 0.5, "reforco floral")
	else:
		var flowers = JSON.parse_string(FileAccess.get_file_as_string(namespace_path.path_join("flower_memory.json"))).flower_memory
		check(scene.flower_source == "principal" and flowers.flowers.princess.weight > 0.5, "flores restauradas")
		for id in flowers.flowers:
			check(scene.flower_interests[id].weight == flowers.flowers[id].weight and absf(scene.flower_wait(id) - flowers.flowers[id].wait_s) < 1e-12, "flor " + id)
	scene.free()
	print("pre-tick ", "PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)
