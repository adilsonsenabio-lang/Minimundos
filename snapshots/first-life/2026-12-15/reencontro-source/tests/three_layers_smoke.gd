extends SceneTree
const Life := preload("res://world/first_life_runtime.gd")
const Card := preload("res://prototype/minilife_ai/hybrid/diary/panel.gd")
const Cloud := preload("res://prototype/minilife_ai/hybrid/diary/cloud_reflection.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if OS.has_environment(Life.TEST_ROOT) or change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	var life := current_scene.get_node("MiniLife") as Life
	var journal := Card.mount(life)
	journal.choose_backend(0)
	var checks := [not journal.request_reflection()]
	life.interaction_finished.emit({"actor":"princess","id":"ball","serial":1001,"outcome":"completed"})
	checks.append(journal.request_reflection())
	await process_frame
	checks.append(journal.source.get(&"princess") == "nativo")
	journal.choose_backend(1)
	checks.append(journal.request_reflection())
	await process_frame
	checks.append(journal.source.get(&"princess") == "local_indisponivel")
	journal.choose_backend(2)
	checks.append(journal.request_reflection())
	await process_frame
	checks.append(journal.source.get(&"princess") == "sem_lembranca")
	life.interaction_finished.emit({"actor":"princess","id":"ball","serial":1002,"outcome":"completed"})
	checks.append(journal.request_reflection())
	await process_frame
	checks.append(journal.source.get(&"princess") == "nuvem_indisponivel")
	var offer := [{"id":"m1","mood":"Encanto"}]
	checks.append(Cloud.parse_response('{"source":"cloud","provider":"Groq","model":"openai/gpt-oss-20b","memory_id":"m1"}',offer).get("memory_id") == "m1")
	checks.append(Cloud.parse_response('{"source":"test_fixture","provider":"Groq","model":"openai/gpt-oss-20b","memory_id":"m1"}',offer).is_empty())
	checks.append(Cloud.parse_response('{"source":"cloud","provider":"Groq","model":"openai/gpt-oss-20b","memory_id":"m4"}',offer).is_empty())
	checks.append(life.actors.size() == 2 and life.folder.is_empty())
	print("MINILIFE_THREE_LAYERS ", checks)
	quit(int(checks.has(false)))
