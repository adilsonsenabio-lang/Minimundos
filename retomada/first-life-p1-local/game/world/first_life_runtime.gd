extends "res://pilot/multi_persistent/multi_persistent.gd"

signal interaction_finished(event: Dictionary)
signal request_decided(event: Dictionary)
signal ball_contact(actor: StringName, point: Vector3)

const IslandActor := preload("res://world/island_actor.gd")
const TEST_ROOT := "MINIMUNDOS_FIRST_LIFE_TEST_ROOT"
const WORLD_PROFILE := "user://minilife_first_life_v1"
const TITLES := {"company": "Companhia", "ring": "Argola", "flowers": "Flores", "explore": "Exploração",
		"rest": "Descanso", "ball": "Bola", "puddle": "Poça"}
const ENVIRONMENT := ["ball", "puddle"]
const BALL_RADIUS := 0.40
const BALL_LIMIT := 5.35
const ENVIRONMENT_PAUSE := 7.0

const ACTOR_NAMES := {"princess": "Acácia", "pet": "Favo"}
const REFUSAL_TEXT := {
	"resting": "Está descansando", "needs_rest": "Precisa descansar",
	"partner_rest": "O outro precisa descansar", "trip_needs_rest": "Está longe para quem está cansado",
	"busy": "Está em outra atividade", "partner_busy": "O outro está em outra atividade",
	"shared_busy": "Já tem uma atividade em andamento", "already_doing": "Já está nessa atividade",
	"activity_cooldown": "Daqui a pouco", "visitor_cooldown": "Dando um tempinho",
	"out_of_reach": "Fora de alcance", "no_safe_path": "Caminho bloqueado", "trip_too_long": "O caminho ficou longo",
	"rest_not_needed": "Ainda tem energia", "exploration_interest": "Prefere ficar por aqui",
	"company_interest": "Prefere ficar só", "partner_interest": "O outro prefere explorar",
	"object_interest": "Prefere brincar de outra coisa",
}

@onready var stops := get_node("../FirstLife/Approaches")
@onready var ball: CharacterBody3D = $"../FirstLife/Ball"
@onready var ball_visual: Node3D = $"../FirstLife/Ball/Visual"
@onready var puddle: Node3D = $"../FirstLife/Puddle"
@onready var puddle_pick: Area3D = $"../FirstLife/Puddle/Pick"
@onready var request_label: Label = $Status/Request
@onready var request_badge := $Status/RequestBadge
var request_serial := 0
var feedback_request := 0
var player_requests: Dictionary = {}
var company_retry_at := -1.0
var flower_revisit_after: Dictionary = {}
var result_serial := 0
var message_time := 0.0
var environment_retry: Dictionary = {}
var ball_motion := Vector3.ZERO

func _init() -> void:
	folder = ""

func _ready() -> void:
	if OS.has_environment(TEST_ROOT):
		if not isolated_profile():
			push_error("First Life: perfil sintético inválido.")
			get_tree().quit(2)
			return
		folder = WORLD_PROFILE
	super()
	proxy.collision_layer = 2
	proxy.collision_mask = 11
	ring_query.collision_mask = 11
	if not folder.is_empty():
		print("First Life: ", get_parent().scene_file_path, " · princess / pet · perfil sintético")

func profile_admitted() -> bool:
	# The regular entry has an in-memory session. Only the isolated run opens V1 files.
	return folder.is_empty() or isolated_profile()

func isolated_profile() -> bool:
	var fixture := OS.get_environment(TEST_ROOT).replace("\\", "/").trim_suffix("/")
	var temp := OS.get_environment("TEMP").replace("\\", "/").trim_suffix("/")
	var user_temp := OS.get_environment("USERPROFILE").replace("\\", "/").path_join("AppData/Local/Temp")
	var prefix := "MiniMundos-FirstLife-P0-"
	var suffix := fixture.get_file().trim_prefix(prefix)
	if not temp.is_absolute_path() or temp != user_temp or fixture.simplify_path() != fixture \
			or fixture.get_base_dir() != temp or not fixture.get_file().begins_with(prefix) \
			or suffix.length() != 32 or not suffix.is_valid_hex_number(false):
		return false
	var roaming := fixture.path_join("roaming")
	var local := fixture.path_join("local")
	var userdata := roaming.path_join("Godot/app_userdata/MiniMundos")
	if OS.get_environment("APPDATA").replace("\\", "/") != roaming \
			or OS.get_environment("LOCALAPPDATA").replace("\\", "/") != local \
			or OS.get_user_data_dir().replace("\\", "/") != userdata \
			or not DirAccess.dir_exists_absolute(roaming) or not DirAccess.dir_exists_absolute(local):
		return false
	for leaf: String in [local, userdata.path_join(WORLD_PROFILE.get_file())]:
		var path := leaf
		while path.length() > 3:
			var parent := DirAccess.open(path.get_base_dir())
			if parent and parent.is_link(path.get_file()):
				return false
			path = path.get_base_dir()
	return true

func _physics_process(delta: float) -> void:
	if not session:
		return
	message_time -= delta
	request_label.visible = message_time > 0.0
	if message_time > 0.0:
		request_badge.place_badge()
	else:
		request_badge.hide()
	super(delta)
	roll_ball(delta)
	$Feedback.hide()

# The inherited state machines execute and record outcomes. Only decide() admits autonomous work.
func select_initiator() -> Actor:
	return null

func choose_environment() -> void:
	pass

func decide(actor: IslandActor) -> void:
	var local_rest := IslandActor.flat(actor.position)
	var rest_goal: Vector3 = stops.get_node("Rest").position
	if actor.position.distance_to(rest_goal) > 2.5 or actor.route_to(rest_goal).is_empty():
		rest_goal = local_rest
	var choices := {"rest": rest_goal}
	var need := {"rest": actor.brain.fatigue, "explore": actor.brain.curiosity}
	var affinity := {"rest": 0.5, "explore": 0.5}
	var weights := {}
	for i in 5:
		var theta := actor.rng.randf_range(-PI, PI)
		var radius := sqrt(actor.rng.randf()) * IslandActor.WALK_RADIUS
		var point := Vector3(cos(theta), 0.0, sin(theta)) * radius
		var goal := local_rest.move_toward(point, 3.4)
		if goal.distance_to(local_rest) > 0.8 and not actor.route_to(goal).is_empty():
			choices["explore"] = goal
			break
	var visits := {}
	for id: String in ["company", "ring", "flowers", "ball", "puddle"]:
		var candidate := offer(id, actor, false)
		if candidate.cause == "eligible":
			choices[id] = candidate.goal
			visits[id] = candidate
	var personality := personalities[actor.actor_id]
	need.merge({"company": actor.company, "ring": actor.brain.curiosity, "flowers": actor.brain.curiosity})
	affinity.merge({"company": 0.5 + personality.company, "ring": 0.5 + personality.ring, "flowers": 0.5})
	weights.merge({"company": session.duo.profiles[actor.actor_id].weight, "ring": interests[actor.actor_id].weight,
			"flowers": flower_interests[actor.actor_id].weight})
	for id: String in ENVIRONMENT:
		need[id] = actor.brain.curiosity
		affinity[id] = environment_affinity(id, actor)
	var here := Vector2(local_rest.x, local_rest.z)
	var places := {}
	var options: Array[Actor.Brain.Action] = []
	for id: String in choices:
		var point: Vector3 = choices[id]
		places[id] = Vector2(point.x, point.z)
		options.append(Actor.Brain.Action.new(id, id, 4.0 + 10.0 * actor.brain.fatigue if id == "rest" else 0.0))
	var snapshot := Actor.Brain.Snapshot.new(here, false, places, {}, need, affinity)
	var choice := actor.brain.scorer.choose(snapshot, options, actor.brain.memory, weights)
	if choice == null:
		actor.remaining = IslandActor.RETRY_DELAY
	elif visits.has(choice.id):
		start_interaction(choice.id, actor, visits[choice.id].goal, false)
	else:
		actor.start_individual(choice.id, choices[choice.id], choice.duration, "autonomous")

func offer(id: String, actor: IslandActor, player: bool) -> Dictionary:
	if actor.state == &"rest" or actor.activity == "rest":
		return {"cause": "resting"}
	if actor.partnered or (phase == &"convite" and actor in [inviter, partner]):
		return {"cause": "busy", "activity": shared_activity()}
	if actor.activity == id:
		return {"cause": "already_doing", "activity": id}
	if actor.activity in ENVIRONMENT:
		return {"cause": "busy", "activity": actor.activity}
	if id == "rest":
		var pad: Vector3 = stops.get_node("Rest").position
		if actor.brain.fatigue < 0.27:
			return {"cause": "rest_not_needed", "score": actor.brain.fatigue}
		return offer_route(actor, pad, actor.brain.fatigue)
	if not actor.available():
		return {"cause": "needs_rest"}
	if id in ENVIRONMENT:
		return offer_environment(id, actor, player)
	if id == "explore":
		var marker: Vector3 = stops.get_node("Lookout").position
		if actor.brain.curiosity < 0.25:
			return {"cause": "exploration_interest", "score": actor.brain.curiosity}
		return offer_route(actor, marker.limit_length(IslandActor.WALK_RADIUS - 0.1), actor.brain.curiosity)
	if observer or phase != &"livre":
		return {"cause": "shared_busy", "activity": shared_activity()}
	if id == "company":
		return offer_company(actor, player)
	return offer_visit(id, actor, player)

func offer_route(actor: IslandActor, point: Vector3, score: float) -> Dictionary:
	if actor.route_to(point).is_empty():
		return {"cause": "no_safe_path"}
	return {"cause": "eligible", "goal": point, "score": score}

func offer_company(actor: IslandActor, player: bool) -> Dictionary:
	var other: IslandActor = actors[1] if actor == actors[0] else actors[0]
	var cooldown_left := company_wait(player)
	if cooldown_left > 0.0:
		return {"cause": "activity_cooldown", "seconds_left": cooldown_left}
	if not nearby():
		return {"cause": "out_of_reach"}
	if not other.available() or other.activity == "rest":
		return {"cause": "partner_rest", "partner": other.actor_id}
	if other.partnered or other.activity in ENVIRONMENT:
		return {"cause": "partner_busy", "partner": other.actor_id}
	if other.company < 0.22:
		return {"cause": "partner_interest", "partner": other.actor_id, "score": other.company}
	var score := company_score(actor)
	var threshold := 0.50 if player else 0.72
	if score < threshold:
		return {"cause": "company_interest", "score": score, "threshold": threshold}
	var slots := company_slots(actor, other)
	if actor.lane_clear(actor.position, slots[0]) and other.lane_clear(other.position, slots[1]):
		return {"cause": "eligible", "goal": slots[0], "score": score, "threshold": threshold}
	return {"cause": "no_safe_path"}

func invitation_on_cooldown(player: bool) -> bool:
	return company_wait(player) > 0.0

func company_wait(player: bool) -> float:
	if player and company_retry_at >= 0.0:
		return minf(cooldown, maxf(0.0, company_retry_at - active_seconds))
	return cooldown

func offer_visit(id: String, actor: IslandActor, player: bool) -> Dictionary:
	var is_ring := id == "ring"
	var cooldown_left := ring_cooldown if is_ring else flower_cooldown
	if cooldown_left > 0.0:
		return {"cause": "activity_cooldown", "seconds_left": cooldown_left}
	var actor_wait: float = actor_cooldowns.get(actor.actor_id, 0.0)
	if player and not is_ring:
		# Reserve again only after this visitor's own flower interval.
		actor_wait = maxf(0.0, float(flower_revisit_after.get(actor.actor_id, 0.0)) - active_seconds)
	if actor_wait > 0.0:
		return {"cause": "visitor_cooldown", "seconds_left": actor_wait}
	var object := ring if is_ring else flowers
	var radius := OUTER_RADIUS if is_ring else FLOWERS_RADIUS
	var offset := IslandActor.flat(actor.position - object.position)
	var distance := offset.length()
	if distance <= radius or distance > SIGHT:
		return {"cause": "out_of_reach", "distance": distance}
	var score := ring_score(actor, distance, false) if is_ring else flower_score(actor, distance, false)
	var threshold := 0.18 if player else 0.30
	if score < threshold:
		return {"cause": "object_interest", "score": score, "threshold": threshold}
	var direction := offset.normalized()
	var shortest := INF
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var goal := IslandActor.flat(object.position) + direction.rotated(Vector3.UP, angle) * (radius + actor.body.radius + 0.30)
		var travel := route_duration(actor, actor.route_to(goal))
		shortest = minf(travel, shortest)
		if travel + 0.5 < TRAVEL_TIMEOUT and actor.brain.fatigue + travel * 0.055 < 0.67:
			return {"cause": "eligible", "goal": goal, "score": score, "travel": travel}
	if is_inf(shortest):
		return {"cause": "no_safe_path"}
	if shortest + 0.5 >= TRAVEL_TIMEOUT:
		return {"cause": "trip_too_long", "travel": shortest}
	return {"cause": "trip_needs_rest", "travel": shortest}

func shared_activity() -> String:
	if observer:
		return "flowers" if visiting_flowers else "ring"
	return "company" if phase != &"livre" else ""

func route_duration(actor: IslandActor, route: PackedVector3Array) -> float:
	if route.is_empty():
		return INF
	var previous := IslandActor.flat(actor.position)
	var distance := 0.0
	for point in route:
		distance += point.distance_to(previous)
		previous = point
	return distance / actor.walk_speed()

func environment_affinity(id: String, actor: IslandActor) -> float:
	var personality := personalities[actor.actor_id]
	return 0.60 + 10.0 * (personality.ring if id == "ball" else personality.company)

func offer_environment(id: String, actor: IslandActor, player: bool) -> Dictionary:
	if environment_retry.get(id, 0.0) > active_seconds or (id == "ball" and not ball_motion.is_zero_approx()):
		return {"cause": "activity_cooldown"}
	for visitor: IslandActor in actors:
		if visitor.activity == id:
			return {"cause": "shared_busy", "activity": id}
	var center := IslandActor.flat(ball.position if id == "ball" else puddle.position)
	var offset := IslandActor.flat(actor.position) - center
	var distance := offset.length()
	var radius := BALL_RADIUS if id == "ball" else IslandActor.PUDDLE_RADIUS
	if distance > Actor.Brain.Snapshot.SIGHT or distance < radius:
		return {"cause": "out_of_reach", "distance": distance}
	var score := actor.brain.curiosity * 0.72 + environment_affinity(id, actor) * 0.28 - distance * 0.035
	var threshold := 0.35 if player else 0.46
	if score < threshold:
		return {"cause": "object_interest", "score": score, "threshold": threshold}
	var shortest := INF
	var clearance := radius + actor.body.radius + 0.17
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var goal := center + offset.normalized().rotated(Vector3.UP, angle) * clearance
		var travel := route_duration(actor, actor.route_to(goal))
		shortest = minf(travel, shortest)
		if travel + 0.8 < TRAVEL_TIMEOUT and actor.brain.fatigue + (travel + 0.8) * 0.055 < 0.67:
			return {"cause": "eligible", "goal": goal, "score": score, "travel": travel}
	if is_inf(shortest):
		return {"cause": "no_safe_path"}
	if shortest + 0.8 >= TRAVEL_TIMEOUT:
		return {"cause": "trip_too_long", "travel": shortest}
	return {"cause": "trip_needs_rest", "travel": shortest}

func update_environment(actor: IslandActor, delta: float) -> void:
	actor.interaction_time -= delta
	if not actor.available():
		actor.end_environment("cancelled", "pausa para descansar")
		return
	if actor.state == &"observe":
		var distance := IslandActor.flat(actor.position - puddle.position).length()
		if not actor.dry(actor.position, actor.body.radius) or distance > IslandActor.PUDDLE_RADIUS + actor.body.radius + 0.30:
			actor.end_environment("cancelled", "blocked")
			return
		actor.face(puddle, delta)
		if actor.interaction_time <= 0.0:
			actor.end_environment("completed", "observed_dry_bank")
		return
	actor.face(ball, delta)
	var direction := IslandActor.flat(ball.position - actor.position).normalized()
	var speed := actor.walk_speed()
	var step := direction * speed * delta
	if actor.interaction_time <= 0.0 or not actor.dry_lane(actor.position, actor.position + step, actor.body.radius):
		actor.end_environment("cancelled", "blocked")
		return
	var contact := actor.move_and_collide(step, false, 0.001)
	if not contact:
		return
	if contact.get_collider() != ball:
		actor.end_environment("cancelled", "blocked")
		return
	var normal := IslandActor.flat(contact.get_normal()).normalized()
	var push := -normal * minf(1.65, speed * maxf(0.0, -direction.dot(normal)) * 1.6)
	if push.length() <= 0.05 or not ball_step_safe(push * delta):
		actor.end_environment("cancelled", "blocked")
		return
	ball_motion = push
	ball_contact.emit(actor.actor_id, contact.get_position())
	roll_ball(delta)
	actor.end_environment("completed", "ball_contact")

func ball_step_safe(step: Vector3) -> bool:
	var guide: IslandActor = actors[0]
	return IslandActor.flat(ball.position + step).length() <= BALL_LIMIT \
			and guide.dry_lane(ball.position, ball.position + step, BALL_RADIUS) \
			and not ball.test_move(ball.global_transform, step, null, 0.001, true)

func roll_ball(delta: float) -> void:
	if ball_motion.is_zero_approx():
		return
	var step := ball_motion * delta
	if not ball_step_safe(step):
		ball_motion = Vector3.ZERO
		return
	ball.position += step
	ball_visual.rotate(Vector3.UP.cross(step).normalized(), step.length() / BALL_RADIUS)
	ball_motion = ball_motion.move_toward(Vector3.ZERO, 1.65 * delta)

func company_slots(actor: IslandActor, other: IslandActor) -> PackedVector3Array:
	var center := IslandActor.flat((actor.position + other.position) * 0.5).limit_length(4.1)
	var side := IslandActor.flat(actor.position - other.position).normalized() * 0.78
	return [center + side, center - side]

func start_interaction(id: String, actor: IslandActor, goal: Vector3, player: bool) -> void:
	if id in ["explore", "rest"] or id in ENVIRONMENT:
		actor.start_individual(id, goal, 4.0 + 10.0 * actor.brain.fatigue, "player" if player else "autonomous")
		return
	if id == "company":
		invite(actor, player)
		return
	actor.finish_individual("cancelled", "other_context")
	if id == "ring":
		start_ring_visit(Visit.new(actor, goal, 0.0), player)
	else:
		start_flowers(Visit.new(actor, goal, 0.0), "pedido do jogador" if player else "curiosidade / distância")

func begin_approach() -> void:
	var points := company_slots(inviter, partner)
	if not inviter.lane_clear(inviter.position, points[0]) or not partner.lane_clear(partner.position, points[1]):
		finish("recusa", "sem caminho seguro")
		return
	for actor: IslandActor in [inviter, partner]:
		actor.finish_individual("cancelled", "other_context")
		actor.partnered = true
	inviter.walk_to(points[0])
	partner.walk_to(points[1])
	record("aceite", str(partner.actor_id))
	result = "aceito"
	phase = &"aproximação"
	deadline = travel_timeout
	var ticket: Dictionary = player_requests.get(request_key("company", inviter), {})
	if not ticket.is_empty():
		announce_accepted(ticket)

func lanes_clear(ring_motion: Vector3, actor_motion: Vector3) -> bool:
	return observer.dry_lane(ring.position, ring.position + ring_motion, OUTER_RADIUS + SWEEP_MARGIN) \
			and observer.dry_lane(observer.position, observer.position + actor_motion, observer.body.radius) \
			and super(ring_motion, actor_motion)

func pick_actor() -> void:
	var camera := get_viewport().get_camera_3d()
	var start := camera.project_ray_origin(tap_position)
	var ray := PhysicsRayQueryParameters3D.create(start, start + camera.project_ray_normal(tap_position) * camera.far)
	ray.collide_with_areas = true
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	var protection: StaticBody3D = get_node("../FirstLife/Protection")
	if hit.get("collider") == protection:
		var shape := protection.shape_owner_get_owner(protection.shape_find_owner(hit.shape)) as CollisionShape3D
		if shape and String(shape.name).begins_with("Rim"):
			# The invisible walking guard can cover the visible deck from this camera angle.
			ray.exclude = [protection.get_rid()]
			hit = space.intersect_ray(ray)
	tap_collider(hit.get("collider"))

func tap_collider(collider: Object) -> void:
	var hit := String(collider.name) if collider is Node else ""
	if collider is IslandActor:
		request("company", collider, hit)
	elif collider == ring or collider == $Ring/Pick:
		request("ring", null, hit)
	elif collider == flowers:
		request("flowers", null, hit)
	elif collider == ball:
		request("ball", null, hit)
	elif collider == puddle_pick:
		request("puddle", null, hit)
	elif collider == $RestPick:
		request("rest", null, hit)
	elif collider == $ExplorePick:
		request("explore", null, hit)
	else:
		request_serial += 1
		request_decided.emit({"request_id": request_serial, "decision": "ignored", "target": "",
				"hit_node": hit, "source": "raycast", "cause": "no_hit" if hit.is_empty() else "non_interactive_hit"})

func request(id: String, selected: IslandActor = null, hit_node := "") -> bool:
	if not TITLES.has(id):
		return false
	request_serial += 1
	var ticket := {"request_id": request_serial, "id": id, "hit_node": hit_node,
			"target": String(selected.actor_id) if selected else id,
			"source": "api" if hit_node.is_empty() else "raycast"}
	var candidates: Array[Dictionary] = []
	var best := {}
	var chosen: IslandActor
	for actor: IslandActor in actors:
		if selected and actor != selected:
			continue
		var candidate := offer(id, actor, true)
		var details := candidate.duplicate()
		details.erase("goal")
		details.merge({"actor": actor.actor_id, "state": actor.state, "current_activity": actor.activity,
				"available": candidate.cause == "eligible", "fatigue": actor.brain.fatigue,
				"company": actor.company, "curiosity": actor.brain.curiosity})
		candidates.append(details)
		if candidate.cause == "eligible" and (best.is_empty() or candidate.score > best.score):
			best = candidate
			chosen = actor
	ticket["candidates"] = candidates
	feedback_request = request_serial
	if not chosen:
		var refusal := visible_refusal(candidates)
		ticket.merge({"decision": "refused", "cause": refusal.cause, "actor": refusal.actor,
				"badge": badge_for(refusal.cause)})
		request_decided.emit(ticket)
		var detail: String = REFUSAL_TEXT.get(refusal.cause, "Convite recusado")
		present_feedback(ticket, TITLES[id] + " · " + detail)
		return false
	ticket.merge({"decision": "pending", "cause": "eligible", "actor": chosen.actor_id, "badge": ""})
	player_requests[request_key(id, chosen)] = ticket
	if id == "company":
		request_decided.emit(ticket)
		present_feedback(ticket, "Companhia · convite")
	else:
		announce_accepted(ticket)
	start_interaction(id, chosen, best.goal, true)
	return true

func announce_accepted(ticket: Dictionary) -> void:
	var event := ticket.duplicate()
	event["decision"] = "accepted"
	event["badge"] = "accepted"
	request_decided.emit(event)
	if event.request_id == feedback_request:
		present_feedback(event, TITLES[event.id] + " · pedido aceito por " + ACTOR_NAMES[String(event.actor)])

func request_key(id: String, actor: IslandActor) -> String:
	return id + "/" + String(actor.actor_id)

func visible_refusal(candidates: Array[Dictionary]) -> Dictionary:
	# Prefer an actor near a decision over a teammate who is already resting or occupied.
	var priority := ["activity_cooldown", "visitor_cooldown", "shared_busy", "busy", "already_doing",
			"partner_busy", "partner_rest", "resting", "needs_rest", "trip_needs_rest"]
	for candidate in candidates:
		if not candidate.cause in priority:
			return candidate
	for cause in priority:
		for candidate in candidates:
			if candidate.cause == cause:
				return candidate
	return candidates[0]

func badge_for(cause: String) -> String:
	match cause:
		"resting", "needs_rest", "partner_rest", "trip_needs_rest":
			return "resting"
		"busy", "partner_busy", "shared_busy", "already_doing":
			return "busy"
		"activity_cooldown", "visitor_cooldown":
			return "waiting"
		"out_of_reach", "trip_too_long":
			return "distance"
		"no_safe_path":
			return "blocked"
		"rest_not_needed", "exploration_interest", "company_interest", "partner_interest", "object_interest":
			return "disinterest"
	return ""

func present_feedback(ticket: Dictionary, message: String) -> void:
	var anchor: Node3D
	var height := 0.75
	match String(ticket.target):
		"princess", "pet":
			anchor = actors[0] if String(ticket.target) == "princess" else actors[1]
			height = anchor.get_node("CollisionShape3D").shape.height + 0.15
		"ring":
			anchor = ring
		"flowers":
			anchor = flowers
		"ball":
			anchor = ball
		"puddle":
			anchor = puddle
		"rest":
			anchor = $RestPick
		"explore":
			anchor = $ExplorePick
	request_badge.present(ticket.badge, anchor, height)
	show_message(message)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("cancel") or event.is_echo():
		return
	if observer:
		end_visit("cancelada pelo jogador")
	elif phase in [&"aproximação", &"passeio", &"companhia"]:
		finish("cancelamento", "cancelada pelo jogador")
	else:
		var cancelled := false
		for actor: IslandActor in actors:
			if actor.activity in ENVIRONMENT and actor.activity_origin == "player":
				actor.end_environment("cancelled", "cancelada pelo jogador")
				cancelled = true
		if not cancelled:
			return
	get_viewport().set_input_as_handled()

func finish(outcome: String, why: String) -> void:
	var actor := inviter
	var requested := origin == "jogador"
	var previous := phase
	var interrupted_route := outcome == "cancelamento" and why == "caminho ocupado ou prazo esgotado"
	var route_cause := ""
	if interrupted_route:
		route_cause = "blocked" if inviter.blocked or partner.blocked else "timeout"
	super(outcome, why)
	if previous != &"livre" and phase == &"livre":
		# Retry a later gesture after failed travel. Autonomous pacing stays at interval.
		company_retry_at = active_seconds + RETRY_INTERVAL if interrupted_route else -1.0
		var terminal: String = {"conclusão": "completed", "recusa": "refused", "cancelamento": "cancelled"}[outcome]
		publish("company", actor, "player" if requested else "autonomous", terminal, why, route_cause)

func _finish_visit(id: int, outcome: String) -> void:
	var actor := observer
	var requested := ring_origin == "jogador"
	super(id, outcome)
	if id != 0 and actor and not observer:
		publish("ring", actor, "player" if requested else "autonomous",
				"completed" if outcome == "concluída" else "cancelled", outcome)

func finish_flower_visit(id: int, outcome: String) -> void:
	var actor := observer
	var requested := flower_requested
	super(id, outcome)
	if id != 0 and actor and not observer:
		flower_revisit_after[actor.actor_id] = active_seconds + ACTOR_INTERVAL
		publish("flowers", actor, "player" if requested else "autonomous",
				"completed" if outcome == "concluída" else "cancelled", outcome)

func publish(id: String, actor: IslandActor, source: String, outcome: String, cause: String, cause_code := "") -> void:
	if id in ENVIRONMENT:
		environment_retry[id] = active_seconds + ENVIRONMENT_PAUSE
	result_serial += 1
	var ticket: Dictionary = {}
	if source == "player":
		var key := request_key(id, actor)
		ticket = player_requests.get(key, {})
		player_requests.erase(key)
	interaction_finished.emit({"serial": result_serial, "id": id, "actor": actor.actor_id,
			"origin": source, "outcome": outcome, "cause": cause, "cause_code": cause_code, "request_id": ticket.get("request_id", 0),
			"target": ticket.get("target", "")})
	if not ticket.is_empty() and ticket.request_id == feedback_request:
		var feedback := ticket.duplicate()
		var presentation := terminal_feedback(outcome, cause, cause_code)
		feedback["badge"] = presentation[0]
		present_feedback(feedback, TITLES[id] + " · " + presentation[1])

func terminal_feedback(outcome: String, cause: String, cause_code: String) -> PackedStringArray:
	if outcome == "completed":
		return ["accepted", "Terminou"]
	if cause_code == "blocked" or cause in ["blocked", "caminho ocupado", "sem caminho seguro"]:
		return ["blocked", "Caminho bloqueado"]
	match cause:
		"hora de descansar", "pausa para descansar":
			return ["resting", "Precisa descansar"]
		"prefere explorar":
			# Companhia reports this same cause for distance and preference before approach.
			return ["disinterest", "Prefere explorar"] if nearby() else ["distance", "Fora de alcance"]
		"cancelada pelo jogador":
			return ["", "Cancelado"]
		"prazo esgotado":
			return ["", "O percurso foi interrompido"]
	if cause_code == "timeout":
		return ["", "O percurso foi interrompido"]
	return ["", "Convite recusado" if outcome == "refused" else "Atividade interrompida"]

func show_message(message: String) -> void:
	request_label.text = message
	message_time = 2.75
