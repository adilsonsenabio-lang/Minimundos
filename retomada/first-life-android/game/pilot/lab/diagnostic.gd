extends Label

@onready var pilot := get_node("../..")
var elapsed := 1.0

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < 0.2:
		return
	elapsed = 0.0
	var lines := PackedStringArray()
	for actor in [pilot.get_node("Acacia"), pilot.get_node("Favo")]:
		var action: String = {&"idle": "observando", &"walk": "explorando", &"rest": "descansando"}[actor.state]
		var who := "Acácia" if actor.actor_id == &"princess" else "Favo"
		lines.append("%s · %s · %s" % [who, action, actor.brain.reason])
	text = "\n".join(lines)
