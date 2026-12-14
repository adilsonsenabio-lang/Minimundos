extends "res://pilot/flowers/flowers.gd"

const MULTI_INTEREST_PROFILE := "user://minilife_multi_interest_v1"

var flower_interests: Dictionary[StringName, Interest] = {
	&"princess": Interest.new(),
	&"pet": Interest.new(),
}
var flower_visit_serial := 0
var active_flower_visit_id := 0
var flower_arrived := false
var flower_requested := false

func _init() -> void:
	folder = MULTI_INTEREST_PROFILE

func flower_score(actor: Actor, distance: float, player: bool) -> float:
	var base := super(actor, distance, player)
	if player:
		return base
	return clampf(base + flower_memory(actor.actor_id), 0.0, 1.0)

func flower_memory(id: StringName) -> float:
	return 0.20 * (flower_interests[id].weight - INITIAL_WEIGHT)

func flower_wait(id: StringName) -> float:
	return maxf(0.0, flower_interests[id].next_reinforcement - active_seconds)

func start_flowers(visit: Visit, cause: String) -> void:
	super(visit, cause)
	flower_visit_serial += 1
	active_flower_visit_id = flower_visit_serial
	flower_arrived = false
	flower_requested = cause == "pedido do jogador"
	if not flower_requested and cause != "empate · sorteio" and flower_memory(visit.actor.actor_id) > 0.0:
		last_reason += " / preferência"

func update_visit(delta: float) -> void:
	var approaching := visiting_flowers and not observing
	if visiting_flowers and observing and observer.available() and not observer.blocked \
			and not observer.is_on_wall() and not at_flower_margin(observer):
		end_visit("afastamento da margem")
		return
	super(delta)
	if approaching and visiting_flowers and observing:
		flower_arrived = at_flower_margin(observer)
		if not flower_arrived:
			end_visit("afastamento da margem")

func at_flower_margin(actor: Actor) -> bool:
	var body: CylinderShape3D = actor.get_node("CollisionShape3D").shape
	var distance := (actor.position - flowers.position).slide(Vector3.UP).length()
	return actor.state == &"idle" and actor.horizontal_offset().length() <= ARRIVAL \
			and inside_clearing(actor, actor.position) and distance > FLOWERS_RADIUS + body.radius

func end_visit(outcome: String) -> void:
	if visiting_flowers:
		finish_flower_visit(active_flower_visit_id, outcome)
	else:
		super(outcome)

func finish_flower_visit(id: int, outcome: String) -> void:
	if id == 0 or id != active_flower_visit_id or not visiting_flowers or not observer:
		return
	var actor := observer
	var completed := outcome == "concluída"
	if completed and (not flower_arrived or not observing or ring_deadline > 0.0 \
			or not actor.partnered or not actor.available() or actor.blocked or actor.is_on_wall() \
			or not at_flower_margin(actor)):
		return

	# Consume the floral terminal before returning the actor to individual choices.
	active_flower_visit_id = 0
	flower_arrived = false
	super.end_visit(outcome)

	var interest := flower_interests[actor.actor_id]
	interest.outcome = outcome
	if not completed:
		interest.reason = "visita interrompida"
	elif actor.partnered or not is_finite(actor.remaining):
		interest.reason = "retorno à rotina não confirmado"
	elif flower_wait(actor.actor_id) > 0.0:
		interest.reason = "intervalo de aprendizagem ativo"
	elif interest.weight >= MAX_WEIGHT:
		interest.reason = "limite de interesse atingido"
	else:
		var alpha := 0.10 if flower_requested else 0.20
		interest.weight = minf(MAX_WEIGHT, interest.weight + alpha * (1.0 - interest.weight))
		interest.next_reinforcement = active_seconds + REINFORCEMENT_INTERVAL
		interest.reason = "%s · +%.0f%% do saldo" % [
				"jogador" if flower_requested else "autônoma", alpha * 100.0]
