extends RefCounted

const Action := preload("res://ai/action_candidate.gd")
const Snapshot := preload("res://ai/world_snapshot.gd")
const Memory := preload("res://ai/experience_memory.gd")

var random := RandomNumberGenerator.new()
var factors: Dictionary = {}


func _init(initial_seed: int) -> void:
	random.seed = initial_seed


func choose(world: Snapshot, candidates: Array[Action], memory: Memory, weights: Dictionary) -> Action:
	factors.clear()
	var best := -1.0
	var tied: Array[Action] = []
	for candidate in candidates:
		if not candidate.eligible(world):
			continue
		var group := candidate.category
		var fit := 0.72 * float(world.needs[group]) + 0.28 * float(world.affinities[group])
		var novelty := memory.novelty(candidate.id)
		var distance := world.position.distance_to(world.positions[candidate.id])
		var access := 1.0 - clampf(distance / Snapshot.SIGHT, 0.0, 1.0)
		var weight := float(weights.get(group, 0.5))
		var total := clampf(0.40 * fit + 0.25 * novelty + 0.20 * access + 0.15 * weight, 0.0, 1.0)
		factors[candidate.id] = {"fit": fit, "novelty": novelty, "access": access, "weight": weight, "total": total}
		if total > best:
			best = total
			tied.clear()
		if total == best:
			tied.append(candidate)
	if tied.is_empty():
		return null
	tied.sort_custom(func(a: Action, b: Action) -> bool: return a.id < b.id)
	return tied[random.randi_range(0, tied.size() - 1)]
