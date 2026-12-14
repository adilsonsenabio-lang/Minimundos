extends "res://pilot/multi_interest/status.gd"

func flower_label() -> String:
	return "Flores (RAM)"

func _process(delta: float) -> void:
	super(delta)
	if elapsed == 0.0 and pilot.floral:
		var dirty := " · alteração em RAM" if pilot.snapshot_flowers() != pilot.last_flowers else ""
		text += "\nFlores · %s · %s · geração confirmada %d%s" % [
				pilot.flower_source, pilot.flower_status, pilot.flower_generation, dirty]
