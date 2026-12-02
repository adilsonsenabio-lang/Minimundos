extends SceneTree

const Demo := preload("res://hybrid/demo.tscn")
const Ollama := preload("res://hybrid/ollama_provider.gd")
const Router := preload("res://hybrid/reflection_router.gd")
const Storage := preload("res://hybrid/reflection_memory.gd")
const Stub := preload("res://hybrid/ollama_stub.gd")

class StubProvider extends Ollama:
	var stub: Stub

	func _init(host: Node, server: Stub, timeout: float = 2.0) -> void:
		super(host, timeout)
		stub = server

	func _url(path: String) -> String:
		return stub.url(path)

var stub := Stub.new()
var demo
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func expect(value: bool, detail: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("Falhou: ", detail)


func create_demo(use_stub: bool, timeout: float = 2.0) -> void:
	if is_instance_valid(demo):
		demo.router.cancel()
		demo.free()
	demo = Demo.instantiate()
	demo.memory = Storage.new("user://ollama-test-%d.json" % OS.get_process_id())
	if use_stub:
		demo.ollama = StubProvider.new(demo, stub, timeout)
		demo.router = Router.new(demo.model, demo.local, demo.online, demo.ollama)
	root.add_child(demo)


func wait_until(predicate: Callable, seconds: float) -> void:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		stub.poll()
		await process_frame


func idle() -> bool:
	return demo.router.active == null


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--real" in args or "--verify-local-fallback" in args:
		await run_real("--verify-local-fallback" in args)
	else:
		await run_stub()
	if is_instance_valid(demo):
		demo.router.cancel()
		demo.free()
	print("OLLAMA verificações=%d falhas=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func run_stub() -> void:
	expect(stub.server.listen(0, "127.0.0.1") == OK, "stub escuta só em loopback")
	if failures > 0:
		return
	var native_path := "user://ollama-test-native-%d.json" % OS.get_process_id()
	var file := FileAccess.open(native_path, FileAccess.WRITE)
	if file == null:
		expect(false, "save nativo sintético disponível")
		return
	file.store_string("save sintético de controle")
	file.close()
	var native_hash := FileAccess.get_sha256(native_path)
	create_demo(true)
	await process_frame
	expect(stub.paths.is_empty() and idle(), "abertura em modo nativo sem chamadas")
	demo._mode(3)
	await process_frame
	expect(stub.paths.is_empty() and idle(), "seleção sem chamada automática")
	demo.model.memory.completed("flores")
	demo._request()
	expect(not demo.router.request(), "uma consulta em voo")
	await wait_until(idle, 4.0)
	var payload := stub.payload
	expect(stub.paths == ["/api/status", "/api/tags", "/api/generate"], "preflight antes do POST")
	expect(payload.get("model") == Ollama.MODEL and payload.get("stream") == false
		and payload.get("think") == false and payload.get("keep_alive") == "2m"
		and payload.get("options", {}).get("num_ctx") == 2048
		and payload.get("options", {}).get("num_predict") == 128, "parâmetros HTTP e limites")
	var facts: Variant = JSON.parse_string(payload.get("prompt", ""))
	expect(facts is Dictionary and facts.keys().size() == 6 and facts.has("eligible")
		and facts.has("categories") and facts.has("needs") and facts.has("preferences")
		and facts.get("recent_completion_ages", {}).get("flores") == 0
		and not facts.has("energia") and not facts.has("text"), "fatos estruturados e agregados")
	var schema: Dictionary = payload.get("format", {})
	expect(schema.get("additionalProperties") == false
		and schema.get("required") == ["schema", "target", "reason", "boost", "ttl"]
		and schema.get("properties", {}).get("target", {}).get("enum") == facts.get("eligible"),
		"schema estrito e restrito ao catálogo elegível")
	expect(demo.router.source == Router.REAL_LOCAL and demo.router.choice.get("target") == "sombra"
		and demo.router.real_latency >= 0.0, "proposta válida e latência medida via stub")
	demo._save()
	var saved: Dictionary = demo.memory.load_last()
	demo.model.blocked["sombra"] = true
	demo._save()
	expect(not saved.is_empty() and demo.memory.load_last() == saved
		and demo.notice.contains("inelegível"), "revalida no clique e mantém prévia")
	demo.memory.clear()

	for entry: Array in [
		["cloud", "sem nuvem", 1], ["missing", "indisponível", 2], ["remote", "indisponível", 2],
		["redirect", "redirecionamento", 3], ["status", "HTTP 429", 3], ["body", "limite", 3],
		["truncated", "incompleta", 3], ["unfinished", "incompleta", 3], ["tokens", "incompleta", 3],
		["extra", "rejeitada", 3], ["oversized", "limite", 3], ["wrong_model", "incompleta", 3],
		["unsupported", "incompatível", 3], ["inconsistent", "rejeitada", 3],
	]:
		stub.fault = entry[0]
		stub.paths.clear()
		create_demo(true)
		demo._mode(3)
		demo._request()
		await wait_until(idle, 4.0)
		expect(demo.router.source == "nativa" and demo.router.status.contains(entry[1])
			and demo.router.choice.is_empty() and stub.paths.size() == entry[2], "fallback " + entry[0])
		if stub.fault == "status":
			demo.router.advance(2.1)
			demo.router.request()
			expect(idle() and demo.router.status.contains("intervalo") and stub.paths.size() == 3,
				"backoff real bloqueia nova tentativa")

	stub.fault = "hold"
	stub.paths.clear()
	create_demo(true, 1.4)
	demo._mode(3)
	demo._request()
	var start: Vector2 = demo.model.executor.position
	await wait_until(idle, 4.0)
	stub.reply_generate()
	await process_frame
	var timeout_latency: float = demo.router.real_latency
	expect(stub.paths.has("/api/generate") and idle() and demo.router.status == "tempo limite"
		and demo.router.choice.is_empty() and timeout_latency >= 1.3, "timeout e descarte")
	expect(demo.model.executor.position.distance_to(start) > 0.1,
		"movimento autônomo enquanto a resposta HTTP atrasa")

	for fault: String in ["cancel", "changed"]:
		stub.paths.clear()
		create_demo(true)
		demo._mode(3)
		demo._request()
		await wait_until(func() -> bool: return stub.paths.has("/api/generate"), 2.0)
		expect(stub.paths.has("/api/generate"), "POST em voo para " + fault)
		var ticket: int = demo.router.ticket
		if fault == "cancel":
			demo.router.cancel()
			demo.ollama.finished.emit(ticket, 200, Stub.Offer)
		else:
			demo.model.blocked["sombra"] = true
		stub.reply_generate()
		await wait_until(idle, 3.0)
		var status: String = "cancelada" if fault == "cancel" else "proposta rejeitada"
		expect(demo.router.source == "nativa" and demo.router.status == status
			and demo.router.choice.is_empty(), "descarte após " + fault)

	stub.server.stop()
	create_demo(true)
	# Close the listener immediately after HTTPRequest captures its ephemeral URL.
	var listening := stub.server.listen(0, "127.0.0.1")
	demo._mode(3)
	demo._request()
	stub.server.stop()
	await wait_until(idle, 4.0)
	expect(listening == OK and demo.router.source == "nativa" and demo.router.status.contains("indisponível"),
		"serviço ausente")
	expect(FileAccess.get_sha256(native_path) == native_hash, "hash do save nativo sintético preservado")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(native_path))
	print("STUB timeout_s=%.3f; transporte HTTP loopback; inferência simulada" % timeout_latency)


func run_real(verify_fallback: bool) -> void:
	create_demo(false)
	var baseline := await measure(2.0, false)
	print("Nativa: ", baseline)
	for index: int in range(1 if verify_fallback else 2):
		if index > 0:
			create_demo(false)
		demo._mode(3)
		var before: Vector2 = demo.model.executor.position
		demo._request()
		var metrics := await measure(16.0, true)
		print("Ollama amostra %d: latência=%.3f s; fonte=%s; estado=%s; alvo=%s; avanço=%.3f; %s" % [
			index + 1, demo.router.real_latency, demo.router.source, demo.router.status,
			demo.router.choice.get("target", "—"), demo.model.executor.position.distance_to(before), metrics])
		if verify_fallback:
			expect(demo.router.source == "nativa" and demo.router.choice.is_empty()
				and demo.router.status.contains("sem nuvem"), "preflight real bloqueia inferência sem modo local")
			await measure(2.0, false)
			expect(demo.model.executor.position.distance_to(before) > 0.1 or demo.model.completed > 0,
				"autonomia nativa após fallback do serviço real")
			return
		expect(demo.router.source == Router.REAL_LOCAL and not demo.router.choice.is_empty(),
			"inferência real gerou prévia válida")
		if demo.router.source == "nativa" and demo.router.status.contains("sem nuvem"):
			return
		await measure(2.1, false)


func measure(seconds: float, until_idle: bool) -> Dictionary:
	var start := Time.get_ticks_usec()
	var latest := start
	var max_frame_usec := 0
	var frames := 0
	var actions: int = demo.model.completed
	while latest - start < seconds * 1000000 and (not until_idle or not idle()):
		await process_frame
		var now := Time.get_ticks_usec()
		max_frame_usec = maxi(max_frame_usec, now - latest)
		latest = now
		frames += 1
	var elapsed_usec := maxi(1, latest - start)
	return {"frames": frames, "fps": snappedf(frames * 1000000.0 / elapsed_usec, 0.1),
		"media_ms": snappedf(elapsed_usec / (1000.0 * maxi(1, frames)), 0.01),
		"max_ms": max_frame_usec / 1000.0, "acoes_concluidas": demo.model.completed - actions}
