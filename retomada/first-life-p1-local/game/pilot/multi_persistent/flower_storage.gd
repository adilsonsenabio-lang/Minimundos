extends "res://pilot/ring/environmental_storage.gd"

func _init(folder: String) -> void:
	super(folder)
	object_key = "flowers"
	envelope = "flower_memory"
	path = directory.path_join("flower_memory.json")
	lock_path = directory.path_join("flower_writer.lock")
