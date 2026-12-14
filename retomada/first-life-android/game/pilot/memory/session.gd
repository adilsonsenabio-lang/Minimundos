extends RefCounted

const Duo := preload("res://pilot/memory/duo.gd")
const Storage := preload("res://pilot/memory/storage.gd")
var duo := Duo.new()
var storage: Storage
var writable := false
var source: String
var status := "sem alterações"
var generation := 0
var confirmed := 0
var worker := Thread.new()
var pending := {}
var active_generation := 0
var queued_state := {}
var flush_usec := 0

func _init(folder: String) -> void:
	if folder.is_empty():
		source = "temporário"
		return
	storage = Storage.new(folder)
	var owner := storage.acquire()
	var loaded := storage.choose(storage.scan())
	source = loaded.source
	writable = owner and loaded.writable
	if loaded.has("doc"):
		duo.restore(loaded.doc)
		generation = int(loaded.doc.minilife_duo.generation)
		confirmed = generation
	if not owner:
		source += " · somente leitura (trava/acesso)"
	if not writable:
		status = "protegido · sessão temporária"
	queued_state = duo.snapshot(generation)

func queue_state() -> void:
	if not writable:
		return
	var doc := duo.snapshot(generation)
	if doc == queued_state:
		return
	if generation >= Duo.LIMIT:
		writable = false
		status = "limite de geração"
		return
	generation += 1
	doc.minilife_duo.generation = generation
	queued_state = doc
	pending = doc
	poll()

func poll() -> void:
	if worker.is_started():
		if worker.is_alive():
			return
		collect()
	if writable and not pending.is_empty():
		var err := worker.start(storage.write_local.bind(pending))
		if err != OK:
			write_failed(err)
		else:
			active_generation = pending.minilife_duo.generation
			pending = {}

func collect() -> void:
	var err: Error = worker.wait_to_finish()
	if err == OK:
		confirmed = active_generation
		status = "salvo"
	else:
		write_failed(err)

func write_failed(err: Error) -> void:
	writable = false
	status = "erro de gravação · " + error_string(err)
	pending = {}

func write_status() -> String:
	if writable and (worker.is_started() or not pending.is_empty()):
		return "pendente"
	return status

func flush() -> void:
	var start := Time.get_ticks_usec()
	queue_state()
	if worker.is_started():
		collect()
	poll()
	if worker.is_started():
		collect()
	flush_usec = Time.get_ticks_usec() - start

func close() -> void:
	flush()
	if storage and storage.release() != OK:
		push_error("MiniLife: falha ao liberar trava de memória.")
	writable = false
