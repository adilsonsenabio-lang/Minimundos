extends RefCounted

const Scorer := preload("res://ai/utility_scorer.gd")
const Action := preload("res://ai/action_candidate.gd")
const Snapshot := preload("res://ai/world_snapshot.gd")
const Memory := preload("res://ai/experience_memory.gd")
const WALK_FATIGUE := 0.055

var fatigue: float
var curiosity: float
var walk_effort := 1.0
var memory := Memory.new()
var scorer: Scorer
var reason := "Observando a clareira"

func _init(id: StringName) -> void:
	scorer = Scorer.new(id.hash())
	fatigue = 0.82 if id == &"princess" else 0.12
	curiosity = 1.0 - fatigue

func advance(state: StringName, delta: float) -> void:
	if state == &"rest":
		fatigue = maxf(0.0, fatigue - delta * 0.075)
		curiosity = minf(1.0, curiosity + delta * 0.065)
	elif state == &"walk":
		fatigue = minf(1.0, fatigue + delta * WALK_FATIGUE * walk_effort)
		curiosity = maxf(0.0, curiosity - delta * 0.045)

func choose(here: Vector2, destination: Vector2) -> Action:
	var needs := {"rest": fatigue, "explore": curiosity}
	var world := Snapshot.new(here, false, {"rest": here, "explore": destination},
			{}, needs, {"rest": 0.5, "explore": 0.5})
	var options: Array[Action] = [Action.new("rest", "rest", 4.0 + 10.0 * fatigue),
			Action.new("explore", "explore", 0.0)]
	var chosen := scorer.choose(world, options, memory, {})
	if chosen != null:
		var label := "cansaço" if chosen.id == "rest" else "curiosidade"
		reason = "%s %d%% · utilidade %.2f" % [label, roundi(needs[chosen.id] * 100), scorer.factors[chosen.id].total]
	return chosen
