extends RefCounted

const Memory := preload("res://ai/experience_memory.gd")
const IDS := ["princess", "pet"]
const ACTIVITIES := ["company", "rest", "explore"]
const OUTCOMES := ["completed", "refused", "cancelled"]
const LIMIT := 2147483647

class Profile:
	var weight := 0.50
	var wait_s := 0.0
	var alternatives := 0
	var memory := Memory.new()
	var counts := {"completed": 0, "refused": 0, "cancelled": 0}
	var reason := "preferência inicial"

	func snapshot() -> Dictionary:
		return {"company_weight": weight, "learning_wait_s": wait_s, "alternatives": alternatives,
				"ages": memory.ages.duplicate(), "social_counts": counts.duplicate()}

	func individual(activity: String) -> void:
		memory.completed(activity)
		alternatives += 1
		if alternatives == 4:
			weight = 0.5 + 0.9 * (weight - 0.5)
			alternatives = 0
			reason = "quatro atividades individuais"

	func social(outcome: String, alpha: float) -> void:
		counts[outcome] = mini(9999, counts[outcome] + 1)
		if outcome != "completed":
			return
		memory.completed("company")
		if wait_s <= 0.0:
			weight = minf(0.85, weight + alpha * (1.0 - weight))
			wait_s = 30.0
			alternatives = 0
			reason = "companhia concluída (+%.0f%% do saldo)" % (alpha * 100)

var profiles := {"princess": Profile.new(), "pet": Profile.new()}
var last_seq := 0

func advance(delta: float) -> void:
	if last_seq == LIMIT:
		return
	for p: Profile in profiles.values():
		p.wait_s = maxf(0.0, p.wait_s - delta)

func company_memory(id: String) -> float:
	return _raw_company_score(id, 0.0)

func _raw_company_score(id: String, company: float) -> float:
	var p: Profile = profiles[id]
	return company + 0.2 * (p.weight - 0.5) - 0.04 * (1.0 - p.memory.novelty("company"))

func score(id: String, company: float, tendency := 0.0) -> float:
	return clampf(_raw_company_score(id, company) + tendency, 0.0, 1.0)

func terminal(activity: String, initiator: String, origin: String, outcome: String, reason: String) -> Dictionary:
	return {"version": 1, "stage": "terminal", "seq": last_seq + 1, "activity": activity,
			"initiator_id": initiator, "participant_ids": IDS.duplicate() if activity == "company" else [initiator],
			"origin": origin, "outcome": outcome, "reason": reason}

func apply(event: Dictionary) -> bool:
	if event.size() != 9 or typeof(event.get("version")) != TYPE_INT or event.version != 1 or event.get("stage") != "terminal":
		return false
	if typeof(event.get("seq")) != TYPE_INT or event.seq != last_seq + 1 or event.seq > LIMIT:
		return false
	if event.get("activity") not in ACTIVITIES or event.get("initiator_id") not in IDS or event.get("outcome") not in OUTCOMES:
		return false
	if event.get("origin") not in ["autonomous", "player"] or not event.get("participant_ids") is Array:
		return false
	var ids: Array = event.participant_ids
	if event.outcome == "completed":
		if event.get("reason") != "completed":
			return false
	elif event.get("reason") not in ["fatigue", "preference_context", "distance", "blocked", "timeout", "other_context"]:
		return false
	if event.activity == "company":
		if ids.size() != 2 or not ids.has("princess") or not ids.has("pet"):
			return false
		for id: String in ids:
			var led: bool = event.origin == "autonomous" and id == event.initiator_id
			profiles[id].social(event.outcome, 0.20 if led else 0.10)
	else:
		if ids != [event.initiator_id] or event.origin != "autonomous" or event.outcome != "completed":
			return false
		profiles[event.initiator_id].individual(event.activity)
	last_seq = event.seq
	return true

func snapshot(generation: int) -> Dictionary:
	var actors := {}
	for id: String in IDS:
		actors[id] = profiles[id].snapshot()
	return {"minilife_duo": {"version": 1, "generation": generation, "last_seq": last_seq, "actors": actors}}

static func keys(value: Variant, expected: Array) -> bool:
	return value is Dictionary and value.size() == expected.size() and value.has_all(expected)

static func number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high

static func integer(value: Variant, high: int) -> bool:
	return number(value, 0, high) and floor(value) == value

static func valid(doc: Variant) -> bool:
	if not keys(doc, ["minilife_duo"]):
		return false
	var s: Variant = doc.minilife_duo
	if not keys(s, ["version", "generation", "last_seq", "actors"]):
		return false
	if not integer(s.version, 1) or s.version != 1 or not integer(s.generation, LIMIT) or not integer(s.last_seq, LIMIT) or not keys(s.actors, IDS):
		return false
	for id: String in IDS:
		var p: Variant = s.actors[id]
		if not keys(p, ["company_weight", "learning_wait_s", "alternatives", "ages", "social_counts"]):
			return false
		if not number(p.company_weight, 0.25, 0.85) or not number(p.learning_wait_s, 0, 30) or not integer(p.alternatives, 3):
			return false
		if not p.ages is Dictionary or not keys(p.social_counts, OUTCOMES):
			return false
		for activity: Variant in p.ages:
			if activity not in ACTIVITIES or not integer(p.ages[activity], Memory.HORIZON - 1):
				return false
		for n: Variant in p.social_counts.values():
			if not integer(n, 9999):
				return false
	return true

func restore(doc: Dictionary) -> bool:
	if not valid(doc):
		return false
	var s: Dictionary = doc.minilife_duo
	last_seq = int(s.last_seq)
	for id: String in IDS:
		var data: Dictionary = s.actors[id]
		var p: Profile = profiles[id]
		p.weight = data.company_weight
		p.wait_s = data.learning_wait_s
		p.alternatives = int(data.alternatives)
		p.memory.ages.clear()
		for activity: String in data.ages:
			p.memory.ages[activity] = int(data.ages[activity])
		for outcome: String in OUTCOMES:
			p.counts[outcome] = int(data.social_counts[outcome])
		p.reason = "preferência restaurada"
	return true
