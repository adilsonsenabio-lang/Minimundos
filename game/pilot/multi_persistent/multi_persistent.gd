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

func _ready() -> void:
	super()
	if is_queued_for_deletion() or not environmental:
		return
	floral = FlowerStorage.new(folder)
	var owner := session.writable and writable and session.storage.owns_lock and environmental.owns_lock and floral.acquire()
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
		current[String(id)] = {"weight": flower_interests[id].weight, "wait_s": flower_wait(id)}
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
