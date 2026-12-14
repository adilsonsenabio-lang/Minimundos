extends "res://pilot/lab/diagnostic.gd"

func _process(delta: float) -> void:
	super(delta)
	if elapsed != 0.0:
		return
	var pair := "—"
	if pilot.inviter:
		pair = "%s → %s" % [pilot.inviter.name, pilot.partner.name]
	text += "\n%s · %s · %s · %s" % [pair, pilot.phase, pilot.reason, pilot.result]
