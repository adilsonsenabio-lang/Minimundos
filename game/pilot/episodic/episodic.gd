extends "res://pilot/multi_persistent/multi_persistent.gd"

const Memory := preload("res://ai/episodic_memory.gd")
const EPISODIC_PROFILE := "user://minilife_episodic_test_v1"
const TEST_PREFIX := "minimundos-issue84-"
const VISIT_MINIMUM := 0.30 # Inherited autonomous admission threshold in find_visit().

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

func _ready() -> void:
	# Admission must precede the inherited initialization of all three V1 stores.
	if not profile_admitted():
		push_error("Piloto episódico exige o perfil sintético exclusivo do roteiro #84.")
		set_physics_process(false)
		queue_free()
		get_tree().quit(2)
		return
	super()

func _individual_completed(id: StringName, activity: String) -> void:
	super(id, activity)
	episodes[id].remember(StringName(activity), &"", Memory.Outcome.COMPLETED, false)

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
