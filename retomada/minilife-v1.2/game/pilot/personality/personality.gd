extends "res://pilot/ring/ring_persistent.gd"

const PERSONALITY_PROFILE := "user://minilife_personality_v1"

class Personality:
	var company: float
	var ring: float

	func _init(company_bias: float, ring_bias: float) -> void:
		company = company_bias
		ring = ring_bias

var personalities: Dictionary[StringName, Personality] = {
	&"princess": Personality.new(0.03, 0.0),
	&"pet": Personality.new(0.0, 0.03),
}

func _init() -> void:
	folder = PERSONALITY_PROFILE

func company_tendency(id: StringName) -> float:
	return personalities[id].company

func ring_tendency(id: StringName) -> float:
	return personalities[id].ring
