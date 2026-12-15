extends "res://tests/p31_check.gd"

func probe_snapshot() -> String:
	var values: Array = [life.result_serial, life.request_serial,
		life.player_requests.duplicate(true), life.last_autonomous_decisions.duplicate(true),
		life.relationship.snapshot() if life.relationship.has_method("snapshot") else life.relationship.run_id]
	for person: Actor in [acacia, favo]:
		values.append([person.position, person.destination, person.state, person.activity,
			person.company, person.brain.fatigue, person.brain.curiosity, str(person.rng.state),
			str(person.brain.scorer.random.state), life.emotions[person.actor_id].snapshot()])
	var files: Array[String] = []
	snapshot_files("user://",files)
	values.append(files)
	return var_to_str(values).sha256_text()

func snapshot_files(dir: String, records: Array[String]) -> void:
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".log"):
			continue
		var path := dir.path_join(file)
		records.append(path + ":" + FileAccess.get_sha256(path))
	for leaf in DirAccess.get_directories_at(dir):
		if leaf not in ["logs","shader_cache"]:
			snapshot_files(dir.path_join(leaf),records)
	records.sort()

func run() -> void:
	if OS.get_environment("MINIMUNDOS_P324_ONE_SYNTHETIC_REQUEST") != "approved-test-only":
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	panel = life.get_node("Status/SimulatedReflection")
	if not life.isolated_profile() or not panel.enabled or not life.relationship.can_write:
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	await position_pair(Vector3(-1.1,0,0.8),Vector3(0.75,0,0.8))
	for person: Actor in [acacia,favo]:
		person.brain.scorer.factors = {"explore":{},"flowers":{},"puddle":{},"ball":{}}
		person.activity = ""
	# Hold native state fixed only during the diagnostic assertion; the watchdog and HTTP node keep running.
	paused = true
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.show()
	var available := panel.facts(panel.actor())
	if available.get("eligible", []).size() < 2:
		print("P324_BLOCKED fixture lacks alternatives")
		quit(2)
		return
	if not panel.enable_local_probe():
		quit(2)
		return
	var before := probe_snapshot()
	var started := Time.get_ticks_msec()
	if not panel.request_sample():
		print("P324_BLOCKED request not accepted")
		quit(2)
		return
	while not panel.router.pending.is_empty() and Time.get_ticks_msec() - started < 17000:
		await process_frame
	var millis := Time.get_ticks_msec() - started
	var after := probe_snapshot()
	var transport := panel.local_probe
	print("P324_RESULT ", JSON.stringify({"elapsed_ms":millis, "transport_elapsed_ms":transport.elapsed_ms,
		"http":transport.http_status,"token_count":transport.evaluated_tokens,"load_ms":transport.loaded_ms,
		"eval_ms":transport.evaluated_ms,"stop_reason":transport.stop_reason,"issued":transport.issued,
		"accepted":panel.router.accepted,"rejected":panel.router.rejected,"pending":not panel.router.pending.is_empty(),
		"status":panel.router.status,"preview":panel.router.preview,"panel_label":panel.advice.text,
		"native_digest_before":before,"native_digest_after":after,"native_unchanged":before==after}))
	check(transport.issued == 1 and before == after and panel.router.pending.is_empty(), "one request, no native drift, no pending")
	panel.cancel_request()
	quit(0 if failures == 0 else 1)
