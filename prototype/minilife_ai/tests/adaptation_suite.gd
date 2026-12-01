extends SceneTree

const Model := preload("res://ai/garden_model.gd")
const Prefs := preload("res://ai/preference_store.gd")
const Storage := preload("res://ai/save_file.gd")
const Session := preload("res://ai/save_session.gd")
const Snapshot := preload("res://ai/world_snapshot.gd")

var failures := 0
var checks := 0
var folder: String


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FALHOU: ", message)


func _initialize() -> void:
	folder = ProjectSettings.globalize_path("user://test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(1)
		return
	var learning_ok := learning()
	var files_ok := files()
	var restart_ok := restart()
	expect(learning_ok and files_ok and restart_ok, "suítes chegaram ao fim")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("ADAPTAÇÃO verificações=%d falhas=%d" % [checks, failures])
	quit(1 if failures else 0)


func four_choices() -> Prefs:
	var store := Prefs.new()
	for id in range(1, 5):
		store.record_explicit_choice("brincar", id)
	return store


func learning() -> bool:
	var store := four_choices()
	expect(absf(store.weights.brincar - 0.841796875) < 1e-6 and store.weights.explorar == 0.5, "quatro escolhas")
	var after_four := store.weights.duplicate()
	expect(not store.record_explicit_choice("brincar", 4) and not store.record_explicit_choice("xyz", 5), "duplicata e categoria inválida")
	expect(store.weights == after_four, "sem alteração indireta")
	var model := Model.new(41)
	var places := {"bola": Vector2.RIGHT, "flores": Vector2.RIGHT, "sombra": Vector2.RIGHT}
	var symmetric := Snapshot.new(Vector2.ZERO, false, places, {}, Model.NEUTRAL, Model.NEUTRAL)
	model.scorer.choose(symmetric, model.actions, model.memory, {})
	var neutral: Dictionary = model.scorer.factors.duplicate(true)
	var first := model.scorer.choose(symmetric, model.actions, model.memory, store.weights)
	expect(first.id == "bola" and neutral.bola.total == neutral.flores.total, "escolha induzida por peso")
	var crossing := 0
	for i in range(1, 9):
		store.record_explicit_choice("explorar", i + 4)
		if crossing == 0 and store.weights.explorar > store.weights.brincar:
			crossing = i
	var second := model.scorer.choose(symmetric, model.actions, model.memory, store.weights)
	expect(absf(store.weights.brincar - (0.5 + 0.341796875 * pow(0.9, 8))) < 1e-6, "retenção")
	expect(absf(store.weights.explorar - 0.94994354) < 1e-6 and second.id == "flores" and crossing == 3, "inversão após escolha")
	expect(model.scorer.factors.has("sombra"), "pesos mantêm descanso elegível")
	print("ADAPTAÇÃO cruzamento=", crossing, " após oito=", store.weights, " decisões=", first.id, " -> ", second.id)
	for id in range(13, 35):
		store.record_explicit_choice("explorar", id)
	expect(absf(store.weights.brincar - 0.5) < 0.02, "esquecimento após 30 alternativas")
	print("ESQUECIMENTO brincar=", store.weights.brincar)
	store.reset()
	expect(store.weights == Model.NEUTRAL, "reset exato")
	for frame in 7200:
		model.step(1.0 / 60.0)
	expect(model.completed > 0 and model.preferences.weights == Model.NEUTRAL, "autonomia só atualiza experiências")
	model.blocked.bola = true
	expect(not model.invite("bola") and model.preferences.weights == Model.NEUTRAL, "convite inviável sem crédito")
	model.adaptive = false
	expect(model.invite("sombra") and model.preferences.weights == Model.NEUTRAL, "modo básico")
	return true


func raw_write(path: String, body: String) -> bool:
	var stream := FileAccess.open(path, FileAccess.WRITE)
	return stream != null and stream.store_string(body)


func files() -> bool:
	var path := folder.path_join("state.json")
	var storage := Storage.new(path)
	var weights := four_choices().weights
	var section := {"version": 1, "weights": weights, "experiences": {"bola": 0, "sombra": 2}}
	var document := {"minilife": section, "other": {"fixture": 19}}
	expect(storage.write_local(document) == OK, "gravação inicial")
	var m := Model.new()
	var session := Session.new(path, m)
	expect(m.preferences.weights == weights and m.memory.ages == section.experiences, "roundtrip")
	m.preferences.reset()
	session.queue_state(m)
	m.memory.completed("flores")
	session.queue_state(m)
	session.finish()
	var loaded := storage.load_local()
	expect(loaded.document.other.fixture == document.other.fixture and loaded.document.minilife.weights == Model.NEUTRAL, "reset preserva outros campos")
	var reopened := Model.new()
	var reopened_session := Session.new(path, reopened)
	expect(reopened_session.writable and reopened.memory.ages == m.memory.ages, "última gravação enfileirada")
	expect(storage.inspect_file(path + ".bak").state == "valid", "backup válido")
	var invalid_cases := 0
	for invalid: Variant in [NAN, INF, "0.8", true, -0.1, 1.1, null]:
		expect(not Storage.valid_section({"version": 1, "weights": {"brincar": invalid}}), "peso inválido")
		invalid_cases += 1
	for bad: Variant in [{"version": 1, "weights": {"x": 0.6}}, {"version": 1, "experiences": {"bola": 4}},
			{"version": 1, "experiences": {"bola": 0.2}}, {"version": 1, "experiences": {"x": 1}},
			{"version": 0}, {"version": 2}, {"version": true}, {"version": 1, "raw_events": []}, {}]:
		expect(not Storage.valid_section(bad), "esquema inválido")
		invalid_cases += 1
	var broken := "{interrompido"
	raw_write(path, broken)
	expect(storage.load_local().source == "recuperado .bak", "fallback para backup")
	expect(storage.write_local(document) == OK and FileAccess.get_file_as_string(path + ".rejected") == broken, "original corrompido preservado")
	var broken_again := "{segunda corrupção"
	expect(raw_write(path, broken_again), "segunda corrupção do principal")
	var recovered_model := Model.new()
	var recovered_session := Session.new(path, recovered_model)
	expect(recovered_session.load_source == "recuperado .bak", "segunda recuperação pelo backup")
	recovered_model.state_changed.connect(recovered_session.queue_state.bind(recovered_model))
	expect(recovered_model.invite("bola"), "escolha que dispara a segunda recuperação")
	recovered_session.finish()
	expect(recovered_session.writable and storage.inspect_file(path).state == "valid", "principal restaurado na segunda recuperação")
	expect(FileAccess.get_file_as_string(path + ".rejected") == broken and
		FileAccess.get_file_as_string(path + ".rejected.1") == broken_again, "duas cópias corrompidas preservadas")
	expect(recovered_model.invite("flores") and recovered_model.preferences.weights.explorar == 0.625,
		"nova preferência após a segunda recuperação")
	recovered_session.finish()
	var restarted_model := Model.new()
	var restarted_session := Session.new(path, restarted_model)
	expect(restarted_session.load_source == "principal" and restarted_model.preferences.weights.explorar == 0.625,
		"nova preferência carregada do principal após reabrir")
	expect(restarted_session.document.get("other", {}).get("fixture") == 19,
		"campo externo preservado após duas recuperações")
	# Janela de interrupção após rotação do principal e antes da promoção.
	raw_write(path + ".pending", JSON.stringify(document, "", true, true))
	DirAccess.remove_absolute(path)
	expect(storage.load_local().source == "recuperado .pending", "promoção interrompida")
	expect(storage.write_local(document) == OK and storage.inspect_file(path).state == "valid", "próxima gravação recupera transação")
	var future := '{"minilife":{"version":17}}'
	raw_write(path, future)
	expect(not storage.load_local().writable and storage.write_local(document) != OK and FileAccess.get_file_as_string(path) == future, "versão desconhecida intacta")
	raw_write(path, '{"minilife":{"version":1,"weights":{"explorar":0.75}}}')
	var sparse := Model.new()
	var restored := Session.new(path, sparse)
	expect(restored.writable and sparse.preferences.weights.brincar == 0.5 and sparse.preferences.weights.explorar == 0.75, "campos ausentes")
	print("SAVE entradas inválidas rejeitadas=", invalid_cases, " backup, pendente, reset e versão futura verificados")
	return true


func restart() -> bool:
	var path := folder.path_join("restart.json")
	for mode: String in ["write", "read"]:
		var output := []
		var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--log-file", folder.path_join(mode + ".log"), "--script", "res://tests/restart_probe.gd", "--", mode, path]
		var code := OS.execute(OS.get_executable_path(), args, output, true)
		var log_text := str(output)
		expect(code == 0 and log_text.contains("RESTART_OK") and not log_text.contains("SCRIPT ERROR"), "processo " + mode)
		if code != 0:
			printerr(log_text)
	return true
