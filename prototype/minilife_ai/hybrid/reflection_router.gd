extends RefCounted

const Provider := preload("res://hybrid/reflection_provider.gd")
const Routine := preload("res://hybrid/routine.gd")
const Model := preload("res://ai/garden_model.gd")
const Ollama := preload("res://hybrid/ollama_provider.gd")
const REAL_LOCAL := "Ollama local real"
const TIMEOUT := 4.0
const INTERVAL := 2.0
const BACKOFF := 10.0
const ONLINE_LIMIT := 3

var choice: Dictionary = {}
var source: String = "nativa"
var status: String = "sem consulta"
var online_calls: int = 0
var simulated_latency: float = 0.0
var online_enabled: bool = false
var online_authorized: bool = false
var online_first: bool = false
var local_enabled: bool = false
var ollama_enabled: bool = false
var real_latency: float = -1.0

var model: Model
var local: Provider
var online: Provider
var ollama: Ollama
var active: Provider
var pending: Array[String] = []
var sent: Dictionary = {}
var serial: int = 0
var ticket: int = 0
var clock: float = 0.0
var started: float = 0.0
var next_request: float = 0.0
var online_after: float = 0.0
var local_after: float = 0.0
var valid_until: float = 0.0
var last_offer: String = ""
var budget_day: int = 0


func _init(state: Model, local_provider: Provider, online_provider: Provider,
		ollama_provider: Ollama = null) -> void:
	model = state
	local = local_provider
	online = online_provider
	ollama = ollama_provider
	local.finished.connect(_receive)
	if online != local:
		online.finished.connect(_receive)
	if ollama != null:
		ollama.finished.connect(_receive)


func request() -> bool:
	if active != null or clock < next_request:
		return false
	var today := floori(Time.get_unix_time_from_system() / 86400.0)
	if today > budget_day:
		budget_day = today
		online_calls = 0
	choice.clear()
	sent = Routine.local_facts(model) if ollama_enabled else Routine.facts(model)
	pending.clear()
	# Preferir online é uma escolha explícita. Falha no local padrão volta ao nativo.
	next_request = clock + INTERVAL
	if ollama_enabled:
		if ollama != null and clock >= local_after:
			pending.append(REAL_LOCAL)
		_start_next("Ollama indisponível" if ollama == null else
			("aguardando intervalo após falha do Ollama" if clock < local_after else "consulta local"))
		return true
	if online_first and online_enabled and online_authorized and online_calls < ONLINE_LIMIT and clock >= online_after:
		pending.append("online simulado")
	if local_enabled:
		pending.append("local simulado")
	_start_next("modo nativo")
	return true


func advance(seconds: float) -> void:
	clock += maxf(0.0, seconds)
	if not choice.is_empty() and clock >= valid_until:
		choice.clear()
		source = "nativa"
		status = "proposta expirada"
	if active == null:
		return
	var elapsed := ollama.elapsed() if active == ollama else clock - started
	var timeout := ollama.timeout_seconds if active == ollama else TIMEOUT
	if elapsed >= timeout:
		var was_online := source == "online simulado"
		if active == ollama:
			real_latency = elapsed
			local_after = clock + BACKOFF
		active.cancel()
		active = null
		if was_online:
			online_after = clock + BACKOFF
		_start_next("tempo limite")
		return
	active.advance(seconds)


func choice_issue() -> String:
	if choice.is_empty():
		return "Nenhuma proposta válida para guardar"
	if clock >= valid_until:
		return "A proposta expirou; solicite outra"
	if choice.target not in Routine.facts(model).eligible:
		return "O alvo ficou inelegível; solicite outra proposta"
	if source == REAL_LOCAL and not Routine.matches_local_facts(choice, Routine.local_facts(model)):
		return "A proposta ficou incompatível com os fatos atuais"
	return ""


func cancel() -> void:
	if active != null:
		if active == ollama:
			real_latency = ollama.elapsed()
		active.cancel()
	active = null
	pending.clear()
	choice.clear()
	ticket = 0
	source = "nativa"
	status = "cancelada"


func _start_next(reason: String) -> void:
	if pending.is_empty() or sent.eligible.is_empty():
		active = null
		choice.clear()
		ticket = 0
		source = "nativa"
		status = "sem alvos elegíveis" if sent.eligible.is_empty() else reason
		return
	source = pending.pop_front()
	match source:
		"online simulado": active = online
		REAL_LOCAL: active = ollama
		_: active = local
	if source == "online simulado":
		online_calls += 1
	started = clock
	serial += 1
	ticket = serial
	status = "consultando · " + reason
	active.request(ticket, sent)


func _receive(id: int, code: int, payload: String) -> void:
	if active == null or id != ticket:
		return
	var was_online := source == "online simulado"
	var was_ollama := active == ollama
	active = null
	if was_ollama:
		real_latency = ollama.elapsed()
	else:
		simulated_latency = clock - started
	if code != 200:
		if was_online and (code == 429 or code >= 500):
			online_after = clock + BACKOFF
		if was_ollama:
			local_after = clock + BACKOFF
		_start_next(ollama.failure if was_ollama else "HTTP %d" % code)
		return
	var proposed := Routine.parse(payload)
	if proposed.is_empty() or proposed.target not in sent.eligible \
			or proposed.target not in Routine.facts(model).eligible:
		_start_next("proposta rejeitada")
		return
	if was_ollama and (not Routine.matches_local_facts(proposed, sent)
			or not Routine.matches_local_facts(proposed, Routine.local_facts(model))):
		_start_next("proposta incompatível com os fatos")
		return
	var stamp := JSON.stringify(proposed)
	if stamp == last_offer and clock < valid_until:
		_start_next("proposta duplicada")
		return
	last_offer = stamp
	choice = proposed
	valid_until = clock + float(proposed.ttl)
	status = "proposta validada · prévia"
