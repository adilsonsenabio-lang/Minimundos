extends "res://pilot/ring/ring_play.gd"

const LEARNING_PROFILE := "user://minilife_ring_learning_v1"
const INITIAL_WEIGHT := 0.50
const MAX_WEIGHT := 0.85
const REINFORCEMENT_INTERVAL := 30.0

class Interest:
	var weight := INITIAL_WEIGHT
	var next_reinforcement := 0.0
	var outcome := "—"
	var reason := "interesse inicial"

var interests: Dictionary[StringName, Interest] = {
	&"princess": Interest.new(),
	&"pet": Interest.new(),
}
var active_seconds := 0.0
var visit_serial := 0
var active_visit_id := 0

func _init() -> void:
	folder = LEARNING_PROFILE

func _physics_process(delta: float) -> void:
	active_seconds += delta
	super(delta)

func ring_score(actor: Actor, distance: float, player: bool) -> float:
	var score := super(actor, distance, player)
	if player:
		return score
	return clampf(score + ring_memory(actor.actor_id) + ring_tendency(actor.actor_id), 0.0, 1.0)

func ring_memory(id: StringName) -> float:
	return 0.20 * (interests[id].weight - INITIAL_WEIGHT)

func ring_tendency(_id: StringName) -> float:
	return 0.0

func start_ring_visit(visit: Visit, player: bool) -> void:
	super(visit, player)
	visit_serial += 1
	active_visit_id = visit_serial

func end_visit(outcome: String) -> void:
	_finish_visit(active_visit_id, outcome)

func _finish_visit(id: int, outcome: String) -> void:
	# The inherited state machine finishes synchronously. Consume this visit before releasing the actor.
	if id == 0 or id != active_visit_id or observer == null:
		return
	var actor := observer
	var source := ring_origin
	var completed := outcome == "concluída" and playing and observing and ring_result == "pausa final" \
			and ring_deadline <= 0.0 and ring.position.is_equal_approx(slide_goal) \
			and actor.state == &"idle" and actor.horizontal_offset().length() <= ARRIVAL \
			and actor.partnered and actor.available() and not actor.blocked and not actor.is_on_wall()
	if outcome == "concluída" and not completed:
		return
	active_visit_id = 0
	super.end_visit(outcome)

	var interest := interests[actor.actor_id]
	interest.outcome = outcome
	if not completed:
		interest.reason = "visita interrompida"
	elif actor.partnered or not is_finite(actor.remaining):
		interest.reason = "retorno à rotina não confirmado"
	elif active_seconds < interest.next_reinforcement:
		interest.reason = "intervalo de aprendizagem ativo"
	elif interest.weight >= MAX_WEIGHT:
		interest.reason = "limite de interesse atingido"
	else:
		var alpha := 0.10 if source == "jogador" else 0.20
		interest.weight = minf(MAX_WEIGHT, interest.weight + alpha * (1.0 - interest.weight))
		interest.next_reinforcement = active_seconds + REINFORCEMENT_INTERVAL
		interest.reason = "%s · +%.0f%% do saldo" % [source, alpha * 100.0]
