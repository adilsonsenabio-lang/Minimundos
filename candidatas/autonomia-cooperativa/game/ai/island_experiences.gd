extends "res://pilot/memory/storage.gd"

const VERSION := 1
const RingMemory := preload("res://world/favo_ring_memory.gd")
const HISTORY_LIMIT := 12
const FACTS := {
	"princess": {"activity": "ball", "fact": "returned_ball", "context": "ball/clearing"},
	"pet": {"activity": "ring", "fact": "slid_ring", "context": "ring/clearing"},
}
const NEAR_MARGIN := RingMemory.BONUS
const FATIGUE_LIMIT := RingMemory.MAX_FATIGUE
const REOPEN_AGE := RingMemory.MIN_AGE

var history := {"princess": [], "pet": []}
var generation := 0
var run_id := Crypto.new().generate_random_bytes(16).hex_encode()
var last_request := {"princess": 0, "pet": 0}
var newest_at := {}
var considered := {}
var can_write := false
var status := "sessão"

func _init(folder: String) -> void:
	super(folder)
	envelope = "island_experiences"

func load_profile() -> void:
	var owner := acquire()
	var loaded := choose(scan())
	can_write = owner and loaded.writable
	status = loaded.source if owner else "somente leitura"
	if loaded.has("doc"):
		var data: Dictionary = loaded.doc[envelope]
		generation = int(data.generation)
		history = data.history

func valid_document(doc: Variant) -> bool:
	if not doc is Dictionary or doc.size() != 1 or not doc.get(envelope) is Dictionary:
		return false
	var data: Dictionary = doc[envelope]
	if data.size() != 3 or data.get("version") != VERSION or not Duo.integer(data.get("generation"), Duo.LIMIT):
		return false
	var records: Variant = data.get("history")
	if not records is Dictionary or records.size() != FACTS.size():
		return false
	var seen := {}
	for actor: String in FACTS:
		var entries: Variant = records.get(actor)
		if not entries is Array or entries.size() > HISTORY_LIMIT:
			return false
		for entry: Variant in entries:
			if not valid_entry(entry, actor) or seen.has(entry.id):
				return false
			seen[entry.id] = true
	return true

func valid_entry(entry: Variant, actor: String) -> bool:
	if not entry is Dictionary or entry.size() != 6 or entry.get("actor") != actor:
		return false
	var rules: Dictionary = FACTS[actor]
	if entry.get("fact") != rules.fact or entry.get("result") != "completed" or entry.get("origin") != "player":
		return false
	var context: Variant = entry.get("context")
	if not context is String or context != rules.context or not entry.get("id") is String:
		return false
	var parts: PackedStringArray = entry.id.split("/")
	return parts.size() == 3 and parts[0].length() == 32 and parts[0].is_valid_hex_number(false) \
			and parts[1] == actor and parts[2].is_valid_int() and str(int(parts[2])) == parts[2] \
			and int(parts[2]) > 0 and int(parts[2]) <= Duo.LIMIT

# Called from the two physical completion paths after player participation.
func record_play(actor: StringName, activity: String, request_id: int, now: float) -> Dictionary:
	var key := String(actor)
	var rules: Dictionary = FACTS.get(key, {})
	if rules.get("activity") != activity or request_id <= int(last_request.get(key, 0)) \
			or request_id > Duo.LIMIT or run_id.length() != 32:
		return {}
	last_request[key] = request_id
	var entry := {"id": "%s/%s/%d" % [run_id, key, request_id], "actor": key, "fact": rules.fact,
			"result": "completed", "origin": "player", "context": rules.context}
	var entries: Array = history[key]
	entries.append(entry)
	if entries.size() > HISTORY_LIMIT:
		entries.pop_front()
	newest_at[key] = now
	if can_write:
		persist()
	return entry.duplicate()

func persist() -> void:
	if generation >= Duo.LIMIT:
		can_write = false
		status = "limite de geração"
		return
	var err := write_local({envelope: {"version": VERSION, "generation": generation + 1, "history": history}})
	if err == OK:
		generation += 1
		status = "salvo"
	else:
		can_write = false
		status = error_string(err)

func preference(actor: StringName) -> Dictionary:
	var key := String(actor)
	var entries: Array = history.get(key, [])
	var evidence: Array[String] = []
	for entry: Dictionary in entries.slice(-2):
		evidence.append(entry.id)
	return {"activity": FACTS[key].activity, "evidence": evidence,
			"consolidated": evidence.size() >= 2} if FACTS.has(key) else {}

# The native scorer supplies its original winner and scores from a single draw.
func evaluate(actor: StringName, baseline: String, scores: Dictionary, rejected: Dictionary,
		fatigue: float, rest_required: bool, busy: bool, now: float) -> Dictionary:
	var memory := preference(actor)
	var target: String = memory.activity
	var evidence: Array = memory.evidence
	var trace := {"base": baseline, "final": baseline, "target": target, "evidence": evidence,
			"consolidated": memory.consolidated, "reason": "", "bonus": 0.0}
	if rest_required or baseline == "rest" or fatigue >= FATIGUE_LIMIT:
		trace.reason = "necessidade_de_descanso"
	elif busy:
		trace.reason = "ocupação"
	elif evidence.is_empty():
		trace.reason = "sem_evidência"
	elif considered.get(actor) == evidence.back():
		trace.reason = "evidência_já_usada"
	elif rejected.has(target) or not scores.has(target):
		trace.reason = rejected.get(target, "fora_das_alternativas_elegíveis")
	elif baseline.is_empty():
		trace.reason = "sem_escolha_nativa"
	elif target == "ring" and now - float(newest_at.get(String(actor), 0.0)) < REOPEN_AGE:
		trace.reason = "intervalo_da_lembrança"
	elif target == "ring" and newest_at.has(String(actor)) \
			and now - float(newest_at[String(actor)]) > RingMemory.MAX_AGE:
		trace.reason = "lembrança_da_sessão_expirou"
	else:
		var bonus := NEAR_MARGIN if memory.consolidated or target == "ring" else 0.025
		var gap := float(scores[baseline].total) - float(scores[target].total)
		trace["gap"] = gap
		if gap >= bonus:
			trace.reason = "vantagem_nativa"
		else:
			trace.final = target
			trace.bonus = bonus if baseline != target else 0.0
			trace.reason = "experiência_próxima" if baseline != target else "mesma_escolha_nativa"
	return trace

func consume(actor: StringName, trace: Dictionary) -> void:
	considered[actor] = trace.evidence.back()
