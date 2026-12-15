extends RefCounted

const IslandActor := preload("res://world/island_actor.gd")
const INPUT_WINDOW := 6.0
const BALL_CLEARANCE := 0.045
const MIN_RETURN := 0.10

var life: Node
var button: Button
var actor: IslandActor
var request_id := 0
var toy := ""
var deadline := 0.0
var pressed := false
var returning := false
var autonomous_revisit := false
const REVISIT_INPUT_WINDOW := 2.0
var start_gap := 0.0

func _init(runtime: Node, action_button: Button) -> void:
	life = runtime
	button = action_button
	button.pressed.connect(queue_action)
	life.interaction_finished.connect(on_terminal)

func active() -> bool:
	return request_id != 0 or autonomous_revisit

func begin(id: String, visitor: IslandActor, serial: int) -> void:
	toy = id
	actor = visitor
	request_id = serial
	button.text = "Devolver a bola" if toy == "ball" else "Deslizar a argola"

func begin_revisit(visitor: IslandActor) -> void:
	begin("ring", visitor, 0)
	autonomous_revisit = true

func queue_action() -> void:
	if button.visible:
		pressed = true

func take_action() -> bool:
	var queued := pressed
	pressed = false
	return queued

func clear() -> void:
	if deadline > 0.0 and toy == "ball" and actor.state == &"idle" and actor.activity.is_empty() and not actor.partnered:
		actor.remaining = IslandActor.RETRY_DELAY
	actor = null
	autonomous_revisit = false
	request_id = 0
	toy = ""
	deadline = 0.0
	pressed = false
	returning = false
	button.hide()

func on_terminal(event: Dictionary) -> void:
	if autonomous_revisit:
		if event.get("id") == "ring" and event.get("actor") == actor.actor_id and event.get("origin") == "autonomous":
			clear()
		return
	if not active() or event.request_id != request_id:
		return
	if toy == "ball" and event.outcome == "completed" and event.cause == "ball_contact" and ready_for_ball():
		deadline = life.active_seconds + INPUT_WINDOW
		actor.remaining = INPUT_WINDOW + IslandActor.RETRY_DELAY
	else:
		clear()

func ready_for_ball() -> bool:
	return actor.state == &"idle" and actor.activity.is_empty() and actor.available() and not actor.partnered

func holds_ball_turn(visitor: IslandActor) -> bool:
	return toy == "ball" and deadline > 0.0 and actor == visitor

func cancel_ball() -> bool:
	if not holds_ball_turn(actor):
		return false
	if returning:
		life.ball_motion = Vector3.ZERO
	clear()
	return true

func update_ball(path_clear: bool) -> void:
	if toy != "ball" or deadline == 0.0:
		return
	if not ready_for_ball():
		cancel_ball()
		return
	if returning:
		if not path_clear:
			clear()
		elif life.ball_motion.is_zero_approx():
			var gain := start_gap - ball_gap()
			clear()
			if gain >= MIN_RETURN:
				life.show_message("Bola devolvida!")
		return
	if life.active_seconds >= deadline:
		clear()
		return
	if not life.ball_motion.is_zero_approx():
		return
	var offset := IslandActor.flat(actor.position - life.ball.position)
	var space: float = offset.length() - actor.body.radius - life.BALL_RADIUS - BALL_CLEARANCE
	var step := offset.limit_length(clampf(space, 0.0, 1.50))
	if step.length() <= MIN_RETURN + 0.01 or not life.ball_step_safe(step):
		clear()
		return
	button.visible = not life.invite_picker.visible
	if not take_action() or not button.visible:
		return
	# Leave room for the final discrete physics step at the configured tick rate.
	var tick := 1.0 / Engine.physics_ticks_per_second
	var friction: float = life.BALL_DECELERATION
	var speed := sqrt(2.0 * friction * step.length() + pow(friction * tick, 2)) - friction * tick
	start_gap = offset.length()
	life.ball_motion = step.normalized() * speed
	actor.remaining = speed / friction + IslandActor.RETRY_DELAY
	returning = true
	button.hide()

func ball_gap() -> float:
	return IslandActor.flat(actor.position - life.ball.position).length()

func waits_for_ring() -> bool:
	return toy == "ring" and life.observer == actor and life.observing and not life.playing and not life.visiting_flowers

func update_ring(delta: float) -> void:
	if actor.blocked or actor.is_on_wall():
		life.end_visit("caminho ocupado")
	elif not actor.available():
		life.end_visit("pausa para descansar")
	else:
		if deadline == 0.0:
			deadline = life.active_seconds + (REVISIT_INPUT_WINDOW if autonomous_revisit else INPUT_WINDOW)
		if life.active_seconds >= deadline:
			if autonomous_revisit:
				take_action()
				button.hide()
				life.begin_slide()
			else:
				life.end_visit("prazo esgotado")
			return
		actor.face(life.ring, delta)
		button.visible = not life.invite_picker.visible
		if take_action() and button.visible:
			button.hide()
			life.begin_slide()
