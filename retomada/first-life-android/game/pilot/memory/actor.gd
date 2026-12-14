extends "res://pilot/social/social_actor.gd"

signal individual_completed(id: StringName, activity: String)

func completed_individual(activity: String) -> void:
	if partnered:
		return
	if activity == "rest" and state == &"rest" and remaining <= 0.0:
		individual_completed.emit(actor_id, activity)
	elif activity == "explore" and state == &"walk" and remaining > 0.0 and not is_on_wall() and horizontal_offset().length() < 0.10:
		individual_completed.emit(actor_id, activity)
