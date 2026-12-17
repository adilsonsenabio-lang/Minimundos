extends RefCounted

const VERSION := 1
const TTL_MS := 2000
const MAX_REPLY_BYTES := 256
const TONES := ["breve", "sereno"]

# The native caller supplies this binding and evaluates fallback on the current frame.
# A transport, if ever used, exchanges values only and has no engine handles.
static func resolve(channel: String, raw: String, sent: Dictionary, current: Dictionary,
		fallback: String, now_ms: int) -> Dictionary:
	if channel not in ["local", "online"]:
		return result(fallback, "canal")
	if raw.is_empty():
		return result(fallback, "ausente")
	if now_ms < int(sent.get("sent_ms", -1)) or not sent.has("sent_ms") \
			or now_ms >= int(sent.sent_ms) + TTL_MS:
		return result(fallback, "expirado")
	for key: String in ["session", "actor", "revision"]:
		if not sent.has(key) or typeof(sent[key]) != typeof(current.get(key)) or sent[key] != current.get(key):
			return result(fallback, "contexto_mudou")
	if current.get("blocked", true):
		return result(fallback, "necessidade_ou_ocupação")
	if raw.to_utf8_buffer().size() > MAX_REPLY_BYTES:
		return result(fallback, "formato")
	var parser := JSON.new()
	if parser.parse(raw) != OK:
		return result(fallback, "formato")
	var response: Variant = parser.data
	var field := "tone" if channel == "local" else "id"
	if not response is Dictionary or response.size() != 3 or not response.get("version") is float \
			or response.version != VERSION or not response.get("ticket") is String \
			or not current.has("ticket") or response.ticket != sent.get("ticket") \
			or response.get("ticket") != current.ticket or not response.get(field) is String:
		return result(fallback, "formato")
	if channel == "local":
		if current.actor != "princess" or response.tone not in TONES:
			return result(fallback, "tom_incompatível")
		return result(response.tone, "aceito")
	if response.id not in sent.get("eligible", []) or response.id not in current.get("eligible", []):
		return result(fallback, "id_inelegível")
	return result(response.id, "aceito")

static func result(value: String, reason: String) -> Dictionary:
	return {"value": value, "reason": reason}

# V2 accepts a nonempty projection of ONE eligible native option.
const FIELDS := ["action", "destination", "style"]
# Godot accepts malformed JSON numbers (02 and 2.). The protocol uses integer 2.
static var version_token := RegEx.create_from_string('"version"\\s*:\\s*2\\s*[,}]')

static func fits(option: Dictionary, fields: Dictionary) -> bool:
	for field: String in fields:
		if option.get(field) != fields[field]:
			return false
	return true

static func contribution(raw: String, sent: Dictionary) -> Dictionary:
	var parser := JSON.new()
	if raw.to_utf8_buffer().size() > MAX_REPLY_BYTES or parser.parse(raw) != OK or not parser.data is Dictionary:
		return {"reason": "formato"}
	var data: Dictionary = parser.data
	if data.size() < 3 or data.size() > 5 or raw.count(":") != data.size() or raw.count(",") != data.size()-1 \
			or typeof(data.get("version")) != TYPE_FLOAT or data.version != 2 or not version_token.search(raw) \
			or not data.get("ticket") is String or data.ticket != sent.ticket:
		return {"reason": "formato"}
	data.erase("version")
	data.erase("ticket")
	for field in data:
		if field not in FIELDS or not data[field] is String:
			return {"reason": "formato"}
	for option: Dictionary in sent.eligible:
		if fits(option, data):
			return {"reason": "aceito", "fields": data}
	return {"reason": "id_inelegível"}

# Disputes keep the native field. Impossible combinations keep the whole native choice.
static func combine(votes: Dictionary, options: Array, native: Dictionary) -> Dictionary:
	var constraints := {}
	var origins := {}
	var conflict := false
	for field: String in FIELDS:
		var values := {}
		for source: String in votes:
			if votes[source].has(field):
				values.get_or_add(votes[source][field], []).append(source)
		if values.size() > 1:
			constraints[field] = native[field]
			conflict = true
		elif values.size() == 1:
			constraints[field] = values.keys()[0]
			for source: String in values.values()[0]:
				origins[source] = true
	var ranked := [native]
	ranked.append_array(options)
	for option: Dictionary in ranked:
		if fits(option, constraints):
			var ordered := origins.keys()
			ordered.sort()
			return {"choice": option, "origem": "+".join(ordered) if ordered else "nativa",
				"resultado": "conflito" if conflict else "aceito"}
	return {"choice": native, "origem": "nativa", "resultado": "incompatível"}
