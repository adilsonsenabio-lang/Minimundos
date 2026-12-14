extends SceneTree

const Duo := preload("res://pilot/memory/duo.gd")
const Storage := preload("res://pilot/memory/storage.gd")
const Session := preload("res://pilot/memory/session.gd")
const Scene := preload("res://pilot/memory/memory.tscn")
var failures: Array[String] = []
var suite_dir: String

class InterruptedPromotion extends Storage:
	func promote_pending(_expected: PackedByteArray) -> Error:
		# Fail after flushing pending and rotating main, before the final rename.
		return ERR_CANT_CREATE

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func put(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	check(file != null and file.store_string(content), "write fixture")
	if file:
		file.close()

func sample_document(generation: int) -> Dictionary:
	var model := Duo.new()
	model.last_seq = generation
	return model.snapshot(generation)

func serialized(generation: int) -> String:
	return JSON.stringify(sample_document(generation), "", true, true)

func directory(label: String) -> String:
	var folder := suite_dir.path_join(label)
	check(DirAccess.make_dir_recursive_absolute(folder) == OK, "create fixture")
	return folder

func bytes_at(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path)

func recovery(label: String, files: Dictionary, source: String, generation: int) -> void:
	var folder := directory(label)
	var path := folder.path_join("memory.json")
	for suffix: String in files:
		put(path + suffix, files[suffix])
	var session := Session.new(folder)
	check(session.source == source and session.confirmed == generation and session.writable, "P02 recovery " + label)
	session.duo.apply(session.duo.terminal("rest", "pet", "autonomous", "completed", "completed"))
	session.close()
	var store := session.storage
	var main := store.inspect(path)
	check(main.state == "valid" and main.doc.minilife_duo.last_seq == generation + 1, "P02 promotion " + label)
	check(store.inspect(path + ".bak", serialized(generation).to_utf8_buffer()).state == "valid", "P02 last good " + label)
	for suffix: String in files:
		if files[suffix] == "partial":
			check(FileAccess.get_file_as_string(path + suffix + ".rejected") == "partial", "P02 quarantine " + label)

func protected_copies(label: String, files: Dictionary) -> void:
	var folder := directory(label)
	var path := folder.path_join("memory.json")
	for suffix: String in files:
		put(path + suffix, files[suffix])
	var session := Session.new(folder)
	check(not session.writable and session.source.begins_with("protegido"), "P02 protected " + label)
	session.duo.apply(session.duo.terminal("rest", "pet", "autonomous", "completed", "completed"))
	session.close()
	for suffix: String in Storage.COPIES:
		if files.has(suffix):
			check(bytes_at(path + suffix) == files[suffix].to_utf8_buffer(), "P02 protected bytes " + label)
		else:
			check(not FileAccess.file_exists(path + suffix), "P02 no creation " + label)

func protection() -> void:
	var gap_dir := directory("interrupted-rename")
	var interrupted := InterruptedPromotion.new(gap_dir)
	put(interrupted.path, serialized(1))
	check(interrupted.acquire(), "P02 rotation writer")
	check(interrupted.write_local(sample_document(2)) == ERR_CANT_CREATE, "P02 injected failure between renames")
	check(not FileAccess.file_exists(interrupted.path) and bytes_at(interrupted.path + ".bak") == serialized(1).to_utf8_buffer(), "P02 rotated original intact")
	interrupted.release()
	var resumed := Session.new(gap_dir)
	check(resumed.source == "recuperado .pending" and resumed.duo.last_seq == 2, "P02 verified stage survived rotation gap")
	resumed.duo.apply(resumed.duo.terminal("rest", "pet", "autonomous", "completed", "completed"))
	resumed.close()
	check(resumed.confirmed == 3 and bytes_at(interrupted.path + ".bak") == serialized(2).to_utf8_buffer(), "P02 resume rotation")
	recovery("main", {"": serialized(3), ".pending": serialized(7), ".bak": serialized(1)}, "principal", 3)
	recovery("rotation-gap", {".pending": serialized(5), ".bak": serialized(4)}, "recuperado .pending", 5)
	recovery("backup-newer", {"": "partial", ".pending": serialized(3), ".bak": serialized(4)}, "recuperado .bak", 4)
	recovery("equal", {".pending": serialized(4), ".bak": serialized(4)}, "recuperado .pending", 4)
	recovery("partial-stage", {".pending": "partial", ".bak": serialized(2)}, "recuperado .bak", 2)
	recovery("interrupted-write", {"": serialized(4), ".pending": "partial"}, "principal", 4)
	protected_copies("corrupt-only", {"": "partial"})
	protected_copies("oversize", {"": serialized(2), ".pending": "x".repeat(65537)})
	for suffix: String in Storage.COPIES:
		var files := {"": serialized(4), ".bak": serialized(3), ".pending": serialized(5)}
		files[suffix] = '{"minilife_duo":{"version":2}}'
		protected_copies("future" + suffix, files)
	var folder := directory("denied")
	var path := folder.path_join("memory.json")
	put(path, serialized(4))
	check(FileAccess.set_read_only_attribute(path, true) == OK, "P02 set readonly")
	var session := Session.new(folder)
	check(not session.writable and session.source.begins_with("protegido"), "P02 read-only file")
	session.close()
	check(bytes_at(path) == serialized(4).to_utf8_buffer(), "P02 readonly bytes")
	FileAccess.set_read_only_attribute(path, false)
	# A Windows FileStream in the runner denies read/write sharing on this backup.
	session = Session.new(suite_dir.path_join("exclusive"))
	check(not session.writable and session.source.begins_with("protegido"), "P02 sharing violation")
	session.close()
	var invalid := sample_document(1)
	invalid.minilife_duo.actors.erase("pet")
	protected_copies("missing-actor", {"": JSON.stringify(invalid)})
	for update: Dictionary in [{"company_weight": true}, {"learning_wait_s": 31}, {"alternatives": 1.5},
			{"ages": {"company": 4}}, {"ages": {"other": 0}}, {"social_counts": {}}, {"extra": 1}]:
		invalid = sample_document(1)
		invalid.minilife_duo.actors.pet.merge(update, true)
		check(not Duo.valid(invalid), "P02 invalid schema")
	invalid = sample_document(1)
	invalid.minilife_duo.actors.pet.company_weight = NAN
	check(not Duo.valid(invalid), "P02 finite")
	# A protected copy appearing after load must also block the writer.
	session = Session.new(directory("write-fail"))
	path = session.storage.path
	put(path + ".bak", '{"minilife_duo":{"version":8}}')
	session.duo.apply(session.duo.terminal("rest", "pet", "autonomous", "completed", "completed"))
	session.close()
	check(session.status.begins_with("erro") and not FileAccess.file_exists(path) and FileAccess.get_file_as_string(path + ".bak") == '{"minilife_duo":{"version":8}}', "P03 worker failure")

func scene():
	var lab := Scene.instantiate()
	lab.folder = suite_dir.path_join("reopen")
	root.add_child(lab)
	return lab

func apply_and_queue(session: Session, activity: String, outcome: String) -> void:
	var cause := "completed" if outcome == "completed" else "timeout"
	check(session.duo.apply(session.duo.terminal(activity, "princess", "autonomous", outcome, cause)), "P01 fixture terminal")
	session.queue_state()

func write_phase() -> void:
	var lab = scene()
	var session: Session = lab.session
	check(session.writable and session.source == "novo", "P01 new writer")
	for i in 3:
		session.duo.advance(30)
		apply_and_queue(session, "company", "completed")
	for i in 4:
		apply_and_queue(session, "explore", "completed")
	var immutable := session.queued_state
	for i in 64:
		apply_and_queue(session, "company", "cancelled")
	check(immutable.minilife_duo.last_seq == 7 and immutable.minilife_duo.actors.pet.social_counts.cancelled == 0, "P03 immutable snapshot")
	check(session.worker.is_started() and session.pending.get("minilife_duo", {}).get("last_seq", 71) == 71, "P03 queue newest")
	session.duo.advance(7.5)
	var before := session.duo.snapshot(0)
	lab.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var pause_us := session.flush_usec
	for tick in 16:
		await physics_frame
	check(before == session.duo.snapshot(0) and session.confirmed == session.generation and session.status == "salvo", "P03/P04 pause flush")
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file",
			suite_dir.path_join("reader.log"), "--script", "res://tests/memory_storage.gd", "--", "contender"]
	var output := []
	var exit_code := OS.execute(OS.get_executable_path(), args, output, true)
	check(exit_code == 0 and str(output).contains("contender PASS") and not str(output).contains("SCRIPT ERROR"), "P03 concurrent process " + str(output))
	lab.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var balance: float = session.duo.profiles.princess.wait_s
	await physics_frame
	check(absf(balance - session.duo.profiles.princess.wait_s - 1.0/60) < 0.000001, "P04 resume one tick")
	var held := session.duo.snapshot(0)
	lab.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not paused and held == session.duo.snapshot(0), "P04 Windows focus")
	apply_and_queue(session, "company", "cancelled")
	session.duo.advance(1.25)
	# Independent oracle for the next process, including the final unsaved balance.
	put(suite_dir.path_join("expected.json"), JSON.stringify(session.duo.snapshot(session.generation + 1), "", true, true))
	lab.process_mode = Node.PROCESS_MODE_DISABLED
	# SceneTree shutdown calls the production _exit_tree and drains the last balance.
	lab.tree_exited.connect(func():
		print("close confirmed=", session.confirmed, " seq=", session.duo.last_seq, " close_us=", session.flush_usec))
	print("writer PID=", OS.get_process_id(), " seq=", session.duo.last_seq, " pause_us=", pause_us)

func contender() -> void:
	var folder := suite_dir.path_join("reopen")
	var path := folder.path_join("memory.json")
	var before := bytes_at(path)
	var reader := Session.new(folder)
	check(not reader.writable and reader.source.contains("somente leitura"), "P03 exclusive lock")
	apply_and_queue(reader, "rest", "completed")
	reader.close()
	check(before == bytes_at(path) and DirAccess.dir_exists_absolute(reader.storage.lock_path), "P03 reader preserved writer")
	print("contender PID=", OS.get_process_id())

func read_phase() -> void:
	var lab = scene()
	var session: Session = lab.session
	var expected := FileAccess.get_file_as_string(suite_dir.path_join("expected.json"))
	var actual := JSON.stringify(session.duo.snapshot(session.confirmed), "", true, true)
	check(session.writable and session.source == "principal" and actual == expected, "P01/P03/P04 restored complete state")
	var old_event := session.duo.terminal("rest", "pet", "autonomous", "completed", "completed")
	old_event.seq -= 1
	check(not session.duo.apply(old_event), "P01 old seq after restart")
	for actor in lab.actors:
		actor.wait_here()
		actor.brain.fatigue = 0.1
		actor.company = 0.70 if actor.actor_id == &"princess" else 0.45
	lab._physics_process(0)
	check(lab.phase == &"convite" and lab.inviter == lab.actors[0], "P01 loaded first decision")
	var old_seq := session.duo.last_seq
	lab.actors[1].brain.fatigue = 0.8
	lab._physics_process(0)
	check(session.duo.last_seq == old_seq + 1, "P01 next terminal")
	print("reader PID=", OS.get_process_id(), " restored=", old_seq, " next=", session.duo.last_seq, " wait_s=", session.duo.profiles.princess.wait_s)
	lab.free()

func run() -> void:
	suite_dir = OS.get_environment("DUO_FIXTURE_DIR")
	var mode := OS.get_cmdline_user_args()
	if suite_dir.is_empty() or mode.size() != 1:
		quit(2)
		return
	match mode[0]:
		"recovery": protection()
		"writer": await write_phase()
		"contender": contender()
		"reader": read_phase()
		_: check(false, "unknown fixture")
	print(mode[0], " ", "PASS" if failures.is_empty() else failures)
	quit(0 if failures.is_empty() else 1)
