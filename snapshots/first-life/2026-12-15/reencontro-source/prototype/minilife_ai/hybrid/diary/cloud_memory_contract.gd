extends RefCounted
## Candidate transport contract only. No endpoint, key, requests, persistence, or game actions.
const VERSION := 1
const MAX_MEMORIES := 4
const ACTORS := ["princess", "pet"]
const ACTIVITIES := ["ball", "puddle", "flowers", "rest", "company", "ring"]
const MOODS := ["Alegria", "Curiosidade", "Encanto", "Aconchego", "Tranquilidade", "nao_registrada"]
const TRAITS := ["companhia", "brincadeira", "equilibrado"]
const PREFS := ["habitual", "moderada", "menor"]
const ENERGY := ["alto", "medio", "baixo"]
const CURIOSITY := ["alta", "moderada", "baixa"]

static func valid_snapshot(facts: Dictionary) -> bool:
	return facts.get("actor") in ACTORS and facts.get("id") in ACTIVITIES \
		and facts.get("emocao") in MOODS and facts.get("traco") in TRAITS \
		and facts.get("preferencia") in PREFS and facts.get("cansaco") in ENERGY \
		and facts.get("curiosidade") in CURIOSITY and facts.get("serial") is int and facts.serial > 0

static func build(facts: Dictionary, confirmed_history: Array) -> Dictionary:
	if not valid_snapshot(facts):
		return {}
	var contextual := OS.get_environment("MM_HYBRID_CONTEXT_TRIAL") == "1"
	var origin := String(facts.get("origem", ""))
	var memories: Array[Dictionary] = []
	var seen := {}
	for entry in confirmed_history:
		if memories.size() >= MAX_MEMORIES:
			break
		if not entry is Dictionary or not valid_snapshot(entry) or entry.get("outcome") != "completed" \
				or entry.actor != facts.actor or entry.id != facts.id or entry.serial >= facts.serial \
				or seen.has(entry.serial):
			continue
		seen[entry.serial] = true
		if contextual:
			if not origin in ["player", "autonomous"] or not entry.get("origem") in ["player", "autonomous"] or entry.emocao != facts.emocao:
				continue
			memories.append({"id":"m%d" % (memories.size() + 1), "mood":entry.emocao, "context":entry.origem})
		else:
			memories.append({"id":"m%d" % (memories.size() + 1), "mood":entry.emocao})
	if contextual:
		var compatible: Array[Dictionary] = []
		if not memories.is_empty() and memories[0].context != origin:
			for row in memories.slice(1):
				if row.context == origin:
					compatible = [memories[0], row.duplicate()]
					compatible[1].id = "m2"
					break
		return {"version": 2, "personagem":facts.actor, "atividade":facts.id, "desfecho":"completed",
			"emocao":facts.emocao, "traco":facts.traco, "preferencia":facts.preferencia, "cansaco":facts.cansaco,
			"curiosidade":facts.curiosidade, "contexto":origin, "memorias":compatible}
	return {"version": VERSION, "personagem": facts.actor, "atividade": facts.id,
		"desfecho": "completed", "emocao": facts.emocao, "traco": facts.traco,
		"preferencia": facts.preferencia, "cansaco": facts.cansaco,
		"curiosidade": facts.curiosidade, "memorias": memories}

static func parse(raw: String, offered: Array) -> Dictionary:
	if raw.to_utf8_buffer().size() > 64:
		return {}
	# Strict grammar rejects extra/duplicate keys and noncanonical IDs.
	var grammar := RegEx.create_from_string('^\\s*\\{\\s*"memory_id"\\s*:\\s*(null|"m[1-4]")\\s*\\}\\s*$')
	if grammar.search(raw) == null:
		return {}
	var data: Variant = JSON.parse_string(raw)
	if not data is Dictionary:
		return {}
	var chosen: Variant = data.get("memory_id")
	if chosen == null:
		return {"accepted": true, "memory_id": null}
	for row in offered:
		if row is Dictionary and row.get("id") == chosen:
			return {"accepted": true, "memory_id": chosen}
	return {}

static func native_baseline(offer: Dictionary) -> String:
	# Compare against a no-model comparator: first prior same-mood memory, else none.
	for row in offer.get("memorias", []):
		if row is Dictionary and row.get("mood") == offer.get("emocao"):
			return String(row.get("id", ""))
	return ""
