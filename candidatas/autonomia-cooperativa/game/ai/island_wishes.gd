extends RefCounted
## Only compares candidates scored in this decision. Never creates a route or a request.
const Contract := preload("res://ai/island_suggestion_contract.gd")
const Memory := preload("res://world/companion_memory.gd")
const Actor := preload("res://world/island_actor.gd")
const MARGIN := 0.024
const MEMORY_MARGIN := 0.012
const REPLAY_MARGIN := 0.010
const SHORT_TRIP := 3.5
var life: Node
var considered := {}
var revision := 0
# Optional, immediate read of an already available answer. No transport or waiting.
var adapter := Callable()

func _init(runtime: Node) -> void:
	life = runtime

func ready_for_choice(actor: Actor) -> bool:
	return actor.available() and actor.brain.fatigue < 0.50 and not actor.partnered \
			and actor.state == &"idle" and actor.activity.is_empty() and not actor.exploring \
			and not life.discoveries.guide and not life.discoveries.busy()

func choose(actor: Actor, context: Dictionary, experience: Dictionary) -> Dictionary:
	var base: String = experience.final
	var result := {"id": base, "reason": "nativa", "gap": 0.0}
	if base in ["", "company", "rest"] or context.rest_required or not ready_for_choice(actor) \
			or experience.reason in ["experiência_próxima", "mesma_escolha_nativa"] \
			or actor.brain.curiosity < 0.55 or (actor.company >= 0.85 and context.visits.has("company")):
		return result
	var scores := actor.brain.scorer.factors
	var key := String(actor.actor_id)
	var personality = life.personalities[actor.actor_id]
	var best: float = scores[base].total
	var near: Array[String] = []
	var remembered := observation(key)
	for id: String in scores:
		if id in ["company", "rest"] or best_gap(scores, base, id) >= MARGIN:
			continue
		var travel: float = context.visits.get(id, {}).get("travel", INF)
		if id == "explore":
			travel = life.route_duration(actor, actor.route_to(context.choices[id]))
		if actor.brain.fatigue + (travel + 0.8) * actor.brain.WALK_FATIGUE >= 0.67:
			continue
		near.append(id)
		# Real preference, curiosity and novelty decay after a satisfying activity.
		var bias := 0.0
		if key == "princess" and id in ["flowers", "puddle", "ball"]:
			bias = personality.company
		elif key == "pet" and travel <= SHORT_TRIP:
			bias = personality.ring * (1.0 if id == "ring" else 0.75)
		var bonus := minf(MARGIN, bias * actor.brain.curiosity * float(scores[id].novelty))
		var value := float(scores[id].total) + bonus
		if value > best:
			best = value
			result.id = id
			result.reason = "preferência" if id != base else "nativa"
	# One factual observation can settle a narrower tie. Never stack bonuses.
	if remembered > 0 and result.id == base and base != "explore" and "explore" in near \
			and best_gap(scores, base, "explore") < MEMORY_MARGIN:
		result.id = "explore"
		result.reason = "observação"
		considered[key] = remembered
		result.seq = remembered
	elif adapter.is_valid() and base in near and near.size() > 1:
		var tied := near.filter(func(id): return best_gap(scores, base, id) < REPLAY_MARGIN)
		if result.id in tied and tied.size() > 1:
			var answer := suggest(actor, tied, result.id, context)
			result.suggestion = answer.reason
			if answer.value != result.id:
				result.id = answer.value
				result.reason = "sugestão"
	result.gap = best_gap(scores, base, result.id)
	return result

func best_gap(scores: Dictionary, base: String, id: String) -> float:
	return float(scores[base].total) - float(scores[id].total)

func observation(key: String) -> int:
	var history: Array = life.memories.history[key]
	if not history.is_empty():
		var entry: Dictionary = history.back()
		if entry.fact == Memory.OBSERVED and entry.seq > considered.get(key, 0) \
				and life.active_seconds >= life.memories.ready_at.get(int(entry.seq), Memory.DELAY):
			return int(entry.seq)
	return 0

func binding(actor: Actor, eligible: Array) -> Dictionary:
	var session: String = life.experiences.run_id
	var key := String(actor.actor_id)
	return {"session": session, "actor": key, "revision": [revision, life.request_serial,
			life.result_serial, actor.position, actor.company, actor.brain.fatigue, actor.brain.curiosity],
			"ticket": "%s/%s/%d" % [session, key, revision], "eligible": eligible,
			"blocked": not ready_for_choice(actor)}

func suggest(actor: Actor, eligible: Array, fallback: String, context: Dictionary) -> Dictionary:
	revision += 1
	var sent := binding(actor, eligible)
	sent.sent_ms = Time.get_ticks_msec()
	var raw: Variant = adapter.call(sent.duplicate(true))
	var current := binding(actor, eligible.duplicate())
	for id: String in eligible:
		if id == "explore":
			if actor.route_to(context.choices[id]).is_empty():
				current.eligible.erase(id)
		else:
			var offer: Dictionary = life.offer(id, actor, false)
			if offer.cause != "eligible" or offer.goal != context.choices[id]:
				current.eligible.erase(id)
	# "online" is the V1 contract's candidate-id schema, including offline fixtures.
	return Contract.resolve("online", raw if raw is String else "", sent, current,
			fallback, Time.get_ticks_msec())
