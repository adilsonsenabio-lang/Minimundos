extends SceneTree
const Life := preload("res://world/first_life_runtime.gd")
const Card := preload("res://prototype/minilife_ai/hybrid/diary/panel.gd")
const Coop := preload("res://prototype/minilife_ai/hybrid/diary/cooperative_policy.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if OS.has_environment(Life.TEST_ROOT) or change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	var life := current_scene.get_node("MiniLife") as Life
	var journal := Card.mount(life)
	# Favo is not the selected actor. Both confirmed facts still get native reflections.
	life.interaction_finished.emit({"actor":"princess","id":"ball","serial":1001,"outcome":"completed"})
	life.interaction_finished.emit({"actor":"pet","id":"ball","serial":1002,"outcome":"completed"})
	for frame in 4:
		await process_frame
	var f := {"actor":"princess","id":"ball","traco":"companhia","emocao":"Encanto","preferencia":"habitual","cansaco":"baixo","curiosidade":"moderada","lembranca":"outro_episodio_confirmado"}
	var local := {"olhar":"calma"}
	var fake_valid := {"provider":"test","model":"fixture","memory_id":"m2"}
	var offered := [{"id":"m1","mood":"Alegria"},{"id":"m2","mood":"Curiosidade"}]
	var mixed := Coop.compose(f,local,fake_valid,offered)
	var offer := {"emocao":"Alegria","memorias":offered}
	var differs := Coop.compare_memory(offer,fake_valid,true,true)
	var failed := Coop.compare_memory(offer,{},false,true)
	var skipped := Coop.compare_memory(offer,{},false,false)
	var null_ok := Coop.compare_memory({"emocao":"Encanto","memorias":offered},{"memory_id":null},true,true)
	var replay := Coop.replay(f, local, fake_valid, offer)
	var abstains := Coop.replay(f, local, {"provider":"test","model":"fixture","memory_id":null}, offer)
	var checks := [
		replay.local_visible and replay.recall_visible and replay.both == mixed.text,
		abstains.both == abstains.local and abstains.online == abstains.native and not abstains.recall_visible,
		differs.status == "diferente" and differs.native_id == "m1" and differs.online_id == "m2" and differs.eligible_ids == PackedStringArray(["m1","m2"]),
		failed.status == "sem resposta válida",
		skipped.status == "não consultada",
		null_ok.status == "igual" and null_ok.native_id == null and null_ok.online_id == null,
		Coop.compare_memory({}, {}, false, false).is_empty(),
		journal.backend == 3,
		journal.source.get(&"princess") == "cooperativo",
		journal.source.get(&"pet") == "cooperativo",
		journal.coop_labels.get(&"princess") == "Nativa",
		journal.coop_labels.get(&"pet") == "Nativa",
		mixed.local and mixed.cloud and mixed.text.contains("curiosidade") and mixed.text.contains("calma"),
		not Coop.compose(f,local,{"provider":"test","model":"fixture","memory_id":"m4"},offered).cloud,
		not Coop.compose(f,{}, {},offered).cloud,
		not Coop.compose(f,{"olhar":"action"}, {},offered).local,
		Coop.compose(f,{},{"provider":"test","model":"fixture","memory_id":null},offered).cloud,
		life.actors.size() == 2 and life.folder.is_empty()
	]
	print("MINILIFE_COOPERATIVE_INTEGRATION ", checks)
	quit(int(checks.has(false)))
