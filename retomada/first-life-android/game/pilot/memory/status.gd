extends "res://pilot/social/status.gd"

func _process(delta: float) -> void:
	super(delta)
	if elapsed != 0.0 or not pilot.session:
		return
	var session = pilot.session
	for actor in pilot.actors:
		var id: String = actor.actor_id
		var p = session.duo.profiles[id]
		var name_label := "Acácia" if id == "princess" else "Favo"
		text += "\n%s · companhia %.2f · peso %.3f · novidade %.2f · score %.3f · %s" % [
				name_label, actor.company, p.weight, p.memory.novelty("company"),
				session.duo.score(id, actor.company), pilot.eligibility(actor)]
		text += "\n    %s · espera %.1fs · concluiu %d / recusas %d / cancelou %d" % [
				p.reason, p.wait_s, p.counts.completed, p.counts.refused, p.counts.cancelled]
	text += "\nMemória · %s · %s · geração confirmada %d · sequência %d" % [
			session.source, session.write_status(), session.confirmed, session.duo.last_seq]
	if session.duo.last_seq == session.duo.LIMIT:
		text += " · limite de sequência"
