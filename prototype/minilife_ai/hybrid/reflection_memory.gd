extends RefCounted

const Routine := preload("res://hybrid/routine.gd")

var path: String


func _init(filename: String = "user://hybrid_reflection.json") -> void:
	path = ProjectSettings.globalize_path(filename)


func _read(filename: String) -> Dictionary:
	var file := FileAccess.open(filename, FileAccess.READ)
	if file == null or file.get_length() > Routine.MAX_BYTES:
		return {}
	return Routine.parse(file.get_as_text())


func load_last() -> Dictionary:
	for suffix: String in ["", ".pending", ".bak"]:
		var record := _read(path + suffix)
		if not record.is_empty():
			return record
	return {}


func save_last(record: Dictionary) -> Error:
	var json := JSON.stringify(record)
	if Routine.parse(json).is_empty():
		return ERR_INVALID_DATA
	var pending := path + ".pending"
	if _read(path).is_empty() and not _read(pending).is_empty():
		var recovered := DirAccess.copy_absolute(pending, path + ".bak")
		if recovered != OK:
			return recovered
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored := file.store_string(json)
	file.flush()
	var error := file.get_error()
	file.close()
	if not stored or error != OK or _read(pending).is_empty():
		return ERR_FILE_CANT_WRITE
	if not _read(path).is_empty():
		var rotated := DirAccess.rename_absolute(path, path + ".bak")
		if rotated != OK:
			return rotated
	return DirAccess.rename_absolute(pending, path)


func clear() -> Error:
	for suffix: String in ["", ".bak", ".pending"]:
		var filename := path + suffix
		if FileAccess.file_exists(filename):
			var result := DirAccess.remove_absolute(filename)
			if result != OK:
				return result
	return OK
