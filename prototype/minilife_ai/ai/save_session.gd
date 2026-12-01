extends RefCounted

const Storage := preload("res://ai/save_file.gd")
const Model := preload("res://ai/garden_model.gd")

var storage: Storage
var document: Dictionary
var writable: bool
var load_source: String
var last_write := "nenhuma nesta sessão"
var worker := Thread.new()
var pending: Dictionary = {}


func _init(filename: String, model: Model) -> void:
	storage = Storage.new(filename)
	var loaded := storage.load_local()
	document = loaded.document
	writable = loaded.writable
	load_source = loaded.source
	if not writable:
		last_write = "indisponível · dados protegidos"
	var section: Dictionary = document.get("minilife", {})
	model.preferences.restore(section.get("weights", {}))
	var experiences: Dictionary = section.get("experiences", {})
	model.memory.ages.clear()
	for id: String in experiences:
		model.memory.ages[id] = int(experiences[id])


func queue_state(model: Model) -> void:
	if writable:
		document["minilife"] = {"version": Storage.VERSION, "weights": model.preferences.weights.duplicate(),
			"experiences": model.memory.ages.duplicate()}
		pending = document.duplicate(true)
		poll()


func poll() -> void:
	if worker.is_started():
		if worker.is_alive():
			return
		_collect()
	if writable and not pending.is_empty():
		var err := worker.start(storage.write_local.bind(pending))
		if err == OK:
			pending = {}
		else:
			writable = false
			last_write = "erro ao iniciar (%s)" % error_string(err)


func _collect() -> void:
	var result: Error = worker.wait_to_finish()
	if result == OK:
		last_write = "concluída"
	else:
		writable = false
		last_write = "erro (%s)" % error_string(result)



func write_status() -> String:
	if writable and (worker.is_started() or not pending.is_empty()):
		return "pendente"
	return last_write


func finish() -> void:
	# A saída aguarda a transação ativa e a última atualização enfileirada.
	if worker.is_started():
		_collect()
	poll()
	if worker.is_started():
		_collect()
