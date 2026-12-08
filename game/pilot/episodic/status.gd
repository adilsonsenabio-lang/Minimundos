extends "res://pilot/multi_persistent/status.gd"

const Pilot := preload("res://pilot/episodic/episodic.gd")
const Action := {&"rest": "descanso", &"explore": "exploração", &"company": "companhia", &"visit": "visita"}
const Target := {&"ring": "argola", &"flowers": "flores", &"princess": "Acácia", &"pet": "Favo"}
const Result := ["concluído", "interrompido", "recusado"]

func _process(delta: float) -> void:
	super(delta)
	if elapsed != 0.0 or not pilot.floral:
		return
	text += "\nEpisódios: %s · Gravação: %s" % [pilot.episode_source, pilot.episode_write_status()]
	for id: StringName in pilot.episodes:
		var memory: Pilot.Memory = pilot.episodes[id]
		var last := memory.latest()
		var description := "sem episódios"
		if last:
			var action: String = Target[last.target] if last.action == &"visit" else Action[last.action]
			description = "%s %s" % [action, Result[last.outcome]]
		text += "\n%s %d/%d · %s · %+.3f/%+.3f" % [
				Target[id], memory.count(), Pilot.Memory.CAPACITY, description,
				memory.familiarity(&"visit", &"ring"), memory.familiarity(&"visit", &"flowers")]
