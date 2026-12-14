extends "res://pilot/social/status.gd"

func _process(delta: float) -> void:
	super(delta)
	if elapsed != 0.0 or not pilot.session:
		return
	text += "\nScore autônomo: base + memória + tendência = total"
	for actor in pilot.actors:
		var id: StringName = actor.actor_id
		var who := "Acácia" if id == &"princess" else "Favo"
		var distance: float = (actor.position - pilot.ring.position).slide(Vector3.UP).length()
		text += "\n%s · Companhia %s · %s" % [who,
				terms(actor.company, pilot.session.duo.company_memory(id), pilot.company_tendency(id),
						pilot.company_score(actor)), pilot.eligibility(actor)]
		text += "\n    Argola %s · peso %.3f / espera %.1fs" % [
				terms(pilot.ring_base_score(actor, distance), pilot.ring_memory(id), pilot.ring_tendency(id),
						pilot.ring_score(actor, distance, false)), pilot.interests[id].weight, pilot.remaining_wait(id)]
	var social: Dictionary = pilot.session.duo.profiles
	text += "\nPesos sociais %.3f / %.3f · espera %.1fs / %.1fs" % [
			social.princess.weight, social.pet.weight, social.princess.wait_s, social.pet.wait_s]
	text += "\nSocial · %s / %s · Argola · %s / %s" % [
			pilot.session.source, pilot.session.write_status(), pilot.source, pilot.write_status]
	text += "\nArgola · %s" % (pilot.ring_result if not pilot.ring_result.is_empty() else "—")

func terms(base: float, memory: float, tendency: float, total: float) -> String:
	return "%.3f %+.3f %+.3f = %.3f" % [base, memory, tendency, total]
