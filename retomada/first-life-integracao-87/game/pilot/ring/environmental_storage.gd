extends "res://pilot/memory/storage.gd"

var object_key := "ring"

func _init(folder: String) -> void:
	super(folder)
	envelope = "environmental_memory"
	path = directory.path_join("environmental_memory.json")
	lock_path = directory.path_join("environmental_writer.lock")

func valid_document(doc: Variant) -> bool:
	if not Duo.keys(doc, [envelope]):
		return false
	var data: Variant = doc[envelope]
	if not Duo.keys(data, ["version", "generation", object_key]):
		return false
	if not Duo.integer(data.version, 1) or data.version != 1 or not Duo.integer(data.generation, Duo.LIMIT):
		return false
	if not Duo.keys(data[object_key], Duo.IDS):
		return false
	for id: String in Duo.IDS:
		var actor: Variant = data[object_key][id]
		if not Duo.keys(actor, ["weight", "wait_s"]):
			return false
		if not Duo.number(actor.weight, 0.50, 0.85) or not Duo.number(actor.wait_s, 0, 30):
			return false
	return true
