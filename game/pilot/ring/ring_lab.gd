extends "res://pilot/memory/lab.gd"

const PROFILE := "user://minilife_ring_v1"
const OUTER_RADIUS := 0.38
const SIGHT := 4.0
const ARRIVAL := 0.10
const OBSERVE_TIME := 3.5
const TRAVEL_TIMEOUT := 8.0
const RETRY_INTERVAL := 2.0
const RING_INTERVAL := 8.0
const ACTOR_INTERVAL := 20.0

@onready var ring: Node3D = $Ring
@onready var proxy: StaticBody3D = $Ring/RingProxy
@onready var ring_feedback: Label3D = $Ring/RingFeedback

var observer: Actor
var observing := false
var ring_origin := ""
var ring_result := ""
var ring_deadline := 0.0
var ring_cooldown := RETRY_INTERVAL
var actor_cooldowns: Dictionary = {}

func _init() -> void:
	folder = PROFILE

func _physics_process(delta: float) -> void:
	super(delta)
	ring_cooldown = maxf(0.0, ring_cooldown - delta)
	for id: StringName in actor_cooldowns:
		actor_cooldowns[id] = maxf(0.0, actor_cooldowns[id] - delta)
	if observer:
		update_visit(delta)
	elif phase == &"livre" and ring_cooldown == 0.0:
		request_visit(false)

# The duo cannot issue a social invitation while one actor owns the ring visit.
# The other actor's individual controller continues to run.
func nearby() -> bool:
	return observer == null and super()

func eligibility(actor: Actor) -> String:
	if observer:
		if observer == actor:
			return "observando a argola" if observing else "a caminho da argola"
		return "companhia aguarda a visita"
	return super(actor)

func pick_actor() -> void:
	var camera := get_viewport().get_camera_3d()
	var start := camera.project_ray_origin(tap_position)
	var ray := PhysicsRayQueryParameters3D.create(start, start + camera.project_ray_normal(tap_position) * camera.far)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var collider: Object = hit.get("collider")
	if collider == proxy:
		request_visit(true)
	elif observer == null and collider is Actor:
		invite(collider, true)

func request_visit(player: bool) -> void:
	if observer or phase != &"livre" or ring_cooldown > 0.0:
		return
	var best: Actor
	var destination := Vector3.ZERO
	var best_score := -INF
	for actor in actors:
		if not actor.available() or actor.partnered or actor_cooldowns.get(actor.actor_id, 0.0) > 0.0:
			continue
		var offset := actor.position - ring.position
		offset.y = 0.0
		var distance := offset.length()
		if distance > SIGHT or distance < OUTER_RADIUS:
			continue
		# The nearest point on the perimeter keeps the direct route outside the proxy.
		var body: CylinderShape3D = actor.get_node("CollisionShape3D").shape
		var goal := ring.position + offset.normalized() * (OUTER_RADIUS + body.radius + 0.30)
		var motion := goal - actor.position
		motion.y = 0.0
		var travel := maxf(0.0, motion.length() - ARRIVAL) / actor.walk_speed()
		if travel + 0.5 >= TRAVEL_TIMEOUT or actor.brain.fatigue + travel * 0.055 >= 0.67:
			continue
		# A slight lift lets the body sweep along the flat floor without grazing it.
		var start := actor.global_transform.translated(Vector3.UP * 0.025)
		if not inside_clearing(actor, actor.position) or not inside_clearing(actor, goal) or actor.test_move(start, motion):
			continue
		var score := ring_score(actor, distance, player)
		if score > best_score and (player or score >= 0.30):
			best = actor
			best_score = score
			destination = goal
	if best == null:
		ring_cooldown = RETRY_INTERVAL
		if player:
			ring_result = "indisponível"
		return
	observer = best
	# Reuse the temporary movement hold and the approved return to individual choices.
	observer.partnered = true
	observer.walk_to(destination)
	ring_origin = "jogador" if player else "autônoma"
	ring_result = "aproximação"
	ring_deadline = TRAVEL_TIMEOUT

func ring_score(actor: Actor, distance: float, _player: bool) -> float:
	return ring_base_score(actor, distance)

func ring_base_score(actor: Actor, distance: float) -> float:
	return actor.brain.curiosity - distance / (2.0 * SIGHT)

func inside_clearing(actor: Actor, point: Vector3) -> bool:
	var radius := minf(Actor.Brain.Snapshot.RADIUS, actor.terrain.radius * actor.terrain.clearing_ratio - 1.0)
	return Vector2(point.x, point.z).length() <= radius

func update_visit(delta: float) -> void:
	ring_deadline -= delta
	if observer.blocked or observer.is_on_wall():
		end_visit("caminho ocupado")
	elif not observer.available():
		end_visit("pausa para descansar")
	elif observing:
		observer.face(ring, delta)
		if ring_deadline <= 0.0:
			end_visit("concluída")
	elif ring_deadline <= 0.0:
		end_visit("prazo esgotado")
	elif observer.state == &"idle" and observer.horizontal_offset().length() <= ARRIVAL:
		observing = true
		ring_result = "observação"
		ring_deadline = OBSERVE_TIME
		ring_feedback.show()

func end_visit(outcome: String) -> void:
	actor_cooldowns[observer.actor_id] = ACTOR_INTERVAL
	observer.release_partner()
	observer = null
	observing = false
	ring_feedback.hide()
	ring_result = outcome
	ring_cooldown = RING_INTERVAL
