extends RefCounted

signal event_logged(event: Dictionary)

const Actor := preload("res://world/island_actor.gd")
const Ground := preload("res://world/island_ground.gd")
const ACTIVITY := "descoberta_compartilhada"
const WINDOW := 150.0
const COOLDOWN := 110.0
const MEETING := 10.0

var life: Node
var trips: RefCounted
var ui: CanvasLayer
var presentation: Node
# Session only. One recent arrival per actor, at most one offer per region per actor.
var recent := {}
var offered := {}
var next_offer := {}
var free_after := 0.0
var guide: Actor
var fact := {}
var phase := ""
var deadline := 0.0
var shared := 0
var offer_id := 0


func _init(runtime: Node) -> void:
	life = runtime
	trips = life.exploration
	ui = life.acacia_invites
	presentation = life.get_parent().get_node("MiranteVivo")


func remember(actor: Actor, outing: Dictionary) -> void:
	var id := actor.actor_id
	var point: Vector3 = outing.point
	var key := Ground.id(Ground.cell_at(point))
	if actor.activity_origin != "autonomous" or actor.activity != trips.ACTIVITY \
			or outing.phase != "parada" or not trips.supported(actor, point) \
			or not trips.catalog.has({"region": outing.region, "point": point}) \
			or recent.get(id, {}).get("passeio", 0) >= outing.serial:
		return
	var record := {"ponto": key, "point": point, "regiao": outing.region, "passeio": outing.serial,
		"origem": actor.activity_origin, "chegada": life.active_seconds, "limite": life.active_seconds + WINDOW}
	recent[id] = record
	log_event("descoberta", actor, record, {"apoio": actor.is_on_floor(), "limite": record.limite})


func busy() -> bool:
	return life.invite_picker.visible or not life.invite_dispatch.is_empty() or life.character_play.active() \
			or (life.observer != null and (not guide or life.observer == guide)) \
			or not life.player_requests.is_empty() or life.phase != &"livre" or life.p1_mirante_visible() \
			or (ui.open_now() and not ui.discovery_offer)


func try_offer(actor: Actor) -> bool:
	var id := actor.actor_id
	var now: float = life.active_seconds
	if not ui.can_present() or guide or not recent.has(id) or now < free_after or now < next_offer.get(id, 0.0) \
			or busy() or life.message_time > 0.0 or actor.partnered or actor.exploring \
			or actor.state != &"idle" or not actor.activity.is_empty() or not actor.available() \
			or not actor.is_on_floor() or not in_view(actor):
		return false
	var record: Dictionary = recent[id]
	var key := "%s/%s" % [id, record.regiao]
	if offered.has(key) or now + ui.WAIT + (ui.LEAD if id == &"pet" else 1.46) > record.limite:
		return false
	var plan := journey(actor, record.point)
	if plan.has("reason"):
		log_event("adiado", actor, record, {"motivo": plan.reason})
		return false
	offered[key] = true
	next_offer[id] = now + COOLDOWN
	guide = actor
	fact = record
	phase = "convite"
	ui.show_discovery(actor, fact.regiao)
	offer_id = ui.offer_id
	deadline = ui.until
	var pet := id == &"pet"
	if pet:
		presentation.show_exploration(actor, "")
	log_event("oferta", actor, fact, {"ate": deadline, "fadiga": actor.brain.fatigue,
		"expressao": "gesto" if pet else "fala", "fala": "" if pet else ui.question.text})
	return true


func journey(actor: Actor, point: Vector3) -> Dictionary:
	if actor.brain.fatigue > 0.36:
		return {"reason": "descanso"}
	if Actor.flat(actor.position).distance_to(point) < 2.0 or trips.occupied(actor, point):
		return {"reason": "destino_indisponivel"}
	var route: PackedVector3Array = trips.plan(actor, actor.position, point)
	if route.is_empty() and phase == "convite" and actor == guide:
		route = trips.detour_from(actor, point)
	if route.is_empty():
		return {"reason": "sem_rota"}
	var distance: float = trips.length(actor.position, route)
	var seconds := distance / actor.walk_speed()
	if actor.brain.fatigue + (seconds + 2.0) * Actor.Brain.WALK_FATIGUE * trips.WALK_EFFORT >= trips.STRONG_NEED:
		return {"reason": "descanso"}
	return {"route": route, "distance": distance}


func answer(choice: String, token: int) -> void:
	if phase != "convite" or token != offer_id:
		return
	if guide.actor_id == &"pet":
		presentation.end_exploration(guide)
	if life.active_seconds >= deadline or choice == "ignored":
		finish("expirou", false)
		return
	if choice != "accepted":
		finish("recusado" if choice == "declined" else choice, false)
		return
	if busy() or guide.partnered or not guide.available() or guide.state != &"idle" \
			or not guide.activity.is_empty() or not guide.is_on_floor():
		finish("indisponivel", false)
		return
	var plan := journey(guide, fact.point)
	if plan.has("reason"):
		finish(plan.reason, false)
		return
	phase = "ida"
	deadline = life.active_seconds + plan.distance / guide.walk_speed() + 4.0
	trips.outings[guide.actor_id] = {"guide": true, "phase": phase, "point": fact.point,
		"region": fact.regiao, "home": fact.point}
	guide.activity = ACTIVITY
	guide.activity_origin = "player"
	guide.exploring = true
	guide.brain.walk_effort = trips.WALK_EFFORT
	var path: Array = trips.route_points(plan.route)
	trips.walk(guide, plan.route)
	log_event("aceito", guide, fact, {"ida_m": plan.distance, "rota": path})


func advance(delta: float) -> void:
	if not guide:
		return
	if busy() or guide.partnered or not guide.available():
		cancel("descanso" if not guide.available() else "ocupado")
		return
	if life.active_seconds >= deadline:
		cancel("expirou" if phase == "convite" else ("sem_observacao" if phase == "encontro" else "prazo"))
		return
	if not trips.ground.heights.has(Ground.cell_at(fact.point)) or trips.occupied(guide, fact.point):
		cancel("destino_indisponivel")
		return
	if phase == "encontro":
		if not trips.supported(guide, fact.point):
			cancel("sem_apoio")
			return
		ui.action_button.visible = meeting_visible()


func arrived(actor: Actor) -> void:
	if actor != guide or phase != "ida":
		return
	if not trips.supported(actor, fact.point) or trips.occupied(actor, fact.point):
		cancel("destino_indisponivel")
		return
	phase = "encontro"
	trips.outings[actor.actor_id].phase = phase
	deadline = life.active_seconds + MEETING
	actor.wait_here()
	presentation.show_exploration(actor, "Voltei à encosta %s." % fact.regiao if actor.actor_id == &"princess" else "")
	ui.action_button.text = "Observar juntos"
	ui.actions.bind_button(ui.action_button, observe)
	log_event("reencontro", actor, fact, {"apoio": actor.is_on_floor(), "ate": deadline})


func in_view(actor: Actor) -> bool:
	var viewport := actor.get_viewport()
	var camera := viewport.get_camera_3d()
	var anchor := actor.global_position + Vector3.UP * actor.body.height * 0.5
	return camera != null and camera.is_position_in_frustum(anchor) \
			and viewport.get_visible_rect().grow(-12.0).has_point(camera.unproject_position(anchor))


func meeting_visible() -> bool:
	return in_view(guide) and life.hints.seen(String(guide.actor_id))


func observe() -> void:
	if phase != "encontro" or not ui.action_button.is_visible_in_tree() or life.active_seconds >= deadline \
			or busy() or guide.partnered or not guide.available() or not meeting_visible() \
			or not trips.supported(guide, fact.point) or trips.occupied(guide, fact.point):
		return
	life.memories.observed(String(guide.actor_id), fact, life.active_seconds)
	log_event("observacao", guide, fact, {"acao": ui.action_button.text, "em_quadro": true})
	trips.end(guide, "observou", true)


func hint() -> String:
	var name: String = life.ACTOR_NAMES[String(guide.actor_id)]
	var prompt := "Acompanhe %s até a encosta %s." % [name, fact.regiao]
	if phase == "encontro":
		prompt = "Observe com %s." % name if meeting_visible() else "Enquadre %s. Afaste a câmera com a roda." % name
	return prompt + "  Esc cancela."


func cancel(reason: String) -> void:
	if phase == "convite":
		ui.clear_offer(reason)
	elif guide:
		trips.interrupt(guide, reason)


func finish(reason: String, completed: bool) -> void:
	var notice := ""
	if completed:
		shared += 1
		notice = "Descoberta compartilhada com %s!" % life.ACTOR_NAMES[String(guide.actor_id)]
	elif reason in ["descanso", "needs_rest"]:
		notice = "%s precisa descansar." % life.ACTOR_NAMES[String(guide.actor_id)]
	elif reason in ["sem_rota", "rota_bloqueada"]:
		notice = "Caminho indisponível."
	elif reason in ["destino_indisponivel", "sem_apoio"]:
		notice = "O ponto de encontro ficou indisponível."
	elif reason == "prazo":
		notice = "O tempo de caminhada terminou."
	elif phase == "convite" and reason != "recusado":
		notice = "Convite expirado." if reason == "expirou" else "Guia indisponível agora."
	if not notice.is_empty():
		life.present_feedback({"target": guide.actor_id, "badge": ""}, notice)
	if phase == "encontro":
		ui.actions.reset()
		ui.action_button.hide()
		ui.action_button.offset_left = -106
		ui.action_button.offset_right = 106
		ui.action_button.offset_top = -100
		ui.action_button.offset_bottom = -54
	log_event("compartilhada" if completed else "encerrada", guide, fact, {"motivo": reason})
	guide = null
	fact = {}
	phase = ""
	free_after = life.active_seconds + 12.0


func log_event(kind: String, actor: Actor, record: Dictionary, details: Dictionary) -> void:
	var entry := {"evento": kind, "segundo": life.active_seconds, "ator": actor.actor_id,
		"ponto": record.ponto, "regiao": record.regiao, "origem": record.origem, "passeio": record.passeio,
		"chegada": record.chegada, "destino": trips.coordinates(record.point), "posicao": trips.coordinates(actor.position)}
	entry.merge(details)
	print("DESCOBERTA ", JSON.stringify(entry))
	event_logged.emit(entry)
