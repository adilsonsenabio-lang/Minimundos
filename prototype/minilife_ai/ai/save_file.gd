extends RefCounted

const Prefs := preload("res://ai/preference_store.gd")
const Model := preload("res://ai/garden_model.gd")
const Memory := preload("res://ai/experience_memory.gd")
const MAX_BYTES := 65536
const VERSION := 1

var path: String


func _init(filename: String) -> void:
	path = ProjectSettings.globalize_path(filename)


static func whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and floor(value) == value


static func valid_section(data: Variant) -> bool:
	if not data is Dictionary or not whole(data.get("version")) or data.version != VERSION:
		return false
	for key: Variant in data:
		if key not in ["version", "weights", "experiences"]:
			return false
	if not Prefs.valid_weights(data.get("weights", {})):
		return false
	var ages: Variant = data.get("experiences", {})
	if not ages is Dictionary:
		return false
	for id: Variant in ages:
		if not Model.PLACES.has(id) or not whole(ages[id]) or ages[id] < 0 or ages[id] >= Memory.HORIZON:
			return false
	return true


func inspect_file(filename: String) -> Dictionary:
	if not FileAccess.file_exists(filename):
		return {"state": "missing"}
	var file := FileAccess.open(filename, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {"state": "protected"}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {"state": "invalid"}
	var data: Variant = json.data.get("minilife")
	if data is Dictionary and whole(data.get("version")) and data.version != VERSION:
		return {"state": "protected"}
	if not valid_section(data):
		return {"state": "invalid"}
	return {"state": "valid", "document": json.data}


func load_local() -> Dictionary:
	var main := inspect_file(path)
	if main.state == "valid":
		return {"source": "principal", "writable": true, "document": main.document}
	if main.state == "protected":
		return {"source": "versão ou arquivo protegido", "writable": false, "document": {}}
	for suffix: String in [".pending", ".bak"]:
		var copy := inspect_file(path + suffix)
		if copy.state == "valid":
			return {"source": "recuperado " + suffix, "writable": true, "document": copy.document}
		if copy.state == "protected":
			return {"source": "cópia protegida", "writable": false, "document": {}}
	return {"source": "novo" if main.state == "missing" else "original inválido preservado",
		"writable": true, "document": {}}


func write_local(document: Dictionary) -> Error:
	if not valid_section(document.get("minilife")):
		return ERR_INVALID_DATA
	var expected := JSON.stringify(document, "", true, true)
	if expected.to_utf8_buffer().size() > MAX_BYTES:
		return ERR_OUT_OF_MEMORY
	var main := inspect_file(path)
	if main.state == "protected":
		return ERR_UNAVAILABLE
	# Preserva a única geração válida antes de reutilizar o temporário.
	if main.state != "valid" and inspect_file(path + ".pending").state == "valid":
		var recovery := DirAccess.copy_absolute(path + ".pending", path + ".bak")
		if recovery != OK:
			return recovery
	var file := FileAccess.open(path + ".pending", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored := file.store_string(expected)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if not stored or write_error != OK or inspect_file(path + ".pending").state != "valid":
		return ERR_FILE_CANT_WRITE
	if main.state != "missing":
		var destination := path + (".bak" if main.state == "valid" else ".rejected")
		if main.state == "invalid":
			var rejected := destination
			var index := 1
			while FileAccess.file_exists(destination) or DirAccess.dir_exists_absolute(destination):
				destination = "%s.%d" % [rejected, index]
				index += 1
		var rotated := DirAccess.rename_absolute(path, destination)
		if rotated != OK:
			return rotated
	return DirAccess.rename_absolute(path + ".pending", path)
