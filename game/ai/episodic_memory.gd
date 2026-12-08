extends RefCounted

const CAPACITY := 32
const RECENT := 4
const MAX_CONTEXT := 0.02

enum Outcome {COMPLETED, INTERRUPTED, REFUSED}

class Episode:
	var order: int
	var action: StringName
	var target: StringName
	var outcome: Outcome
	var requested: bool

	func _init(index: int, action_id: StringName, target_id: StringName, result: Outcome, by_request: bool) -> void:
		order = index
		action = action_id
		target = target_id
		outcome = result
		requested = by_request

var _episodes: Array[Episode] = []
var _order := 0

func remember(action: StringName, target: StringName, outcome: Outcome, requested: bool) -> void:
	_order += 1
	if _episodes.size() == CAPACITY:
		_episodes.pop_front()
	_episodes.append(Episode.new(_order, action, target, outcome, requested))

func count() -> int:
	return _episodes.size()

func latest() -> Episode:
	return null if _episodes.is_empty() else _episodes[-1]

func familiarity(action: StringName, target: StringName) -> float:
	for age in mini(RECENT, _episodes.size()):
		var episode := _episodes[-1 - age]
		if episode.action == action and episode.target == target and episode.outcome == Outcome.COMPLETED:
			return -MAX_CONTEXT * float(RECENT - age) / RECENT
	return 0.0

func snapshot() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for episode in _episodes:
		rows.append({"order": episode.order, "action": String(episode.action), "target": String(episode.target),
				"outcome": int(episode.outcome), "requested": episode.requested})
	return rows

func restore(restored: Array[Episode]) -> void:
	_episodes.assign(restored)
	_order = _episodes.back().order if not _episodes.is_empty() else 0
