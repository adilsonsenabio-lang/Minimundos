extends "res://pilot/multi_interest/multi_interest.gd"

const FlowerStorage := preload("res://pilot/multi_persistent/flower_storage.gd")
const MULTI_PERSISTENT_PROFILE := "user://minilife_multi_persistent_v1"
var floral: FlowerStorage
var flower_source := "novo"
var flower_status := "sem alterações"
var flower_generation := 0
var flower_writable := false
var last_flowers := {}

func _init() -> void:
	folder = MULTI_PERSISTENT_PROFILE

# O Launcher valida o checkout contra Git. O ambiente descreve o layout local.
func profile_admitted() -> bool:
	if not OS.has_environment("MINIMUNDOS_LAUNCHER_ROOT"):
		return super()
	if OS.has_environment("FLOWERS_TEST_ROOT") or scene_file_path != "res://pilot/multi_persistent/multi_persistent.tscn":
		return false
	var root := OS.get_environment("MINIMUNDOS_LAUNCHER_ROOT").replace("\\", "/")
	var sha := OS.get_environment("MINIMUNDOS_LAUNCHER_SHA")
	if root.length() < 4 or root.substr(1, 2) != ":/" or not root.is_absolute_path() or root.simplify_path() != root:
		return false
	if sha.length() != 40 or not sha.is_valid_hex_number(false) or sha != sha.to_lower():
		return false
	var project := root.path_join("versions/minimundos").path_join(sha).path_join("game")
	var roaming := root.path_join("saves/minimundos").path_join(sha)
	var local := root.path_join("cache/minimundos").path_join(sha)
	var data := roaming.path_join("Godot/app_userdata/MiniMundos")
	if ProjectSettings.globalize_path("res://").trim_suffix("/") != project or OS.get_user_data_dir().replace("\\", "/") != data:
		return false
	if OS.get_environment("APPDATA").replace("\\", "/") != roaming or OS.get_environment("LOCALAPPDATA").replace("\\", "/") != local:
		return false
	for leaf: String in [project, local, data.path_join("minilife_multi_persistent_v1")]:
		var path := leaf
		while path.length() > 3:
			var parent := DirAccess.open(path.get_base_dir())
			if parent and parent.is_link(path.get_file()):
				return false
			path = path.get_base_dir()
	return true

func _ready() -> void:
	super()
	if is_queued_for_deletion() or not environmental:
		return
	floral = FlowerStorage.new(folder)
	var owner := session.writable and writable and session.storage.owns_lock and environmental.owns_lock and floral.acquire(profile_writer_gate())
	var loaded := floral.choose(floral.scan())
	flower_writable = owner and loaded.writable
	flower_source = loaded.source
	if not flower_writable:
		flower_status = "protegido · somente leitura"
	if loaded.has("doc"):
		var data: Dictionary = loaded.doc.flower_memory
		flower_generation = int(data.generation)
		for id in flower_interests:
			flower_interests[id].weight = data.flowers[id].weight
			flower_interests[id].next_reinforcement = active_seconds + data.flowers[id].wait_s
	last_flowers = snapshot_flowers()

func snapshot_flowers() -> Dictionary:
	var current := {}
	for id in flower_interests:
		var remaining: float = flower_interests[id].next_reinforcement - active_seconds
		var safe_wait: Variant = clampf(remaining, 0.0, REINFORCEMENT_INTERVAL) if is_finite(remaining) else null
		current[String(id)] = {"weight": flower_interests[id].weight, "wait_s": safe_wait}
	return current

func finish_flower_visit(id: int, outcome: String) -> void:
	if not observer:
		return
	var interest := flower_interests[observer.actor_id]
	var previous := interest.weight
	super(id, outcome)
	if previous != interest.weight:
		flush_flowers()

func flush_flowers() -> void:
	if not flower_writable:
		return
	if not session.writable or not writable or not session.storage.owns_lock or not environmental.owns_lock:
		flower_writable = false
		flower_status = "predecessor protegido"
		return
	var current := snapshot_flowers()
	if current == last_flowers:
		return
	if flower_generation == FlowerStorage.Duo.LIMIT:
		flower_writable = false
		flower_status = "limite de geração"
		return
	var data := {"version": 1, "generation": flower_generation + 1, "flowers": current}
	var err := floral.write_local({"flower_memory": data})
	if err != OK:
		flower_writable = false
		flower_status = "erro · " + error_string(err)
		return
	flower_generation += 1
	last_flowers = current
	flower_status = "salvo"

func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_PAUSED:
		flush_flowers()

func _exit_tree() -> void:
	if floral:
		flush_flowers()
		if floral.release() != OK:
			push_error("Falha ao liberar trava floral.")
	super()
