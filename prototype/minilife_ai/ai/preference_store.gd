extends RefCounted

const NEUTRAL := {"brincar": 0.5, "explorar": 0.5, "descansar": 0.5}
var weights := NEUTRAL.duplicate()
var last_event := 0


func record_explicit_choice(category: String, event_id: int) -> bool:
	# O emissor local numera confirmações em ordem. Um inteiro basta para deduplicar.
	if not weights.has(category) or event_id <= last_event:
		return false
	last_event = event_id
	for group: String in weights:
		var weight: float = weights[group]
		if group == category:
			weights[group] = weight + 0.25 * (1.0 - weight)
		else:
			weights[group] = 0.5 + 0.9 * (weight - 0.5)
	return true


func reset() -> void:
	weights = NEUTRAL.duplicate()


static func valid_weights(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	for key: Variant in raw:
		var value: Variant = raw[key]
		if not NEUTRAL.has(key) or not (value is float or value is int):
			return false
		if not is_finite(value) or value < 0.0 or value > 1.0:
			return false
	return true


func restore(raw: Dictionary) -> bool:
	if not valid_weights(raw):
		return false
	reset()
	for group: String in raw:
		weights[group] = float(raw[group])
	return true
