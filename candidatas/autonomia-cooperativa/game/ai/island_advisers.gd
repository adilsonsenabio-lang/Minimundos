extends RefCounted
## Each source receives only actor, opaque ticket and eligible options.
## No request is made from the decision itself. Idle time is never extended.
const Actor := preload("res://world/island_actor.gd")
const Contract := preload("res://ai/island_suggestion_contract.gd")
const Transport := preload("res://ai/island_transport.gd")
const ALLOWED := ["ball", "flowers", "ring", "puddle", "explore"]
const MARGIN := 0.024
var life: Node
var sources := {}
var pending := {}
var serial := 0
var reviewed := {}

func _init(runtime: Node) -> void:
	life = runtime
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "jogo":
		return
	var demo := OS.get_environment("MINIMUNDOS_ILHA_VIVA_SIMULAR")
	if demo in ["qwen", "groq", "ambos"]:
		enable_demo(demo)
		return
	for name: String in ["qwen", "groq"]:
		if OS.get_environment("MINIMUNDOS_ILHA_VIVA_" + name.to_upper()) == "1":
			var client := Transport.new()
			life.add_child(client)
			sources[name] = client.send.bind(name)

# Explicit offline demonstration. No access to actors, routes or memory in the
# simulated providers. They can only propose a field from the received set.
func enable_demo(mode: String) -> void:
	if mode in ["qwen", "ambos"]:
		sources["Qwen_sim"] = simulate.bind("destination", 0.12)
	if mode in ["groq", "ambos"]:
		sources["Groq_sim"] = simulate.bind("style", 0.24)

func simulate(packet: Dictionary, callback: Callable, field: String, delay: float) -> void:
	var options: Array = packet.eligible
	if options.is_empty() or not options[0].has(field):
		return
	for option: Dictionary in options:
		if option[field] != options[0][field]:
			var reply := {"version": 2, "ticket": packet.ticket}
			reply[field] = option[field]
			life.get_tree().create_timer(delay, false, true).timeout.connect(callback.bind(JSON.stringify(reply)), CONNECT_ONE_SHOT)
			return

func open_for_advice(actor: Actor) -> bool:
	return life.wishes.ready_for_choice(actor) and not life.foreground_owned() and not life.tap_pending \
			and not actor.blocked and actor.brain.curiosity >= 0.55 and life.active_seconds >= life.refusal_until \
			and not life.get_node("../MiranteVivo").watching and not life.current.petals.active()

func nearby(actor: Actor, context: Dictionary, scores: Dictionary, base: String) -> Array[String]:
	var ids: Array[String] = []
	if base not in ALLOWED or not scores.has(base) or (actor.company >= 0.85 and context.visits.has("company")):
		return ids
	for id: String in ALLOWED:
		if not scores.has(id) or absf(scores[base].total - scores[id].total) >= MARGIN:
			continue
		var travel: float = life.route_duration(actor, actor.route_to(context.choices[id]))
		if actor.brain.fatigue + (travel + 0.85) * Actor.Brain.WALK_FATIGUE < 0.67:
			ids.append(id)
	return ids

func binding(actor: Actor, context: Dictionary, ids: Array, ticket: String) -> Dictionary:
	var other: Actor = life.actors[1 if actor == life.actors[0] else 0]
	# Ignore idle sub-millimetre settling and passive company gain within
	# the same band. Recompute both scores and routes on consumption.
	var revision := [life.request_serial, life.result_serial, life.acacia_invites.offer_id,
			Actor.flat(actor.position), actor.brain.fatigue, actor.brain.curiosity, actor.company >= 0.85,
			other.activity, other.state, other.partnered, life.ball.position, life.ring.position,
			context.choices, context.view.get("key", ""), life.emotional_influence_enabled]
	return {"actor": String(actor.actor_id), "ticket": ticket, "session": life.experiences.run_id,
			"revision": revision, "eligible": ids, "blocked": not open_for_advice(actor)}

func preview(actor: Actor) -> void:
	if sources.is_empty() or actor.seed_interest.waiting:
		return
	var key := String(actor.actor_id)
	if not open_for_advice(actor):
		pending.erase(key)
		reviewed.erase(key)
		return
	if reviewed.has(key) or actor.remaining < 0.18 or actor.remaining > 1.75 or not actor.is_on_floor():
		return
	reviewed[key] = true
	var context: Dictionary = life.decision_context(actor)
	var scorer := Actor.Brain.Scorer.new(0)
	scorer.random.state = actor.brain.scorer.random.state
	var mood: Dictionary = life.emotional_adjustments(life.emotions[actor.actor_id].snapshot()) if life.emotional_influence_enabled else {}
	var choice := scorer.choose(context.snapshot, context.options, actor.brain.memory, context.weights, mood)
	if choice == null:
		return
	var ids := nearby(actor, context, scorer.factors, choice.id)
	if ids.size() < 2 or choice.id not in ids:
		return
	begin(binding(actor, context, actions(ids), ""), choice.id)

func actions(ids: Array[String]) -> Array:
	return ids.map(func(id): return {"action": id})

func cancel(key: String) -> void:
	pending.erase(key)
	reviewed.erase(key)

func begin(sent: Dictionary, base: String) -> void:
	var key: String = sent.actor
	serial += 1
	var ticket := "%s-%d" % [key, serial]
	sent.ticket = ticket
	sent.sent_ms = Time.get_ticks_msec()
	pending[key] = {"sent": sent, "seen": {}, "votes": {}, "base": base}
	for name: String in sources:
		var packet := {"version": 2, "ticket": ticket, "actor": key, "eligible": sent.eligible.duplicate(true)}
		sources[name].call(packet, receive.bind(key, ticket, name))

func receive(raw: String, key: String, ticket: String, source: String) -> String:
	if not pending.has(key) or pending[key].sent.ticket != ticket or not sources.has(source):
		return "encerrado"
	var slot: Dictionary = pending[key]
	if slot.seen.has(source):
		return "duplicado"
	slot.seen[source] = true
	if Time.get_ticks_msec() >= slot.sent.sent_ms + Contract.TTL_MS:
		return "expirado"
	var check := Contract.contribution(raw, slot.sent)
	if check.reason == "aceito":
		slot.votes[source] = check.fields
	else:
		slot.error = check.reason
	return check.reason

func collect(current: Dictionary, native: Dictionary) -> Dictionary:
	var key: String = current.actor
	var slot: Dictionary = pending.get(key, {})
	cancel(key)
	var fallback := {"choice": native, "origem": "nativa", "resultado": "sem_resposta"}
	if slot.is_empty():
		return fallback
	if Time.get_ticks_msec() >= slot.sent.sent_ms + Contract.TTL_MS:
		fallback.resultado = "expirado"
	elif current.blocked:
		fallback.resultado = "necessidade_ou_ocupação"
	elif current.session != slot.sent.session or current.revision != slot.sent.revision \
			or current.eligible != slot.sent.eligible or native not in current.eligible:
		fallback.resultado = "contexto_mudou"
	elif slot.votes.is_empty():
		fallback.resultado = slot.get("error", "sem_resposta")
	else:
		return Contract.combine(slot.votes, current.eligible, native)
	return fallback

func finish(actor: Actor, context: Dictionary, experience: Dictionary, wish: Dictionary) -> void:
	var key := String(actor.actor_id)
	reviewed.erase(key)
	wish.camada = "nativa"
	wish.origem = "nativa"
	if not pending.has(key):
		return
	var slot: Dictionary = pending[key]
	if slot.base != experience.final or wish.reason == "observação" \
			or experience.reason in ["experiência_próxima", "mesma_escolha_nativa"]:
		cancel(key)
		wish.consulta = {"resultado": "prioridade_nativa"}
		return
	var ids := nearby(actor, context, actor.brain.scorer.factors, experience.final)
	var answer := collect(binding(actor, context, actions(ids), slot.sent.ticket), {"action": wish.id})
	wish.consulta = answer
	wish.origem = answer.origem
	if answer.choice.action != wish.id:
		wish.reason = "sugestão"
		wish.id = answer.choice.action
		wish.gap = life.wishes.best_gap(actor.brain.scorer.factors, experience.final, wish.id)
