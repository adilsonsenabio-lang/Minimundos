extends "res://pilot/multi_persistent/multi_persistent.gd"

signal interaction_finished(event: Dictionary)

const IslandActor := preload("res://world/island_actor.gd")
const TEST_ROOT := "MINIMUNDOS_FIRST_LIFE_TEST_ROOT"
const WORLD_PROFILE := "user://minilife_first_life_v1"
const TITLES := {"company": "Companhia", "ring": "Argola", "flowers": "Flores", "explore": "Exploração", "rest": "Descanso"}

@onready var stops := get_node("../FirstLife/Approaches")
@onready var request_label: Label = $Status/Request
var result_serial := 0
var message_time := 0.0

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
	proxy.collision_mask = 3
	ring_query.collision_mask = 3
	if not folder.is_empty():
		print("First Life: ", get_parent().scene_file_path, " · princess / pet · perfil sintético")

func profile_admitted() -> bool:
	# The regular entry has an in-memory session. Only the isolated run opens V1 files.
	return folder.is_empty() or isolated_profile()

func isolated_profile() -> bool:
	var fixture := OS.get_environment(TEST_ROOT).replace("\\", "/").trim_suffix("/")
	var temp := OS.get_environment("TEMP").replace("\\", "/").trim_suffix("/")
	if temp.is_empty() or not fixture.is_absolute_path() or fixture.simplify_path() != fixture \
			or fixture.get_base_dir() != temp or not fixture.get_file().begins_with("MiniMundos-FirstLife-P0-"):
		return false
	var roaming := fixture.path_join("roaming")
	var local := fixture.path_join("local")
	var userdata := roaming.path_join("Godot/app_userdata/MiniMundos")
	if OS.get_environment("APPDATA").replace("\\", "/") != roaming \
			or OS.get_environment("LOCALAPPDATA").replace("\\", "/") != local \
			or OS.get_user_data_dir().replace("\\", "/") != userdata:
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
	super(delta)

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
	for id: String in ["company", "ring", "flowers"]:
		var candidate := offer(id, actor, false)
		if not candidate.is_empty():
			choices[id] = candidate.goal
			visits[id] = candidate
	var personality := personalities[actor.actor_id]
	need.merge({"company": actor.company, "ring": actor.brain.curiosity, "flowers": actor.brain.curiosity})
	affinity.merge({"company": 0.5 + personality.company, "ring": 0.5 + personality.ring, "flowers": 0.5})
	weights.merge({"company": session.duo.profiles[actor.actor_id].weight, "ring": interests[actor.actor_id].weight,
			"flowers": flower_interests[actor.actor_id].weight})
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
	if actor.partnered or actor.state == &"rest" or actor.activity == "rest" or actor.activity == id:
		return {}
	if id == "rest":
		var pad: Vector3 = stops.get_node("Rest").position
		if actor.brain.fatigue >= 0.27 and not actor.route_to(pad).is_empty():
			return {"goal": pad, "score": actor.brain.fatigue}
		return {}
	if not actor.available():
		return {}
	if id == "explore":
		var marker: Vector3 = stops.get_node("Lookout").position
		var lookout := marker.limit_length(IslandActor.WALK_RADIUS - 0.1)
		if actor.brain.curiosity >= 0.25 and not actor.route_to(lookout).is_empty():
			return {"goal": lookout, "score": actor.brain.curiosity}
		return {}
	if observer or phase != &"livre":
		return {}
	if id == "company":
		var other: IslandActor = actors[1] if actor == actors[0] else actors[0]
		var score := company_score(actor)
		if cooldown == 0.0 and nearby() and other.available() and not other.partnered \
				and other.activity != "rest" and other.company >= 0.22 and score >= (0.50 if player else 0.72):
			var slots := company_slots(actor, other)
			if actor.lane_clear(actor.position, slots[0]) and other.lane_clear(other.position, slots[1]):
				return {"goal": slots[0], "score": score}
		return {}
	var is_ring := id == "ring"
	if (ring_cooldown if is_ring else flower_cooldown) > 0.0 or actor_cooldowns.get(actor.actor_id, 0.0) > 0.0:
		return {}
	var object := ring if is_ring else flowers
	var radius := OUTER_RADIUS if is_ring else FLOWERS_RADIUS
	var offset := IslandActor.flat(actor.position - object.position)
	var distance := offset.length()
	if distance <= radius or distance > SIGHT:
		return {}
	var score := ring_score(actor, distance, false) if is_ring else flower_score(actor, distance, false)
	if score < (0.18 if player else 0.30):
		return {}
	var direction := offset.normalized()
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var goal := IslandActor.flat(object.position) + direction.rotated(Vector3.UP, angle) * (radius + actor.body.radius + 0.30)
		var route := actor.route_to(goal)
		var travel := route_duration(actor, route)
		if travel + 0.5 < TRAVEL_TIMEOUT and actor.brain.fatigue + travel * 0.055 < 0.67:
			return {"goal": goal, "score": score}
	return {}

func route_duration(actor: IslandActor, route: PackedVector3Array) -> float:
	if route.is_empty():
		return INF
	var previous := IslandActor.flat(actor.position)
	var distance := 0.0
	for point in route:
		distance += point.distance_to(previous)
		previous = point
	return distance / actor.walk_speed()

func company_slots(actor: IslandActor, other: IslandActor) -> PackedVector3Array:
	var center := IslandActor.flat((actor.position + other.position) * 0.5).limit_length(4.1)
	var side := IslandActor.flat(actor.position - other.position).normalized() * 0.78
	return [center + side, center - side]

func start_interaction(id: String, actor: IslandActor, goal: Vector3, player: bool) -> void:
	if id in ["explore", "rest"]:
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
	if collider is IslandActor:
		request("company", collider)
	elif collider == ring or collider == $Ring/Pick:
		request("ring")
	elif collider == flowers:
		request("flowers")
	elif collider == $RestPick:
		request("rest")
	elif collider == $ExplorePick:
		request("explore")

func request(id: String, selected: IslandActor = null) -> bool:
	if not TITLES.has(id):
		return false
	var best := {}
	var chosen: IslandActor
	for actor: IslandActor in actors:
		if selected and actor != selected:
			continue
		var candidate := offer(id, actor, true)
		if not candidate.is_empty() and (best.is_empty() or candidate.score > best.score):
			best = candidate
			chosen = actor
	if not chosen:
		show_message(TITLES[id] + " indisponível agora")
		return false
	start_interaction(id, chosen, best.goal, true)
	show_message(TITLES[id] + " · pedido aceito")
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("cancel") or event.is_echo():
		return
	if observer:
		end_visit("cancelada pelo jogador")
	elif phase in [&"aproximação", &"passeio", &"companhia"]:
		finish("cancelamento", "cancelada pelo jogador")
	else:
		return
	get_viewport().set_input_as_handled()

func finish(outcome: String, why: String) -> void:
	var actor := inviter
	var requested := origin == "jogador"
	var previous := phase
	super(outcome, why)
	if previous != &"livre" and phase == &"livre":
		var terminal: String = {"conclusão": "completed", "recusa": "refused", "cancelamento": "cancelled"}[outcome]
		publish("company", actor, "player" if requested else "autonomous", terminal, why)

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
		publish("flowers", actor, "player" if requested else "autonomous",
				"completed" if outcome == "concluída" else "cancelled", outcome)

func publish(id: String, actor: IslandActor, source: String, outcome: String, cause: String) -> void:
	result_serial += 1
	interaction_finished.emit({"serial": result_serial, "id": id, "actor": actor.actor_id,
			"origin": source, "outcome": outcome, "cause": cause})
	if source == "player":
		var label: String = {"completed": " concluído", "refused": " recusado", "cancelled": " interrompido"}[outcome]
		show_message(TITLES[id] + label)

func show_message(message: String) -> void:
	request_label.text = message
	message_time = 2.75
