extends RefCounted

const Memory := preload("res://ai/episodic_memory.gd")
const FILE_NAME := "episodic_memory.json"
const SCHEMA := 1
const MAX_BYTES := 32768
const MAX_ORDER := 9007199254740990

var path: String
var compatible := true

func _init(folder: String) -> void:
	path = ProjectSettings.globalize_path(folder).path_join(FILE_NAME)

func restore(memories: Dictionary[StringName, Memory]) -> String:
	if not FileAccess.file_exists(path):
		return "novo"
	var input := FileAccess.open(path, FileAccess.READ)
	if input == null:
		compatible = false
		return "leitura indisponível"
	if input.get_length() > MAX_BYTES:
		return "arquivo inválido"
	var doc: Variant = JSON.parse_string(input.get_as_text())
	if not doc is Dictionary or not _integer(doc.get("version"), 1, MAX_ORDER):
		return "arquivo inválido"
	if int(doc.version) != SCHEMA:
		compatible = false
		return "versão incompatível"
	var actors: Variant = doc.get("actors")
	if not actors is Dictionary or actors.size() != memories.size():
		return "arquivo inválido"
	var validated := {}
	for id: StringName in memories:
		var rows: Variant = actors.get(String(id))
		if not rows is Array or rows.size() > Memory.CAPACITY:
			return "arquivo inválido"
		var normalized: Array[Memory.Episode] = []
		var previous := 0
		for row: Variant in rows:
			if not row is Dictionary or not _integer(row.get("order"), 1, MAX_ORDER) \
					or not _integer(row.get("outcome"), 0, 2) or not row.get("requested") is bool:
				return "arquivo inválido"
			var order := int(row.order)
			var action: Variant = row.get("action")
			var target: Variant = row.get("target")
			if (previous != 0 and order != previous + 1) or not action is String or not target is String:
				return "arquivo inválido"
			var result := int(row.outcome) as Memory.Outcome
			if not _event_is_valid(id, action, target, result, row.requested):
				return "arquivo inválido"
			normalized.append(Memory.Episode.new(order, StringName(action), StringName(target), result, row.requested))
			previous = order
		validated[id] = normalized
	for id: StringName in memories:
		memories[id].restore(validated[id])
	return "principal"

static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) \
			and value >= minimum and value <= maximum and value == floor(value)

static func _event_is_valid(id: StringName, action: String, target: String, result: int, requested: bool) -> bool:
	match action:
		"rest", "explore":
			return target.is_empty() and result == Memory.Outcome.COMPLETED and not requested
		"company":
			return target == ("pet" if id == &"princess" else "princess")
		"visit":
			return target in ["ring", "flowers"] and result != Memory.Outcome.REFUSED
	return false

func snapshot_payload(memories: Dictionary[StringName, Memory]) -> String:
	var actors := {}
	for id: StringName in memories:
		actors[String(id)] = memories[id].snapshot()
	return JSON.stringify({"version": SCHEMA, "actors": actors})

# Worker receives a detached String. Compatible and path are immutable after restore.
func save_payload(data: String) -> Error:
	if not compatible:
		return ERR_UNAVAILABLE
	if data.to_utf8_buffer().size() > MAX_BYTES:
		return ERR_INVALID_DATA
	var temporary := path + ".tmp"
	var out := FileAccess.open(temporary, FileAccess.WRITE)
	if out == null:
		return FileAccess.get_open_error()
	var stored := out.store_string(data)
	out.flush()
	var result := out.get_error()
	out.close()
	if not stored or result != OK:
		return result if result != OK else ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temporary, path)
