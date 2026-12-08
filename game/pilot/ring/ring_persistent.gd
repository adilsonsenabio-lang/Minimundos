extends "res://pilot/ring/ring_learning.gd"

const EnvironmentalStorage := preload("res://pilot/ring/environmental_storage.gd")
const PERSISTENT_PROFILE := "user://minilife_ring_persistent_v1"
var environmental: EnvironmentalStorage
var source := "novo"
var write_status := "sem alterações"
var confirmed := 0
var writable := false
var last_ring := {}

func _init() -> void:
	folder = PERSISTENT_PROFILE

func _ready() -> void:
	var directory := ProjectSettings.globalize_path(folder)
	while directory.get_base_dir() != directory:
		var parent := DirAccess.open(directory.get_base_dir())
		if parent and parent.is_link(directory.get_file()):
			push_error("Perfil sintético protegido por redirecionamento.")
			queue_free()
			return
		directory = directory.get_base_dir()
	super()
	environmental = EnvironmentalStorage.new(folder)
	var owner := session.storage.owns_lock and environmental.acquire(profile_writer_gate())
	var loaded := environmental.choose(environmental.scan())
	source = loaded.source
	writable = owner and loaded.writable
	if not writable:
		write_status = "protegido · somente leitura"
	if loaded.has("doc"):
		var data: Dictionary = loaded.doc.environmental_memory
		confirmed = int(data.generation)
		for id in interests:
			interests[id].weight = data.ring[id].weight
			interests[id].next_reinforcement = active_seconds + data.ring[id].wait_s
	last_ring = snapshot_ring()

func remaining_wait(id: StringName) -> float:
	return clampf(interests[id].next_reinforcement - active_seconds, 0.0, REINFORCEMENT_INTERVAL)

func snapshot_ring() -> Dictionary:
	var ring_data := {}
	for id in interests:
		var remaining: float = interests[id].next_reinforcement - active_seconds
		var safe_wait: Variant = remaining_wait(id) if is_finite(remaining) else null
		ring_data[String(id)] = {"weight": interests[id].weight, "wait_s": safe_wait}
	return ring_data

func _finish_visit(id: int, outcome: String) -> void:
	if not observer:
		return
	var interest := interests[observer.actor_id]
	var previous := interest.weight
	super(id, outcome)
	if previous != interest.weight:
		flush_environment()

func flush_environment() -> void:
	if not writable:
		return
	var current := snapshot_ring()
	if current == last_ring:
		return
	if confirmed == EnvironmentalStorage.Duo.LIMIT:
		writable = false
		write_status = "limite de geração"
		return
	var data := {"version": 1, "generation": confirmed + 1, "ring": current}
	var err := environmental.write_local({"environmental_memory": data})
	if err != OK:
		writable = false
		write_status = "erro · " + error_string(err)
		return
	confirmed += 1
	last_ring = current
	write_status = "salvo"

func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_PAUSED:
		flush_environment()

func _exit_tree() -> void:
	if environmental:
		flush_environment()
		if environmental.release() != OK:
			push_error("Falha ao liberar trava ambiental.")
	super()
