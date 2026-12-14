extends "res://pilot/social/status.gd"

func _process(delta: float) -> void:
	super(delta)
	if elapsed != 0.0 or not pilot.session:
		return
	if not pilot.last_object.is_empty():
		var visit_result: String = pilot.flower_result if pilot.last_object == "Flores" else pilot.ring_result
		text += "\n%s · %s · %s · %.3f · %s" % [pilot.last_object, pilot.last_actor,
				pilot.last_reason, pilot.last_score, visit_result]
	if not pilot.request_feedback.is_empty():
		text += "\n" + pilot.request_feedback
	var social: Dictionary = pilot.session.duo.profiles
	text += "\nCompanhia %s / %s · %.3f / %.3f" % [
			pilot.session.source, pilot.session.write_status(), social.princess.weight, social.pet.weight]
	text += "\nArgola %s / %s · %.3f / %.3f" % [pilot.source, pilot.write_status,
			pilot.interests[&"princess"].weight, pilot.interests[&"pet"].weight]
