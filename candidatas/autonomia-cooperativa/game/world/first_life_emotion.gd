extends RefCounted

const DECAY_PER_SECOND := 0.05
const REACTIONS := {
	"ball": ["ball_contact", "Alegria", 0.55],
	"puddle": ["observed_dry_bank", "Curiosidade", 0.40],
	"flowers": ["concluída", "Encanto", 0.45],
	"company": ["passearam juntos", "Aconchego", 0.50],
	"rest": ["completed", "Tranquilidade", 0.35],
}

var _actor_id: StringName
var _emotion := "Neutra"
var _intensity := 0.0
var _last_event: Dictionary = {}


func _init(actor_id: StringName) -> void:
	_actor_id = actor_id


func record(event: Dictionary) -> void:
	if event.actor != _actor_id or event.outcome != "completed" \
			or event.serial <= _last_event.get("serial", 0):
		return
	var reaction: Array = REACTIONS.get(event.id, [])
	if event.id == "ring" and event.get("shared_ring", false) and event.origin == "player" and _actor_id == &"pet":
		reaction = ["concluída", "Alegria", 0.40]
	if reaction.is_empty() or event.cause != reaction[0]:
		return
	if _emotion != reaction[1]:
		_intensity = 0.0
	_emotion = reaction[1]
	_intensity = minf(1.0, _intensity + reaction[2])
	_last_event = event.duplicate()


func advance(active_delta: float) -> void:
	_intensity = move_toward(_intensity, 0.0, active_delta * DECAY_PER_SECOND)
	if _intensity == 0.0:
		_emotion = "Neutra"


func snapshot() -> Dictionary:
	return {"actor": _actor_id, "emotion": _emotion, "intensity": _intensity,
		"event": _last_event.duplicate()}
