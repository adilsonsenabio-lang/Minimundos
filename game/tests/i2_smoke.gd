extends "res://tests/episodic_smoke.gd"

const I2Scene := preload("res://pilot/i2/i2.tscn")

func run() -> void:
	var action := OS.get_cmdline_user_args()[0]
	pilot84 = I2Scene.instantiate()
	multi = pilot84
	garden = pilot84
	play = pilot84
	lab = pilot84
	root.add_child(pilot84)
	if not pilot84.floral or not pilot84.episode_store:
		return # Production candidate already refused and scheduled exit.
	check(pilot84.profile_lease and pilot84._owns_episode_write(), "exclusive four-store gate")
	var profile := ProjectSettings.globalize_path(pilot84.folder)
	for path: String in [pilot84.session.storage.path, pilot84.environmental.path, pilot84.floral.path, pilot84.episode_store.path]:
		check(path.get_base_dir() == profile, "isolated store")
	var scratch := OS.get_environment("MINIMUNDOS_I2_ROOT")
	var expected := scratch.path_join("expected.json")
	pilot84.flower_cooldown = 200.0
	match action:
		"writer":
			await write_three(expected)
		"reader":
			read_three(expected)
		"hold", "crash":
			pilot84.process_mode = Node.PROCESS_MODE_DISABLED
			print("I2 HELD ", OS.get_process_id())
			var deadline := Time.get_ticks_msec() + 65000
			while not FileAccess.file_exists(scratch.path_join("release.test")) and Time.get_ticks_msec() < deadline:
				await process_frame
		_:
			check(false,"unexpected fixture")
	pilot84.free()
	print("I2 ",action," ","PASS" if failures.is_empty() else failures.keys())
	quit(0 if failures.is_empty() else 1)

