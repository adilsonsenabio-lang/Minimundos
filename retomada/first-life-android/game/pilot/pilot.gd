extends Node3D

func _notification(what: int) -> void:
	if OS.get_name() == "Android" and is_inside_tree():
		if what == NOTIFICATION_APPLICATION_PAUSED:
			get_tree().paused = true
		elif what == NOTIFICATION_APPLICATION_RESUMED:
			get_tree().paused = false
