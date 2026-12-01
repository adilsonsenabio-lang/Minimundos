extends SceneTree

const Model := preload("res://ai/garden_model.gd")
const Routine := preload("res://hybrid/routine.gd")
const Router := preload("res://hybrid/reflection_router.gd")
const Fake := preload("res://hybrid/fake_provider.gd")
const Absent := preload("res://hybrid/no_provider.gd")
const Storage := preload("res://hybrid/reflection_memory.gd")
const Demo := preload("res://hybrid/demo.tscn")
const OFFER := '{"schema":1,"target":"sombra","reason":"descanso","boost":0.04,"ttl":20}'

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred("run")


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("Falhou: ", message)


func run() -> void:
	var model := Model.new()
	var local := Fake.new()
	var online := Fake.new()
	var router := Router.new(model, local, online)
	expect(router.request() and local.requests == 0 and online.requests == 0, "modo nativo sem consultas")
	router.advance(2.0)
	router.local_enabled = true
	local.payload = OFFER
	router.online_first = true
	router.online_enabled = true
	expect(router.request() and not router.request(), "uma consulta por vez")
	router.advance(0.1)
	expect(online.requests == 0 and router.choice.target == "sombra", "online sem autorização não executa")
	expect(local.last_facts.keys().size() == 4 and local.last_facts.has("eligible")
		and local.last_facts.has("needs") and local.last_facts.has("preferences")
		and local.last_facts.has("schema"), "payload restrito a fatos")
	expect(model.preferences.weights == Model.NEUTRAL and model.executor.active == null,
		"reflexão não altera peso nem ordena ação")
	router.advance(2.0)
	router.request()
	router.advance(0.1)
	expect(router.status == "proposta duplicada" and router.choice.is_empty(), "deduplicação")
	router.advance(2.0)
	router.request()
	var old_ticket := local.ticket
	router.cancel()
	local.finished.emit(old_ticket, 200, OFFER)
	expect(router.status == "cancelada" and router.choice.is_empty(), "resposta tardia descartada")
	router.advance(2.0)
	router.request()
	model.blocked["sombra"] = true
	router.advance(0.1)
	expect(router.status == "proposta rejeitada", "revalida rota na resposta")
	model.blocked.clear()

	for code: int in [401, 429, 503]:
		var fallback := Router.new(model, local, online)
		fallback.online_first = true
		fallback.online_enabled = true
		fallback.online_authorized = true
		fallback.local_enabled = true
		online.status = code
		fallback.request()
		fallback.advance(0.1)
		fallback.advance(0.1)
		expect(fallback.source == "local simulado" and not fallback.choice.is_empty(), "fallback HTTP %d" % code)
	var cooled := Router.new(model, local, online)
	cooled.online_first = true
	cooled.online_enabled = true
	cooled.online_authorized = true
	cooled.local_enabled = true
	online.status = 429
	cooled.request()
	cooled.advance(0.1)
	cooled.advance(0.1)
	var calls_before := online.requests
	cooled.advance(2.0)
	cooled.request()
	cooled.advance(0.1)
	expect(online.requests == calls_before, "429 ativa espera antes de nova consulta online")
	var timed := Router.new(model, Absent.new(), online)
	timed.online_first = true
	timed.online_enabled = true
	timed.online_authorized = true
	online.delay = 30.0
	timed.request()
	timed.advance(4.0)
	expect(timed.source == "nativa" and timed.status == "tempo limite", "timeout sem travar")
	online.delay = 0.01

	var budget := Router.new(model, Absent.new(), online)
	budget.online_first = true
	budget.online_enabled = true
	budget.online_authorized = true
	online.status = 200
	online.payload = OFFER
	for attempt: int in range(4):
		budget.request()
		budget.advance(2.1)
	expect(budget.online_calls == 3 and budget.source == "nativa", "orçamento online simulado")
	var missing := Router.new(model, Absent.new(), Fake.new())
	missing.local_enabled = true
	missing.request()
	expect(missing.source == "nativa" and missing.status == "HTTP 503", "provedor local indisponível")

	for invalid: String in ["{}", "[1]", "comando", OFFER.replace("0.04", "0.50"),
			OFFER.replace("sombra", "shell"), OFFER.replace("descanso", "https://example.org"),
			OFFER.replace('"ttl":20', '"ttl":20,"comando":"executar"'),
			OFFER.replace('"ttl":20', '"ttl":20,"ttl":20'), OFFER.replace('"ttl":20}', '"ttl":20,}'),
			" ".repeat(513)]:
		expect(Routine.parse(invalid).is_empty(), "resposta inválida ou excessiva")
	model.needs.descansar = 0.9
	expect(Routine.facts(model).eligible == ["sombra"], "regra nativa de descanso")
	model.step(0.1)
	expect(model.executor.active != null, "autonomia nativa continua")

	var folder := "user://hybrid-test-%d" % OS.get_process_id()
	expect(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) == OK,
		"pasta sintética")
	var path := folder.path_join("reflection.json")
	var memory := Storage.new(path)
	var unrelated := FileAccess.open(folder.path_join("jardim.json"), FileAccess.WRITE)
	unrelated.store_string("save sintético independente")
	unrelated.close()
	var choice := Routine.parse(OFFER)
	expect(memory.save_last(choice) == OK and Storage.new(path).load_last() == choice, "persistência")
	var second := Routine.parse(OFFER.replace("0.04", "0.03"))
	expect(memory.save_last(second) == OK, "segunda versão")
	var corrupt := FileAccess.open(path, FileAccess.WRITE)
	corrupt.store_string("{inválido")
	corrupt.close()
	expect(Storage.new(path).load_last() == choice, "recuperação pelo backup")
	expect(memory.clear() == OK and Storage.new(path).load_last().is_empty(), "rollback explícito")
	expect(FileAccess.get_file_as_string(folder.path_join("jardim.json")) == "save sintético independente",
		"isolamento do save nativo")
	var demo = Demo.instantiate()
	demo.memory = Storage.new(folder.path_join("preview.json"))
	root.add_child(demo)
	demo.set_process(false)
	demo.set_physics_process(false)
	expect(demo.memory.save_last(choice) == OK, "prévia anterior sintética")
	demo.saved = demo.memory.load_last()
	demo._mode(1)
	demo._request()
	demo.router.advance(0.1)
	expect(demo.router.choice.get("target") == "sombra", "proposta recebida antes do bloqueio")
	demo.model.blocked["sombra"] = true
	demo._save()
	expect(demo.notice.contains("inelegível") and demo.memory.load_last() == choice
		and demo.saved == choice, "bloqueio tardio recusa e preserva a última prévia")
	demo.model.blocked.clear()
	demo.router.clock = demo.router.valid_until
	demo._save()
	expect(demo.notice.contains("expirou") and demo.memory.load_last() == choice,
		"expiração no clique recusa mesmo antes da próxima atualização")
	demo.router.advance(0.0)
	demo._request()
	demo.router.advance(0.1)
	demo._save()
	expect(is_equal_approx(demo.memory.load_last().get("boost", 0.0), 0.05),
		"prévia atual e elegível pode ser guardada")
	demo.memory.clear()
	demo.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join("jardim.json")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	var start := Time.get_ticks_usec()
	for index: int in range(1000):
		Routine.parse(OFFER)
	print("HYBRID parse+validação média us=", (Time.get_ticks_usec() - start) / 1000.0)
	print("HYBRID verificações=%d falhas=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
