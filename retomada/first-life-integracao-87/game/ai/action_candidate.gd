extends RefCounted

const Snapshot := preload("res://ai/world_snapshot.gd")

var id: String
var category: String
var duration: float


func _init(action_id: String, group: String, seconds: float) -> void:
	id = action_id
	category = group
	duration = seconds


func eligible(world: Snapshot) -> bool:
	return world.can_visit(id)
