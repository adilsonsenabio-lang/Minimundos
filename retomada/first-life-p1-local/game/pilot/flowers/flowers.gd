extends "res://pilot/personality/personality.gd"

const FLOWERS_PROFILE := "user://minilife_flowers_v1"
const FLOWERS_RADIUS := 0.65
const FLOWERS_SIGHT := 4.0
const FLOWERS_OBSERVE := 5.0
const FLOWERS_INTERVAL := 8.0

@onready var flowers: StaticBody3D = $FlowerBed
@onready var flower_feedback: Label3D = $FlowerBed/Feedback

var flower_cooldown := RETRY_INTERVAL
var visiting_flowers := false
var flower_result := ""
var last_object := ""
var last_actor := ""
var last_reason := ""
var last_score := 0.0
var request_feedback := ""
var tie_breaker := RandomNumberGenerator.new()

func _init() -> void:
	folder = FLOWERS_PROFILE

func profile_admitted() -> bool:
	var synthetic := OS.get_environment("FLOWERS_TEST_ROOT").replace("\\", "/")
	var roaming := OS.get_environment("APPDATA").replace("\\", "/")
	var local := OS.get_environment("LOCALAPPDATA").replace("\\", "/")
	return not synthetic.is_empty() and roaming == synthetic.path_join("roaming") \
			and local == synthetic.path_join("local") and OS.get_user_data_dir().replace("\\", "/").begins_with(roaming + "/")

func _ready() -> void:
	if not profile_admitted():
		push_error("Flores V1 exige o perfil sintético do roteiro Windows.")
		set_physics_process(false)
		queue_free()
		get_tree().quit(2)
		return
	tie_breaker.seed = 75
	super()

func _physics_process(delta: float) -> void:
	flower_cooldown = maxf(0.0, flower_cooldown - delta)
	super(delta)

func flower_score(actor: Actor, distance: float, _player: bool) -> float:
	return actor.brain.curiosity - distance / (2.0 * FLOWERS_SIGHT)

func choose_environment() -> void:
	var ring_visit: Visit
	var flower_visit: Visit
	if ring_cooldown == 0.0:
		ring_visit = find_visit(ring, OUTER_RADIUS, SIGHT, ring_score, false)
		if ring_visit == null:
			ring_cooldown = RETRY_INTERVAL
	if flower_cooldown == 0.0:
		flower_visit = find_visit(flowers, FLOWERS_RADIUS, FLOWERS_SIGHT, flower_score, false)
		if flower_visit == null:
			flower_cooldown = RETRY_INTERVAL
	var tied := flower_visit != null and ring_visit != null and is_equal_approx(flower_visit.score, ring_visit.score)
	var prefer_flowers := flower_visit != null and (ring_visit == null or flower_visit.score > ring_visit.score)
	if tied:
		prefer_flowers = tie_breaker.randi_range(0, 1) == 0
	if prefer_flowers:
		start_flowers(flower_visit, "empate · sorteio" if tied else "curiosidade / distância")
	elif ring_visit != null:
		start_ring_visit(ring_visit, false)
		if tied:
			last_reason = "empate · sorteio"

func tap_collider(collider: Object) -> void:
	if collider == flowers:
		request_flowers()
		return
	super(collider)

func invite(actor: Actor, player: bool) -> void:
	if not visiting_flowers:
		super(actor, player)

func request_flowers() -> void:
	if observer or phase != &"livre":
		request_feedback = "Flores · pedido indisponível"
		return
	if flower_cooldown > 0.0:
		request_feedback = "Flores · intervalo ativo"
		return
	var visit := find_visit(flowers, FLOWERS_RADIUS, FLOWERS_SIGHT, flower_score, true)
	if visit == null:
		flower_cooldown = RETRY_INTERVAL
		request_feedback = "Flores · sem visitante disponível ou rota segura"
		return
	start_flowers(visit, "pedido do jogador")

func start_ring_visit(visit: Visit, player: bool) -> void:
	super(visit, player)
	record_visit("Argola", visit, "pedido do jogador" if player else "curiosidade / distância / preferência")

func start_flowers(visit: Visit, cause: String) -> void:
	visiting_flowers = true
	reserve_visit(visit)
	record_visit("Flores", visit, cause)
	flower_result = "aproximação"

func record_visit(object: String, visit: Visit, cause: String) -> void:
	last_object = object
	last_actor = "Acácia" if visit.actor.actor_id == &"princess" else "Favo"
	last_reason = cause
	last_score = visit.score
	request_feedback = ""

func update_visit(delta: float) -> void:
	if not visiting_flowers:
		super(delta)
		return
	if observing and observer.horizontal_offset().length() > ARRIVAL:
		end_visit("afastamento da margem")
	elif advance_observation(delta, flowers, FLOWERS_OBSERVE):
		flower_result = "observação"
		flower_feedback.show()

func end_visit(outcome: String) -> void:
	if not visiting_flowers:
		super(outcome)
		return
	release_visit()
	visiting_flowers = false
	flower_feedback.hide()
	flower_result = outcome
	flower_cooldown = FLOWERS_INTERVAL

func _unhandled_key_input(event: InputEvent) -> void:
	if visiting_flowers and event.is_action_pressed("cancel"):
		end_visit("cancelada pelo jogador")
		get_viewport().set_input_as_handled()
