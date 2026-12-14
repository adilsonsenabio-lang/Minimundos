extends "res://pilot/social/status.gd"

func _process(delta: float) -> void:
	super(delta)
	if elapsed != 0.0 or not pilot.session:
		return
	if not pilot.last_object.is_empty():
		var result: String = pilot.flower_result if pilot.last_object == "Flores" else pilot.ring_result
		text += "\n%s · %s · %s · %.3f · %s" % [
				pilot.last_object, pilot.last_actor, pilot.last_reason, pilot.last_score, result]
	if not pilot.request_feedback.is_empty():
		text += "\n" + pilot.request_feedback
	text += "\nCompanhia %s / %s · Argola %s / %s" % [
			pilot.session.source, pilot.session.write_status(), pilot.source, pilot.write_status]
	text += "\nPeso / contribuição ao score / espera de aprendizagem"
	for id: StringName in pilot.flower_interests:
		var who := "Acácia" if id == &"princess" else "Favo"
		var social = pilot.session.duo.profiles[id]
		var ring = pilot.interests[id]
		var floral = pilot.flower_interests[id]
		text += "\n%s · Companhia %.2f / %+.3f / %.1fs" % [
				who, social.weight, pilot.session.duo.company_memory(id), social.wait_s]
		text += "\n  Argola %.2f / %+.3f / %.1fs · %s" % [
				ring.weight, pilot.ring_memory(id), pilot.remaining_wait(id), ring.reason]
		text += "\n  %s %.2f / %+.3f / %.1fs · %s · %s" % [
				flower_label(), floral.weight, pilot.flower_memory(id), pilot.flower_wait(id), floral.outcome, floral.reason]

func flower_label() -> String:
	return "Flores (temporária)"
