extends RefCounted

signal event_logged(event: Dictionary)

const Actor := preload("res://world/island_actor.gd")
const Ground := preload("res://world/island_ground.gd")
const ACTIVITY := "exploracao_viva"
const STRONG_NEED := 0.67
const WALK_EFFORT := 0.23
const MAX_OUTBOUND := 20.0
const MAX_TRAVEL := 39.0
const ACACIA_MIN_DISTANCE := 21.0
const FAVO_MAX_DISTANCE := 19.0
const VISIT_PAUSE := 35.0
const SAMPLE_INTERVAL := 0.75

# Cell centres on the P2 shelves. The outermost P1 terrain band is at most
# (0.974 + 0.016 + 0.010 + 0.009) times the original terrain radius.
const P1_REACH := 1.009
const SHELF_POINTS := {
	"oeste": [Vector3(-9.125, 0, -6.625), Vector3(-10.125, 0, -5.125),
		Vector3(-8.625, 0, -7.625)],
	"sul": [Vector3(-1.875, 0, 11.375), Vector3(0.125, 0, 12.125),
		Vector3(2.125, 0, 11.125)],
	"sudeste": [Vector3(5.875, 0, 9.625), Vector3(4.625, 0, 10.375),
		Vector3(6.625, 0, 9.125), Vector3(7.125, 0, 8.625)],
}
const LANDINGS := [Vector3(4.625, 0, 2.375), Vector3(4.625, 0, 3.125),
	Vector3(4.625, 0, 1.875)]

var life: Node
var ground: Ground
var catalog: Array[Dictionary] = []
var outings := {}
var next_choice := {}
var serial := 0
var recent := {}

# Short walks use the same actor, collision sweeps and arrival callback as
# the other individual activities. The point is a viewpoint, not the prop.
const VIEWS := {
	"cascata": [Vector3(4.625, 0, 1.875), "LakeAndFalls", "contemplar"],
	"copa": [Vector3(-3.875, 0, -1.125), "BlossomTree", "contemplar"],
	"margem": [Vector3(-1.625, 0, 3.875), "Puddle", "investigar"],
	"canteiro": [Vector3(-0.875, 0, -2.625), "BlossomTree", "investigar"],
}

func remember_stop(actor: Actor, key: String) -> void:
	var stops: Array = recent.get_or_add(actor.actor_id, [])
	stops.push_front(key)
	if stops.size() > 2:
		stops.pop_back()

func freshness(actor: Actor, key: String) -> float:
	var index: int = recent.get(actor.actor_id, []).find(key)
	return 1.0 if index < 0 else (0.30 if index == 0 else 0.65)

func nearby_view(actor: Actor) -> Dictionary:
	var here := Actor.flat(actor.position)
	var acacia := actor.actor_id == &"princess"
	var other: Actor = life.actors[1 if acacia else 0]
	var best := {}
	for key: String in VIEWS:
		var view: Array = VIEWS[key]
		var point: Vector3 = view[0]
		var goal := here.move_toward(point, 3.4)
		if goal.distance_to(here) < 1.1 or occupied(actor, goal) or not actor.dry(goal, actor.body.radius):
			continue
		var route := actor.route_to(goal)
		var travel: float = life.route_duration(actor, route)
		if travel > 7.0 or actor.brain.fatigue + (travel + 0.85) * Actor.Brain.WALK_FATIGUE >= STRONG_NEED:
			continue
		var preferred: bool = acacia == (view[2] == "contemplar")
		var interest := actor.brain.curiosity * (1.25 if preferred else 0.85)
		if life.current and life.current.petals.active() and key in ["copa", "margem"]:
			interest += 0.5
		var company := actor.company * clampf(1.0 - goal.distance_to(Actor.flat(other.position)) / 6.0, 0, 1)
		var cost := travel * (0.045 if acacia else 0.085) + actor.brain.fatigue * travel * 0.12
		var score := (interest + company * 0.48 + 0.35) * freshness(actor, key) - cost
		if best.is_empty() or score > best.score:
			var focus: Node3D = life.flowers if key == "canteiro" else life.get_node("../FirstLife/" + view[1])
			best = {"key": key, "goal": goal, "focus": focus.position, "intent": view[2], "score": score}
	return best


func _init(runtime: Node) -> void:
	life = runtime


func survey(actor: Actor) -> void:
	if ground != null:
		return
	ground = actor.terrain.ground_paths()
	var largest: Actor = life.actors[0]
	var margin: float = actor.terrain.radius * P1_REACH + largest.body.radius + Ground.CLEARANCE
	for region: String in SHELF_POINTS:
		for point: Vector3 in SHELF_POINTS[region]:
			if point.length() <= margin:
				continue
			for landing: Vector3 in LANDINGS:
				if not ground.route(point, landing).is_empty():
					catalog.append({"region": region, "point": point})
					break


func try_start(actor: Actor) -> bool:
	if actor.brain.curiosity < 0.55 or actor.brain.fatigue > 0.36 or actor.partnered \
			or life.active_seconds < float(next_choice.get(actor.actor_id, 0.0)):
		return false
	survey(actor)
	var choice := sample(actor)
	if choice.is_empty():
		next_choice[actor.actor_id] = life.active_seconds + 5.0
		return false
	serial += 1
	var outing := {"serial": serial, "phase": "ida", "point": choice.point, "region": choice.region,
		"home": choice.home, "left": MAX_TRAVEL + 9.0, "pause": 0.0, "sample_left": 0.0,
		"retry": true, "return_retry": true, "cancel": ""}
	outings[actor.actor_id] = outing
	actor.exploring = true
	actor.activity = ACTIVITY
	actor.activity_origin = "autonomous"
	actor.brain.walk_effort = WALK_EFFORT
	log_event(actor, outing, "inicio", {"origem": "espontânea", "curiosidade": actor.brain.curiosity,
		"fadiga": actor.brain.fatigue})
	depart(actor, outing, choice)
	return true


func sample(actor: Actor, excluded := Vector3.INF) -> Dictionary:
	var acacia := actor.actor_id == &"princess"
	var options: Array[Dictionary] = []
	var lookout: Vector3 = life.stops.get_node("Lookout").position
	var obstacles := nearby_bodies(actor)
	for site: Dictionary in catalog:
		var point: Vector3 = site.point
		if point == excluded or occupied(actor, point) or Actor.flat(actor.position).distance_to(point) > 15.0:
			continue
		var home := return_plan(actor, point)
		if home.is_empty():
			continue
		var home_distance: float = home.distance
		if (acacia and home_distance < 10.25) or (not acacia and home_distance > 9.75):
			continue
		var route := ground.route(actor.position, point, obstacles)
		if route.is_empty():
			continue
		var distance := length(actor.position, route)
		var total_distance := distance + home_distance
		if (acacia and total_distance < ACACIA_MIN_DISTANCE) or (not acacia and total_distance > FAVO_MAX_DISTANCE):
			continue
		var travel := total_distance / actor.walk_speed()
		if distance / actor.walk_speed() > MAX_OUTBOUND or travel > MAX_TRAVEL \
				or actor.brain.fatigue + (travel + 2.0) * Actor.Brain.WALK_FATIGUE * WALK_EFFORT >= STRONG_NEED:
			continue
		var novelty := actor.brain.memory.novelty("explore/" + String(site.region))
		var familiarity := 0.7 + 1.3 * novelty if acacia else 1.0 + (1.0 - novelty) * 0.7
		if not acacia:
			familiarity += 5.0 / maxf(1.0, point.distance_to(lookout))
		var weight := freshness(actor, site.region) * familiarity / (1.0 + total_distance * 0.10)
		options.append({"point": point, "region": site.region, "route": route, "home": home.point,
			"outbound_m": distance, "return_m": home_distance, "weight": weight, "novelty": novelty})
	if options.is_empty():
		return {}
	options.sort_custom(func(a, b): return a.weight > b.weight)
	return options.front()


func depart(actor: Actor, outing: Dictionary, choice: Dictionary) -> void:
	outing.point = choice.point
	outing.region = choice.region
	outing.home = choice.home
	log_event(actor, outing, "escolha", {"motivo": "região pouco visitada" if actor.actor_id == &"princess"
		else "arredores do Mirante conhecido", "destino": coordinates(choice.point),
		"mirante": coordinates(choice.home), "novidade_da_regiao": choice.novelty, "peso": choice.weight,
		"ida_m": choice.outbound_m, "volta_m": choice.return_m, "rota": route_points(choice.route)})
	walk(actor, choice.route)


func advance(delta: float) -> void:
	for actor: Actor in life.actors:
		if not actor.exploring:
			continue
		var outing: Dictionary = outings[actor.actor_id]
		if actor.brain.fatigue >= STRONG_NEED:
			end(actor, "descanso", false)
			actor.start_individual("rest", Actor.flat(actor.position), 4.0 + 10.0 * actor.brain.fatigue, "autonomous")
			continue
		if outing.has("guide"):
			continue # A guide keeps the same destination and uses the meeting deadline.
		outing.left -= delta
		if outing.left <= 0.0:
			end(actor, "prazo", false)
			continue
		if outing.phase == "parada":
			outing.pause -= delta
			if outing.pause <= 0.0:
				head_back(actor, outing)
		elif outing.sample_left <= 0.0:
			if outing.phase == "ida" and not ground.heights.has(Ground.cell_at(outing.point)):
				replace_destination(actor, outing)
				continue
			log_event(actor, outing, "passagem")
			outing.sample_left = SAMPLE_INTERVAL
		outing.sample_left -= delta


func arrived(actor: Actor) -> void:
	var outing: Dictionary = outings[actor.actor_id]
	if outing.has("guide"):
		life.discoveries.arrived(actor)
		return
	if outing.phase == "volta":
		log_event(actor, outing, "chegada_mirante", {"mirante": coordinates(outing.home)})
		var cause: String = outing.cancel
		end(actor, cause if not cause.is_empty() else "mirante", cause.is_empty())
		return
	if outing.phase != "ida":
		return
	if not supported(actor, outing.point) or occupied(actor, outing.point):
		replace_destination(actor, outing)
		return
	actor.brain.memory.completed("explore/" + String(outing.region))
	remember_stop(actor, outing.region)
	actor.wait_here()
	outing.phase = "parada"
	var acacia := actor.actor_id == &"princess"
	outing.pause = 3.2 if acacia else 1.4
	actor.remaining = outing.pause + 1.0
	var presentation = life.get_parent().get_node("MiranteVivo")
	var line: String = "Cheguei à encosta %s." % outing.region if acacia else ""
	if life.discoveries:
		life.discoveries.remember(actor, outing)
	presentation.show_exploration(actor, line)
	log_event(actor, outing, "parada", {"expressao": "fala" if acacia else "gesto",
		"fala": line if acacia else "", "duracao_s": outing.pause})


func replace_destination(actor: Actor, outing: Dictionary) -> void:
	log_event(actor, outing, "destino_indisponivel")
	var alternative := sample(actor, outing.point) if outing.retry else {}
	outing.retry = false
	if not alternative.is_empty():
		depart(actor, outing, alternative)
	else:
		outing.cancel = "destino_indisponivel"
		head_back(actor, outing)


func blocked(actor: Actor) -> void:
	var outing: Dictionary = outings[actor.actor_id]
	if outing.has("guide"):
		end(actor, "rota_bloqueada", false)
		return
	log_event(actor, outing, "rota_bloqueada")
	if outing.phase == "volta":
		var alternative := return_plan(actor, actor.position, Vector3.INF, outing.home) if outing.return_retry else {}
		outing.return_retry = false
		if alternative.is_empty():
			end(actor, "volta_bloqueada", false)
		else:
			outing.cancel = "volta_bloqueada"
			return_to(actor, outing, alternative)
	else:
		outing.cancel = "ida_bloqueada"
		head_back(actor, outing)


func head_back(actor: Actor, outing: Dictionary) -> void:
	life.get_parent().get_node("MiranteVivo").end_exploration(actor)
	outing.phase = "volta"
	var home := return_plan(actor, actor.position, outing.home)
	if home.is_empty():
		log_event(actor, outing, "retorno_sem_rota", {"motivo": outing.cancel})
		end(actor, "sem_rota_de_volta", false)
		return
	return_to(actor, outing, home)


func return_to(actor: Actor, outing: Dictionary, home: Dictionary) -> void:
	outing.home = home.point
	log_event(actor, outing, "retorno", {"mirante": coordinates(home.point), "rota": route_points(home.route)})
	walk(actor, home.route)


func interrupt(actor: Actor, cause: String) -> void:
	if actor.exploring:
		end(actor, cause, false)


func end(actor: Actor, cause: String, completed: bool) -> void:
	var outing: Dictionary = outings[actor.actor_id]
	if outing.has("guide"):
		life.discoveries.finish(cause, completed)
	else:
		log_event(actor, outing, "conclusao" if completed else "interrupcao", {"motivo": cause})
	outings.erase(actor.actor_id)
	next_choice[actor.actor_id] = life.active_seconds + VISIT_PAUSE
	life.get_parent().get_node("MiranteVivo").end_exploration(actor)
	actor.exploring = false
	actor.brain.walk_effort = 1.0
	actor.detour.clear()
	actor.wait_here()
	actor.remaining = 0.8
	actor.finish_individual("completed" if completed else "cancelled", cause)


func return_plan(actor: Actor, from: Vector3, preferred := Vector3.INF, excluded := Vector3.INF) -> Dictionary:
	var best := {}
	var best_distance := INF
	var obstacles := nearby_bodies(actor)
	for landing: Vector3 in LANDINGS:
		if landing == excluded or occupied(actor, landing):
			continue
		var route := ground.route(from, landing, obstacles)
		if route.is_empty():
			continue
		var distance := length(from, route)
		if landing == preferred:
			return {"point": landing, "route": route, "distance": distance}
		if distance < best_distance:
			best_distance = distance
			best = {"point": landing, "route": route, "distance": distance}
	return best


func plan(actor: Actor, from: Vector3, goal: Vector3) -> PackedVector3Array:
	return ground.route(from, goal, nearby_bodies(actor))


# A moving body can close the segment out of the first grid cell between
# proposal and acceptance. Check a short exit against the same swept circles.
func detour_from(actor: Actor, goal: Vector3) -> PackedVector3Array:
	var obstacles := nearby_bodies(actor)
	var best := PackedVector3Array()
	var distance := INF
	for i in 12:
		var step := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0)
		var via := Actor.flat(actor.position) + step * 0.85
		if not ground.route_lane(actor.position, via, obstacles):
			continue
		var path := ground.route(via, goal, obstacles)
		if path.is_empty():
			continue
		var cost := length(via, path)
		if cost < distance:
			distance = cost
			best = path
			best.insert(0, via)
	return best

func nearby_bodies(actor: Actor) -> Array[Vector3]:
	var circles: Array[Vector3] = [
		Vector3(life.ball.position.x, actor.body.radius + life.BALL_RADIUS + 0.14, life.ball.position.z),
		Vector3(life.ring.position.x, actor.body.radius + life.OUTER_RADIUS + 0.14, life.ring.position.z),
		Vector3(life.flowers.position.x, actor.body.radius + life.FLOWERS_RADIUS + 0.14, life.flowers.position.z),
	]
	for other: Actor in life.actors:
		if other != actor:
			circles.append(Vector3(other.position.x, actor.body.radius + other.body.radius + 0.14, other.position.z))
	return circles


func occupied(actor: Actor, point: Vector3) -> bool:
	for other: Actor in life.actors:
		if other == actor:
			continue
		var gap := actor.body.radius + other.body.radius + 0.18
		if Actor.flat(other.position).distance_to(point) < gap \
				or (other.state == &"walk" and Actor.flat(other.destination).distance_to(point) < gap):
			return true
		var outing: Dictionary = outings.get(other.actor_id, {})
		if not outing.is_empty():
			var home: Vector3 = outing.home
			var destination: Vector3 = outing.point
			if home.distance_to(point) < gap or destination.distance_to(point) < gap:
				return true
	return false


func walk(actor: Actor, route: PackedVector3Array) -> void:
	actor.retries = 1
	actor.destination = route[-1]
	actor.follow_route(route)


func supported(actor: Actor, point: Vector3) -> bool:
	var cell := Ground.cell_at(point)
	return actor.is_on_floor() and ground.heights.has(cell) and Ground.cell_at(actor.position) == cell \
			and Actor.flat(actor.position).distance_to(point) < actor.arrival_distance() \
			and absf(actor.position.y - float(ground.heights[cell])) < 0.18


static func length(start: Vector3, route: PackedVector3Array) -> float:
	var distance := 0.0
	var previous := Actor.flat(start)
	for point: Vector3 in route:
		distance += previous.distance_to(point)
		previous = point
	return distance


func log_event(actor: Actor, outing: Dictionary, name: String, details := {}) -> void:
	var event := {"evento": name, "passeio": outing.serial, "ator": actor.actor_id,
		"segundo": life.active_seconds, "fase": outing.phase, "regiao": outing.region,
		"posicao": coordinates(actor.position)}
	event.merge(details)
	print("EXPLORACAO_VIVA ", JSON.stringify(event))
	event_logged.emit(event)


static func coordinates(point: Vector3) -> Array[float]:
	return [point.x, point.y, point.z]


static func route_points(route: PackedVector3Array) -> Array:
	var points := []
	for point: Vector3 in route:
		points.append(coordinates(point))
	return points
