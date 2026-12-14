extends RefCounted

const TARGETS := ["explore", "flowers", "puddle", "ball"]
const REASONS := ["variedade", "preferencia"]
const WAIT_MS := 10000
const BACKOFF_MS := 30000
const DEADLINE_MS := 15000
const MAX_BOOST := 0.02
const MAX_TTL := 8

var serial := 0
var next_at := 0
var pending: Dictionary = {}
var preview: Dictionary = {}
var queued: Dictionary = {}
var status := "sem consulta"
var accepted := 0
var rejected := 0
var attempts := 0
var expiry := 0
var _syntax := RegEx.new()
var _cancel_transport := Callable()

func _init() -> void:
	var member := '"[a-z]+"\\s*:\\s*(?:"[a-z]+"|(?:0|[1-9][0-9]*)(?:\\.[0-9]+)?)\\s*'
	_syntax.compile('^\\s*\\{\\s*(?:%s,\\s*){4}%s\\}\\s*$' % [member, member])

func parse(raw: String) -> Dictionary:
	if raw.to_utf8_buffer().size() > 512 or _syntax.search(raw) == null:
		return {}
	var value: Variant = JSON.parse_string(raw)
	if not value is Dictionary or value.size() != 5:
		return {}
	var boost: Variant = value.get("boost")
	var ttl: Variant = value.get("ttl")
	if value.get("schema") != 1 or value.get("target") not in TARGETS or value.get("reason") not in REASONS:
		return {}
	if not (boost is float or boost is int) or not is_finite(boost) or boost <= 0.0 or boost > MAX_BOOST:
		return {}
	if not (ttl is float or ttl is int) or not is_finite(ttl) or ttl != floorf(ttl) or ttl < 1.0 or ttl > MAX_TTL:
		return {}
	return value

func supports(facts: Dictionary, p: Dictionary) -> bool:
	if p.target not in facts.get("eligible", []):
		return false
	if p.reason == "preferencia":
		return p.target in facts.get("preferred", [])
	return p.target != facts.get("last_completed", "")

# The fixture receives only an immutable value copy of actor facts, not the ticket or any engine object.
func fixture(facts: Dictionary) -> String:
	for id: String in facts.eligible:
		if id != facts.get("last_completed", ""):
			return JSON.stringify({"schema": 1, "target": id, "reason": "variedade", "boost": 0.01, "ttl": 8})
	return ""

func request(facts: Dictionary, binding: Dictionary, now: int, cancel_transport: Callable = Callable(), simulate: bool = true) -> bool:
	if not pending.is_empty() or now < next_at:
		return false
	if facts.get("actor") != binding.get("actor") or facts.get("actor") not in ["princess", "pet"] \
			or facts.get("eligible", []).size() < 2 or JSON.stringify(facts).to_utf8_buffer().size() > 4096:
		status = "sem alternativas elegíveis"
		return false
	serial += 1
	attempts += 1
	var token := binding.duplicate()
	token["ticket"] = serial
	pending = {"token": token, "sent": facts.duplicate(true), "started": now}
	_cancel_transport = cancel_transport
	if simulate:
		queued = {"token": token.duplicate(), "raw": fixture(facts.duplicate(true)), "at": now + 200}
	preview.clear()
	next_at = now + WAIT_MS
	status = "aguardando simulação"
	return true

func reject(reason: String, now: int) -> void:
	rejected += 1
	next_at = maxi(next_at, now + BACKOFF_MS)
	status = reason

# Overridden only by the isolated test router.
func trace_outcome(_ticket: Variant, _reason: String) -> void:
	pass

func receive(token: Dictionary, raw: String, binding: Dictionary, current: Dictionary, now: int) -> bool:
	# Do not clear a newer pending request when an old callback arrives.
	if pending.is_empty() or token != pending.token:
		return false
	if watchdog(binding, now):
		return false
	var p := pending
	pending = {}
	queued = {}
	_cancel_transport = Callable()
	if raw.is_empty():
		trace_outcome(token.get("ticket"), "empty_suggestion")
		status = "sem sugestão"
		return false
	var value := parse(raw)
	var diagnosis := ""
	if value.is_empty():
		diagnosis = "invalid_contract"
	elif not supports(p.sent, value):
		diagnosis = "target_ineligible_at_send" if value.target not in p.sent.get("eligible", []) else "reason_unsupported_at_send"
	elif current.get("actor") != token.actor:
		diagnosis = "actor_unavailable_at_reply" if current.is_empty() else "actor_mismatch_at_reply"
	elif not supports(current, value):
		diagnosis = "target_ineligible_at_reply" if value.target not in current.get("eligible", []) else "reason_unsupported_at_reply"
	if not diagnosis.is_empty():
		trace_outcome(token.get("ticket"), diagnosis)
		reject("sugestão descartada", now)
		return false
	preview = value
	expiry = mini(now + int(value.ttl) * 1000, int(p.started) + DEADLINE_MS)
	status = "prévia validada"
	accepted += 1
	trace_outcome(token.get("ticket"), "accepted")
	return true

func ready(now: int) -> bool:
	return not queued.is_empty() and now >= int(queued.at)

func expire(now: int) -> void:
	if not preview.is_empty() and now >= expiry:
		preview.clear()
		status = "prévia vencida"

# A frame-driven watchdog also runs if the transport never calls back.
func watchdog(binding: Dictionary, now: int) -> bool:
	if pending.is_empty():
		return false
	if now >= int(pending.started) + DEADLINE_MS:
		trace_outcome(pending.token.get("ticket"), "deadline")
		_abort("tempo limite", now, true)
		return true
	for field: String in ["actor", "profile", "session", "scene"]:
		if pending.token.get(field) != binding.get(field):
			trace_outcome(pending.token.get("ticket"), "binding_changed_" + field)
			_abort("contexto mudou", now, true)
			return true
	return false

func _abort(reason: String, now: int, back_off: bool) -> void:
	var abort_transport := _cancel_transport
	_cancel_transport = Callable()
	pending = {}
	queued = {}
	preview = {}
	expiry = 0
	if back_off:
		reject(reason, now)
	else:
		status = reason
	# A synchronous callback during transport cancellation must already be stale.
	if abort_transport.is_valid():
		abort_transport.call()

func cancel() -> void:
	_abort("cancelada", 0, false)
