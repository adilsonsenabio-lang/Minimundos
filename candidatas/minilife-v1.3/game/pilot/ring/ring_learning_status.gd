extends "res://pilot/memory/status.gd"

func _process(delta: float) -> void:
	super(delta)
	if elapsed != 0.0 or not pilot.session:
		return
	text += "\nArgola · interesse ambiental em sessão · %s" % (pilot.ring_result if not pilot.ring_result.is_empty() else "—")
	for actor in pilot.actors:
		var interest: RefCounted = pilot.interests[actor.actor_id]
		var who := "Acácia" if actor.actor_id == &"princess" else "Favo"
		text += "\n%s · peso %.3f · último resultado %s · %s" % [who, interest.weight, interest.outcome, interest.reason]
