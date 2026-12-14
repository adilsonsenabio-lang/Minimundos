extends "res://pilot/social/social.gd"

const Session := preload("res://pilot/memory/session.gd")
var folder := "user://minilife_duo_v1"
var session: Session
var next_tie := 0

func _ready() -> void:
	session = Session.new(folder)
	for actor in actors:
		actor.brain.memory = session.duo.profiles[actor.actor_id].memory
		actor.connect("individual_completed", _individual_completed)

func _physics_process(delta: float) -> void:
	session.duo.advance(delta)
	super(delta)
	session.poll()

func company_tendency(_id: StringName) -> float:
	return 0.0

func company_score(actor: Actor) -> float:
	return session.duo.score(actor.actor_id, actor.company, company_tendency(actor.actor_id))

func select_initiator() -> Actor:
	var best: Actor
	var highest := 0.72
	for offset in actors.size():
		var actor := actors[(next_tie + offset) % actors.size()]
		if actor.available():
			var value := company_score(actor)
			if value > highest or (value == highest and best == null):
				best = actor
				highest = value
	if best:
		next_tie = (actors.find(best) + 1) % actors.size()
	return best

func eligibility(actor: Actor) -> String:
	if phase != &"livre":
		return "interação em curso"
	if not actor.available():
		return "descanso/cansaço"
	if cooldown > 0.0:
		return "intervalo entre convites"
	if not nearby():
		return "fora de visão"
	if company_score(actor) < 0.72:
		return "abaixo do limiar"
	return "pode convidar"

func _individual_completed(id: StringName, activity: String) -> void:
	deliver(activity, id, "autonomous", "completed", "completed")

func deliver(activity: String, id: String, source: String, outcome: String, cause: String) -> void:
	var duo := session.duo
	if duo.apply(duo.terminal(activity, id, source, outcome, cause)):
		session.queue_state()

func finish(outcome: String, why: String) -> void:
	# Capture before release_partner starts either actor's next individual action.
	var cause := "completed"
	var terminal_outcome := "completed"
	match outcome:
		"conclusão":
			if phase != &"companhia" or deadline <= 0 or deadline > 0.25 or not inviter.partnered or not partner.partnered:
				return
		"recusa":
			if phase != &"convite":
				return
			terminal_outcome = "refused"
			if not inviter.available() or not partner.available():
				cause = "fatigue"
			else:
				cause = "preference_context" if nearby() else "distance"
			if why == "sem caminho seguro":
				cause = "blocked"
		"cancelamento":
			if phase not in [&"aproximação", &"passeio", &"companhia"]:
				return
			terminal_outcome = "cancelled"
			cause = "fatigue"
			if why == "cancelada pelo jogador":
				cause = "other_context"
			elif inviter.blocked or partner.blocked:
				cause = "blocked"
			elif deadline <= 0:
				cause = "timeout"
		_:
			return
	deliver("company", inviter.actor_id, "player" if origin == "jogador" else "autonomous", terminal_outcome, cause)
	super(outcome, why)

func _notification(what: int) -> void:
	super(what)
	if session and what == NOTIFICATION_APPLICATION_PAUSED:
		session.flush()

func _exit_tree() -> void:
	if session:
		session.close()
