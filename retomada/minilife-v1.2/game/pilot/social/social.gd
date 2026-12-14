extends "res://pilot/lab/lifecycle.gd"

const Actor := preload("res://pilot/social/social_actor.gd")
@export var sight := 5.0
@export var interval := 6.0
@export var travel_timeout := 12.0
@onready var actors: Array[Actor] = [$Acacia, $Favo]
var phase := &"livre"
var cooldown := 0.0
var deadline := 0.0
var inviter: Actor
var partner: Actor
var origin := ""
var reason := "exploração individual"
var result := "—"
var counts := {}
var tap_pending := false
var tap_position := Vector2.ZERO
var feedback_left := 0.0

func _physics_process(delta: float) -> void:
	feedback_left -= delta
	$Feedback.visible = feedback_left > 0.0
	cooldown = maxf(0.0, cooldown - delta)
	if tap_pending:
		tap_pending = false
		pick_actor()
	match phase:
		&"livre":
			if cooldown == 0.0 and nearby():
				var best := select_initiator()
				if best:
					invite(best, false)
		&"convite":
			if not inviter.available() or not partner.available():
				finish("recusa", "hora de descansar")
			elif not nearby() or partner.company < 0.22:
				finish("recusa", "prefere explorar")
			else:
				begin_approach()
		_:
			deadline -= delta
			if inviter.blocked or partner.blocked or deadline <= 0.0:
				finish("cancelamento", "caminho ocupado ou prazo esgotado")
			elif not inviter.available() or not partner.available():
				finish("cancelamento", "pausa para descansar")
			elif phase == &"companhia":
				inviter.face(partner, delta)
				partner.face(inviter, delta)
				if deadline <= 0.25:
					finish("conclusão", "passearam juntos")
			elif inviter.state == &"idle" and partner.state == &"idle":
				if phase == &"aproximação":
					begin_stroll()
				else:
					phase = &"companhia"
					deadline = 2.0

func select_initiator() -> Actor:
	var best: Actor
	for actor in actors:
		if actor.available() and actor.company >= 0.72 and (best == null or actor.company > best.company):
			best = actor
	return best

func nearby() -> bool:
	return actors[0].position.distance_to(actors[1].position) <= sight

func invite(actor: Actor, player: bool) -> void:
	if player:
		$Feedback.position = actor.position + Vector3.UP * (actor.get_node("CollisionShape3D").shape.height + 0.35)
		$Feedback.visible = true
		feedback_left = 1.0
	if phase != &"livre" or invitation_on_cooldown(player):
		return
	inviter = actor
	partner = actors[1] if actor == actors[0] else actors[0]
	origin = "jogador" if player else str(actor.actor_id)
	reason = "toque" if player else "vontade de companhia"
	record("convite", origin)
	phase = &"convite"
	result = "aguardando"

func invitation_on_cooldown(_player: bool) -> bool:
	return cooldown > 0.0

func record(event: String, author: String) -> void:
	var key := event + "/" + author
	counts[key] = mini(9999, counts.get(key, 0) + 1)

func begin_approach() -> void:
	var center := (inviter.position + partner.position) * 0.5
	center.y = 0
	var side := inviter.position - partner.position
	side.y = 0
	side = side.normalized() * 0.78
	# Keep both lanes inside the approved clearing, including the short shared walk.
	center = center.limit_length(minf(Actor.Brain.Snapshot.RADIUS, inviter.terrain.radius * inviter.terrain.clearing_ratio - 1.0) - 1.65)
	inviter.partnered = true
	partner.partnered = true
	inviter.walk_to(center + side)
	partner.walk_to(center - side)
	record("aceite", str(partner.actor_id))
	result = "aceito"
	phase = &"aproximação"
	deadline = travel_timeout

func begin_stroll() -> void:
	var across := inviter.target - partner.target
	var along := across.cross(Vector3.UP).normalized() * 0.8
	inviter.walk_to(inviter.target + along)
	partner.walk_to(partner.target + along)
	phase = &"passeio"
	deadline = travel_timeout

func finish(outcome: String, why: String) -> void:
	record(outcome, str(partner.actor_id) if outcome == "recusa" else origin)
	for actor in actors:
		if outcome == "conclusão":
			actor.company = maxf(0.0, actor.company - 0.60)
		if actor.partnered:
			actor.release_partner()
	phase = &"livre"
	reason = why
	result = outcome
	cooldown = interval

func queue_tap(point: Vector2) -> void:
	tap_position = point
	tap_pending = true

func pick_actor() -> void:
	var camera := get_viewport().get_camera_3d()
	var start := camera.project_ray_origin(tap_position)
	var ray := PhysicsRayQueryParameters3D.create(start, start + camera.project_ray_normal(tap_position) * camera.far)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var actor := hit.get("collider") as Actor
	if actor:
		invite(actor, true)

func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		tap_pending = false
