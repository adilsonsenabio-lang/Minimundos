extends "res://pilot/memory/status.gd"

func _process(delta: float) -> void:
	super(delta)
	if elapsed != 0.0 or not pilot.session:
		return
	text += "\nArgola · %s · %s · geração confirmada %d" % [pilot.source, pilot.write_status, pilot.confirmed]
	for actor in pilot.actors:
		var id: StringName = actor.actor_id
		var who := "Acácia" if id == &"princess" else "Favo"
		text += "\n%s · peso %.4f · espera ativa %.1fs" % [who, pilot.interests[id].weight, pilot.remaining_wait(id)]
