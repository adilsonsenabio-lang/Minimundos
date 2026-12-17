extends RefCounted
## One instance per actor. The meadow announces physical events only.
const Snapshot := preload("res://ai/world_snapshot.gd")
const WINDOW := 0.65
const MEMORY_LIMIT := 4

var meadow: Node3D
var number := 0
var origin := Vector3.ZERO
var wind := Vector3.ZERO
var waiting := false
var left := 0.0
var goals := {}
var decision := {}
var history: Array[Dictionary] = []
var watching := false
var observed := 0.0

func sees(actor: CharacterBody3D, point: Vector3) -> bool:
	if not point.is_finite() or not actor.is_on_floor() or not actor.is_visible_in_tree():
		return false
	var eye: Vector3 = actor.global_position + Vector3.UP * actor.body.height * 0.85
	if eye.distance_to(point) > Snapshot.SIGHT:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, point, 0xffffffff, [actor.get_rid()])
	return actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func available_now(actor: CharacterBody3D) -> bool:
	var life: Node = actor.life
	return actor.state == &"idle" and actor.activity.is_empty() and not actor.partnered \
			and not actor.blocked and not actor.exploring and not life.foreground_owned() \
			and not life.discoveries.busy() and not life.discoveries.guide and not life.current.petals.active() \
			and not life.p1_mirante_visible() and life.active_seconds >= life.refusal_until

func notice(id: int, point: Vector3, drift: Vector3, actor: CharacterBody3D, source: Node3D) -> void:
	if not sees(actor, point) or not available_now(actor):
		return
	meadow = source
	number = id
	origin = point
	wind = drift
	var bridge = actor.life.advisers
	bridge.cancel(actor.actor_id)
	waiting = true
	left = WINDOW
	var context := assess(actor)
	if not context.blocked and not bridge.sources.is_empty():
		bridge.begin(context, "seeds")

func recent(actor: CharacterBody3D, field: String, value: String) -> float:
	for entry in history:
		if entry[field] == value:
			return clampf(1.0 - (actor.life.active_seconds - entry.at) / 75.0, 0.0, 1.0)
	return 0.0

func assess(actor: CharacterBody3D) -> Dictionary:
	var life: Node = actor.life
	var traits = life.personalities[actor.actor_id]
	var fatigue: float = actor.brain.fatigue
	var curiosity: float = actor.brain.curiosity
	var social: bool = actor.company >= 0.85 and life.offer("company", actor, false).cause == "eligible"
	var here: Vector3 = actor.flat(actor.position)
	var center: Vector3 = actor.flat(origin)
	var interest := curiosity - fatigue * 0.55 - here.distance_to(center) * 0.055
	var revision := [number, life.request_serial, life.result_serial, life.acacia_invites.offer_id,
			here, fatigue, curiosity, social, history.size()]
	var context := {"actor": String(actor.actor_id), "session": life.experiences.run_id,
			"revision": revision, "eligible": [], "blocked": true, "interest": interest}
	goals = {"aqui": here}
	if fatigue >= 0.50 or social or interest < 0.30:
		context.eligible.append({"action": "rest" if fatigue >= 0.50 else "ignorar",
				"destination": "aqui", "style": "natural"})
		return context
	# Approach the projected flight from the near side or either flank.
	var ahead := center + wind * 1.65
	var side := wind.normalized().cross(Vector3.UP)
	var candidates := {"perto": ahead + (here - ahead).normalized() * 0.78,
			"esquerda": ahead + side * 0.88, "direita": ahead - side * 0.88}
	var scores := {"aqui": traits.company * 5.0 + fatigue * 0.4 - 0.30 * recent(actor, "destination", "aqui")}
	for key: String in candidates:
		var goal: Vector3 = candidates[key]
		if here.distance_to(goal) < 0.50 or not actor.dry(goal, actor.body.radius):
			continue
		var route: PackedVector3Array = actor.route_to(goal)
		var travel: float = life.route_duration(actor, route)
		if travel > 2.55 or fatigue + (travel + 1.0) * actor.brain.WALK_FATIGUE >= 0.67:
			continue
		goals[key] = goal
		scores[key] = interest * 0.29 + traits.ring * 6.0 - travel * 0.105 - 0.30 * recent(actor, "destination", key)
	var ranked := scores.keys()
	ranked.sort_custom(func(a, b): return scores[a] > scores[b])
	var styles := ["contemplar", "investigar"]
	if traits.ring - 0.045 * recent(actor, "style", "investigar") > traits.company - 0.045 * recent(actor, "style", "contemplar"):
		styles.reverse()
	for key: String in ranked:
		if scores[ranked[0]] - scores[key] > 0.32:
			continue
		for style: String in styles:
			context.eligible.append({"action": "observar" if key == "aqui" else "seguir",
					"destination": key, "style": style})
	context.blocked = false
	return context

func advance(actor: CharacterBody3D, delta: float) -> void:
	if waiting:
		left -= delta
		if not available_now(actor) or not sees(actor, meadow.airborne(number)):
			waiting = false
			actor.life.advisers.cancel(actor.actor_id)
		elif left <= 0 or actor.remaining <= delta or actor.brain.fatigue >= 0.50:
			waiting = false
			choose(actor)
	if actor.activity != "seeds":
		return
	var focus: Vector3 = meadow.airborne(number)
	if actor.brain.fatigue >= 0.67 or not sees(actor, focus) or not actor.can_react():
		end(actor, false)
	elif watching:
		actor.reaction.focus = focus
		var heading: Vector3 = actor.flat(focus - actor.position)
		if absf(angle_difference(actor.visual.rotation.y, atan2(heading.x, heading.z))) < 0.40:
			observed += delta
		if actor.remaining <= delta:
			end(actor, observed >= 0.40)

func choose(actor: CharacterBody3D) -> void:
	var context := assess(actor)
	var native: Dictionary = context.eligible[0]
	var answer: Dictionary = actor.life.advisers.collect(context, native)
	var option: Dictionary = answer.choice
	var goal: Vector3 = goals[option.destination]
	decision = {"action": option.action, "destino": option.destination, "goal": goal, "burst": number,
			"status": option.style, "native": native, "interest": context.interest,
			"wish": {"camada": "nativa", "origem": answer.origem, "consulta": answer}}
	actor.life.last_autonomous_decisions[actor.actor_id] = decision
	match option.action:
		"rest":
			actor.start_individual("rest", goal, 4.0 + actor.brain.fatigue * 10.0, "autonomous")
		"observar", "seguir":
			actor.reaction.clear()
			if option.action == "observar":
				actor.activity_origin = "autonomous"
				actor.activity = "seeds"
				arrive(actor)
			else:
				actor.start_individual("seeds", goal, 0.0, "autonomous")

func arrive(actor: CharacterBody3D) -> void:
	var focus: Vector3 = meadow.airborne(number)
	if not sees(actor, focus) or actor.flat(actor.position).distance_to(decision.goal) > 0.10 or not actor.can_react():
		end(actor, false)
		return
	watching = true
	observed = 0.0
	actor.state = &"idle"
	actor.visual.play(&"idle")
	actor.look_back(decision.status, focus)
	actor.remaining += 0.20
	actor.reaction.duration = actor.remaining

func end(actor: CharacterBody3D, success: bool) -> void:
	if success:
		history.push_front({"burst": number, "destination": decision.destino, "style": decision.status,
				"at": actor.life.active_seconds})
		if history.size() > MEMORY_LIMIT:
			history.pop_back()
	actor.finish_individual("completed" if success else "cancelled", "observed" if success else "interrupted")
	actor.state = &"idle"
	actor.remaining = actor.RETRY_DELAY
	actor.visual.play(&"idle")
