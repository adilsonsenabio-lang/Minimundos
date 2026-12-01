extends RefCounted

const Action := preload("res://ai/action_candidate.gd")
const Snapshot := preload("res://ai/world_snapshot.gd")
const Scorer := preload("res://ai/utility_scorer.gd")
const Executor := preload("res://ai/action_executor.gd")
const Memory := preload("res://ai/experience_memory.gd")
const Prefs := preload("res://ai/preference_store.gd")
const NEUTRAL := Prefs.NEUTRAL
signal state_changed
const PROFILES := {
	"Curiosa": {"brincar": 0.45, "explorar": 1.0, "descansar": 0.25},
	"Brincalhona": {"brincar": 1.0, "explorar": 0.45, "descansar": 0.25},
	"Tranquila": {"brincar": 0.35, "explorar": 0.45, "descansar": 1.0},
}
const PLACES := {"bola": Vector2(-2.8, 1.1), "flores": Vector2(1.4, 2.6),
	"borboleta": Vector2(-1.5, -2.7), "sombra": Vector2(2.9, -1.5)}

var actions: Array[Action] = [
	Action.new("bola", "brincar", 2.6), Action.new("flores", "explorar", 2.0),
	Action.new("borboleta", "explorar", 2.8), Action.new("sombra", "descansar", 3.2)]
var places := PLACES.duplicate()
var blocked: Dictionary = {}
var needs := NEUTRAL.duplicate()
var profile := "Curiosa"
var paused := false
var executor := Executor.new()
var memory := Memory.new()
var scorer: Scorer
var preferences := Prefs.new()
var adaptive := true
var invitation_id := 0
var completed := 0
var cancelled := 0


func _init(initial_seed: int = 41) -> void:
	scorer = Scorer.new(initial_seed)
	executor.finished.connect(_finished)


func snapshot() -> Snapshot:
	return Snapshot.new(executor.position, paused, places, blocked, needs, PROFILES[profile])


func step(delta: float) -> void:
	if paused or delta <= 0.0:
		return
	for group: String in needs:
		needs[group] = minf(1.0, float(needs[group]) + delta * 0.033)
	var world := snapshot()
	if executor.active == null:
		var next := scorer.choose(world, actions, memory, preferences.weights if adaptive else {})
		executor.start(next, world)
	executor.step(delta, world)


func invite(id: String) -> bool:
	var world := snapshot()
	for action in actions:
		if id == action.id and action.eligible(world):
			executor.cancel()
			var accepted := executor.start(action, world)
			if accepted and adaptive:
				invitation_id += 1
				preferences.record_explicit_choice(action.category, invitation_id)
				state_changed.emit()
			return accepted
	return false


func _finished(action: Action, success: bool) -> void:
	if success:
		completed += 1
		needs[action.category] = maxf(0.0, float(needs[action.category]) - 0.58)
		memory.completed(action.id)
		state_changed.emit()
	else:
		cancelled += 1
