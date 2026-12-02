extends RefCounted

const Model := preload("res://ai/garden_model.gd")
const MAX_BYTES := 512
const CATEGORIES := {
	"bola": "brincar", "flores": "explorar", "borboleta": "explorar", "sombra": "descansar"
}
const REASONS := ["variedade", "descanso", "preferencia"]


static func facts(model: Model) -> Dictionary:
	var world := model.snapshot()
	var eligible: Array[String] = []
	for action in model.actions:
		if action.eligible(world) and (world.needs.descansar < 0.8 or action.category == "descansar"):
			eligible.append(action.id)
	return {"schema": 1, "eligible": eligible, "needs": world.needs.duplicate(),
		"preferences": model.preferences.weights.duplicate()}


static func local_facts(model: Model) -> Dictionary:
	var data := facts(model)
	var eligible: Array[String] = []
	var categories := {}
	var ages := {}
	for target: String in CATEGORIES:
		if target in data.eligible:
			eligible.append(target)
			categories[target] = CATEGORIES[target]
			if model.memory.ages.has(target):
				ages[target] = model.memory.ages[target]
	return {"schema": 1, "eligible": eligible, "categories": categories,
		"needs": {"brincar": data.needs.brincar, "explorar": data.needs.explorar,
			"descansar": data.needs.descansar},
		"preferences": {"brincar": data.preferences.brincar, "explorar": data.preferences.explorar,
			"descansar": data.preferences.descansar}, "recent_completion_ages": ages}


static func output_schema(eligible: Array) -> Dictionary:
	return {
		"type": "object", "additionalProperties": false,
		"required": ["schema", "target", "reason", "boost", "ttl"],
		"properties": {
			"schema": {"type": "integer", "enum": [1]},
			"target": {"type": "string", "enum": eligible},
			"reason": {"type": "string", "enum": REASONS},
			"boost": {"type": "number", "exclusiveMinimum": 0, "maximum": 0.05},
			"ttl": {"type": "integer", "minimum": 1, "maximum": 120},
		},
	}


static func matches_local_facts(proposal: Dictionary, data: Dictionary) -> bool:
	var target: String = proposal.target
	if target not in data.eligible:
		return false
	if proposal.reason == "preferencia":
		return data.preferences[CATEGORIES[target]] > Model.NEUTRAL[CATEGORIES[target]]
	if proposal.reason == "variedade":
		return data.recent_completion_ages.get(target, 1) > 0
	return true


static func parse(payload: String) -> Dictionary:
	if payload.to_utf8_buffer().size() > MAX_BYTES:
		return {}
	# Engine JSON accepts some nonstandard syntax. This contract only needs
	# flat enum strings and numbers, so constrain syntax before interpreting it.
	var scalar := RegEx.new()
	var member := '"[a-z]+"\\s*:\\s*(?:"[a-z]+"|(?:0|[1-9][0-9]*)(?:\\.[0-9]+)?)\\s*'
	scalar.compile('^\\s*\\{\\s*(?:%s,\\s*){4}%s\\}\\s*$' % [member, member])
	if scalar.search(payload) == null:
		return {}
	var parser := JSON.new()
	if parser.parse(payload) != OK:
		return {}
	var result: Variant = parser.data
	if not result is Dictionary or result.size() != 5:
		return {}
	var schema: Variant = result.get("schema")
	var target: Variant = result.get("target")
	var reason: Variant = result.get("reason")
	var boost: Variant = result.get("boost")
	var ttl: Variant = result.get("ttl")
	if not _number(schema) or schema != 1 or not target is String or not CATEGORIES.has(target) \
			or not reason is String or reason not in REASONS:
		return {}
	if not _number(boost) or boost <= 0.0 or boost > 0.05 \
			or not _number(ttl) or ttl != floorf(ttl) or ttl < 1 or ttl > 120:
		return {}
	if reason == "descanso" and CATEGORIES[target] != "descansar":
		return {}
	return {"schema": 1, "target": target, "reason": reason, "boost": float(boost), "ttl": int(ttl)}


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)
