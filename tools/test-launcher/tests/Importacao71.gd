extends SceneTree

const Scene := preload("res://pilot/ring/ring_persistent.tscn")

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var profile := OS.get_environment("RING_TEST_ROOT").replace("\\", "/")
	if profile.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(profile + "/"):
		quit(2)
		return
	var expected = JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("expected-social.json")))
	var scene = Scene.instantiate()
	root.add_child(scene)
	var snapshot = scene.session.duo.snapshot(scene.session.confirmed)
	var ok: bool = JSON.parse_string(JSON.stringify(snapshot, "", true, true)) == expected
	ok = ok and scene.session.source == "principal"
	ok = ok and scene.active_seconds == 0 and scene.source == "novo" and scene.writable
	for actor in ["princess", "pet"]:
		ok = ok and scene.interests[actor].weight == 0.50 and scene.remaining_wait(actor) == 0
	scene.free()
	print("before-first-tick ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
