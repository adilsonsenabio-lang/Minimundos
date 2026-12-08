extends "res://pilot/multi_persistent/multi_persistent.gd"

const Memory := preload("res://ai/episodic_memory.gd")
const EPISODIC_PROFILE := "user://minilife_episodic_test_r3"
const TEST_PREFIX := "minimundos-issue84-"
const VISIT_MINIMUM := 0.30 # Inherited autonomous admission threshold in find_visit().


const EpisodeStorage := preload("res://ai/episodic_storage.gd")
var episode_store: EpisodeStorage
var episode_source := "novo"
var episode_dirty := false
var episode_write_error := false
var profile_lease := false
# Exactly one write in flight and one cumulative snapshot waiting. A newer snapshot
# replaces only the waiting snapshot, not the in-flight one; each contains the
# entire retained history (32 per actor), not a delta.
var episode_worker := Thread.new()
var episode_revision := 0
var episode_confirmed := 0
var episode_active_revision := 0
var episode_pending_payload := ""
var episode_coalesced := 0
var episode_retry_at_msec := 0

func profile_writer_gate() -> int:
	return 1 if profile_lease else 0
var episode_saved := false

func episode_write_status() -> String:
	if not episode_store or not episode_store.compatible or not _owns_episode_write():
		return "somente leitura"
	if episode_dirty:
		return "pendente (falha de gravação)" if episode_write_error else "pendente"
	return "salvo" if episode_saved else "sem alterações"

var episodes: Dictionary[StringName, Memory] = {
	&"princess": Memory.new(),
	&"pet": Memory.new(),
}

func _init() -> void:
	folder = EPISODIC_PROFILE

func profile_admitted() -> bool:
	if OS.get_name() != "Windows" or OS.has_environment("MINIMUNDOS_LAUNCHER_ROOT") \
			or OS.has_environment("MINIMUNDOS_LAUNCHER_SHA") or folder != EPISODIC_PROFILE \
			or scene_file_path != "res://pilot/episodic/episodic.tscn":
		return false
	var root := OS.get_environment("FLOWERS_TEST_ROOT").replace("\\", "/")
	var token := root.get_file().trim_prefix(TEST_PREFIX)
	var roaming := root.path_join("roaming")
	var local := root.path_join("local")
	var data := roaming.path_join("Godot/app_userdata/MiniMundos")
	if not root.get_file().begins_with(TEST_PREFIX) or token.length() != 32 or not token.is_valid_hex_number(false) \
			or root.substr(1, 2) != ":/" or root.simplify_path() != root \
			or OS.get_environment("APPDATA").replace("\\", "/") != roaming \
			or OS.get_environment("LOCALAPPDATA").replace("\\", "/") != local \
			or OS.get_user_data_dir().replace("\\", "/") != data:
		return false
	var profile := ProjectSettings.globalize_path(folder)
	for leaf: String in [local, profile]:
		var path := leaf.left(3)
		for part in leaf.substr(3).split("/"):
			var directory := DirAccess.open(path)
			if directory and directory.is_link(part):
				return false
			path = path.path_join(part)
	var directory := DirAccess.open(profile)
	if directory:
		directory.include_hidden = true
		for entry: String in directory.get_files() + directory.get_directories():
			if directory.is_link(entry):
				return false
	return DirAccess.dir_exists_absolute(roaming) and DirAccess.dir_exists_absolute(local)

func _requires_profile_lease() -> bool:
	return false

func _profile_denied_reason() -> String:
	return "Piloto episódico exige o perfil sintético exclusivo do roteiro #84."

func _ready() -> void:
	# Admission must precede the inherited initialization of all three V1 stores.
	if not profile_admitted():
		push_error(_profile_denied_reason())
		set_physics_process(false)
		queue_free()
		get_tree().quit(2)
		return
	var directory := ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(directory) == OK and ClassDB.class_exists(&"MiniMundosWinLease"):
		profile_lease = ClassDB.class_call_static(&"MiniMundosWinLease", &"acquire_profile", directory.path_join("profile-r3.lease")) == true
	if _requires_profile_lease() and not profile_lease:
		push_error("I2 PROFILE BUSY OR UNAVAILABLE")
		set_physics_process(false)
		queue_free()
		get_tree().quit(3)
		return
	super()
	if is_queued_for_deletion() or not floral:
		return
	episode_store = EpisodeStorage.new(folder)
	episode_source = episode_store.restore(episodes)

func _individual_completed(id: StringName, activity: String) -> void:
	super(id, activity)
	episodes[id].remember(StringName(activity), &"", Memory.Outcome.COMPLETED, false)
	_record_episode_change()

func finish(outcome: String, why: String) -> void:
	var previous_phase := phase
	var lead := inviter
	var guest := partner
	var requested := origin == "jogador"
	super(outcome, why)
	if previous_phase == &"livre" or phase != &"livre":
		return
	var result := Memory.Outcome.COMPLETED
	if outcome == "recusa":
		result = Memory.Outcome.REFUSED
	elif outcome == "cancelamento":
		result = Memory.Outcome.INTERRUPTED
	episodes[lead.actor_id].remember(&"company", guest.actor_id, result, requested)
	episodes[guest.actor_id].remember(&"company", lead.actor_id, result, requested)
	_record_episode_change()

func _finish_visit(id: int, outcome: String) -> void:
	var actor := observer
	var requested := ring_origin == "jogador"
	var was_active := id != 0 and id == active_visit_id
	super(id, outcome)
	if was_active and active_visit_id == 0:
		remember_visit(actor.actor_id, &"ring", outcome, requested)

func finish_flower_visit(id: int, outcome: String) -> void:
	var actor := observer
	var requested := flower_requested
	var was_active := id != 0 and id == active_flower_visit_id
	super(id, outcome)
	if was_active and active_flower_visit_id == 0:
		remember_visit(actor.actor_id, &"flowers", outcome, requested)

func remember_visit(id: StringName, target: StringName, outcome: String, requested: bool) -> void:
	var result := Memory.Outcome.COMPLETED if outcome == "concluída" else Memory.Outcome.INTERRUPTED
	episodes[id].remember(&"visit", target, result, requested)
	_record_episode_change()

func ring_score(actor: Actor, distance: float, player: bool) -> float:
	var base := super(actor, distance, player)
	return contextual_visit_score(base, actor.actor_id, &"ring", player)

func flower_score(actor: Actor, distance: float, player: bool) -> float:
	var base := super(actor, distance, player)
	return contextual_visit_score(base, actor.actor_id, &"flowers", player)

func contextual_visit_score(base: float, id: StringName, target: StringName, player: bool) -> float:
	if player or base <= VISIT_MINIMUM:
		return base
	return maxf(VISIT_MINIMUM, base + episodes[id].familiarity(&"visit", target))

func _owns_episode_write() -> bool:
	return flower_writable and session.writable and writable and session.storage.owns_lock \
			and environmental.owns_lock and floral.owns_lock

func _record_episode_change() -> void:
	episode_revision += 1
	episode_dirty = true
	if not _episode_can_write():
		return
	if not episode_pending_payload.is_empty():
		episode_coalesced += 1
	episode_pending_payload = episode_store.snapshot_payload(episodes)
	_poll_episodes()

func _episode_can_write() -> bool:
	return episode_store != null and episode_store.compatible and _owns_episode_write()

func _physics_process(delta: float) -> void:
	super(delta)
	_poll_episodes()

func _collect_episodes() -> void:
	var err: Error = episode_worker.wait_to_finish()
	if err == OK:
		episode_confirmed = episode_active_revision
		episode_saved = true
		episode_write_error = false
	else:
		episode_write_error = true
		episode_retry_at_msec = Time.get_ticks_msec() + 250
		# Preserve the newest cumulative state for a bounded, later retry.
		if episode_pending_payload.is_empty() and _episode_can_write():
			episode_pending_payload = episode_store.snapshot_payload(episodes)
	episode_dirty = episode_revision != episode_confirmed

func _start_episode_write() -> void:
	var err := episode_worker.start(episode_store.save_payload.bind(episode_pending_payload))
	if err == OK:
		episode_active_revision = episode_revision
		episode_pending_payload = ""
	else:
		episode_write_error = true
		episode_retry_at_msec = Time.get_ticks_msec() + 250

func _poll_episodes() -> void:
	if episode_worker.is_started():
		if episode_worker.is_alive():
			return
		_collect_episodes()
	if _episode_can_write() and not episode_pending_payload.is_empty() and Time.get_ticks_msec() >= episode_retry_at_msec:
		_start_episode_write()

func _flush_episodes() -> void:
	# Only normal pause/exit and fixtures wait. The profile lease stays held
	# through completion of this worker and the inherited writers.
	if episode_worker.is_started():
		_collect_episodes()
	if not _episode_can_write() or not episode_dirty:
		return
	if episode_pending_payload.is_empty():
		episode_pending_payload = episode_store.snapshot_payload(episodes)
	_start_episode_write()
	if episode_worker.is_started():
		_collect_episodes()

func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_PAUSED:
		_flush_episodes()

func _exit_tree() -> void:
	_flush_episodes()
	super()
	if profile_lease:
		ClassDB.class_call_static(&"MiniMundosWinLease", &"release_profile")
		profile_lease = false
