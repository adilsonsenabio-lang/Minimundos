extends RefCounted

const Duo := preload("res://pilot/memory/duo.gd")
const MAX_BYTES := 65536
const COPIES := ["", ".pending", ".bak"]
var envelope := "minilife_duo"
var directory: String
var path: String
var lock_path: String
var owns_lock := false

func _init(folder: String) -> void:
	directory = ProjectSettings.globalize_path(folder)
	path = directory.path_join("memory.json")
	lock_path = directory.path_join("writer.lock")

var delegated_lock := false

func acquire(profile_writer: int = -1) -> bool:
	if profile_writer >= 0:
		delegated_lock = true
		owns_lock = profile_writer == 1
		return owns_lock
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	# A single CreateDirectory operation claims the namespace, including on Windows.
	owns_lock = DirAccess.make_dir_absolute(lock_path) == OK
	return owns_lock

func release() -> Error:
	if not owns_lock:
		return OK
	owns_lock = false
	return OK if delegated_lock else DirAccess.remove_absolute(lock_path)

func inspect(filename: String, expected_bytes := PackedByteArray()) -> Dictionary:
	var dir := DirAccess.open(directory)
	if dir == null or dir.is_link(filename.get_file()) or DirAccess.dir_exists_absolute(filename):
		return {"state": "protected"}
	var file := FileAccess.open(filename, FileAccess.READ)
	if file == null:
		# Some backends return FILE_NOT_FOUND for access failures. Confirm absence
		# against the directory listing before treating that name as available.
		var err := FileAccess.get_open_error()
		dir.include_hidden = true
		if err == ERR_FILE_NOT_FOUND and not dir.get_files().has(filename.get_file()):
			return {"state": "missing"}
		return {"state": "protected"}
	if file.get_length() > MAX_BYTES or FileAccess.get_read_only_attribute(filename):
		return {"state": "protected"}
	var length := file.get_length()
	var bytes := file.get_buffer(length)
	if bytes.size() != length or file.get_error() not in [OK, ERR_FILE_EOF]:
		return {"state": "protected"}
	if not expected_bytes.is_empty() and bytes != expected_bytes:
		return {"state": "invalid"}
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK:
		return {"state": "invalid"}
	var doc: Variant = json.data
	if doc is Dictionary and doc.get(envelope) is Dictionary:
		var version: Variant = doc[envelope].get("version")
		if doc[envelope].has("version") and (not Duo.integer(version, 1) or version != 1):
			return {"state": "protected"}
	if not valid_document(doc):
		return {"state": "invalid"}
	return {"state": "valid", "doc": doc}

func valid_document(doc: Variant) -> bool:
	return Duo.valid(doc)

func scan() -> Dictionary:
	var copies := {}
	for suffix: String in COPIES:
		copies[suffix] = inspect(path + suffix)
	return copies

func choose(copies: Dictionary) -> Dictionary:
	for copy: Dictionary in copies.values():
		if copy.state == "protected":
			return {"source": "protegido · acesso, tamanho ou versão", "writable": false}
	var best := ""
	for suffix: String in COPIES:
		if copies[suffix].state != "valid":
			continue
		if suffix.is_empty():
			return {"source": "principal", "writable": true, "suffix": suffix, "doc": copies[suffix].doc}
		if best.is_empty() or copies[suffix].doc[envelope].generation > copies[best].doc[envelope].generation:
			best = suffix
	if not best.is_empty():
		return {"source": "recuperado " + best, "writable": true, "suffix": best, "doc": copies[best].doc}
	for copy: Dictionary in copies.values():
		if copy.state != "missing":
			return {"source": "protegido · cópias inválidas", "writable": false}
	return {"source": "novo", "writable": true}

func quarantine(filename: String) -> Error:
	var dir := DirAccess.open(directory)
	if dir == null:
		return ERR_CANT_OPEN
	var destination := filename + ".rejected"
	var index := 0
	while FileAccess.file_exists(destination) or DirAccess.dir_exists_absolute(destination) or dir.is_link(destination.get_file()):
		index += 1
		destination = "%s.rejected.%d" % [filename, index]
	return DirAccess.rename_absolute(filename, destination)

func write_local(doc: Dictionary) -> Error:
	if not owns_lock or not valid_document(doc):
		return ERR_INVALID_DATA
	var copies := scan()
	var current := choose(copies)
	if not current.writable:
		return ERR_FILE_NO_PERMISSION
	if current.has("doc") and doc[envelope].generation <= current.doc[envelope].generation:
		return ERR_INVALID_DATA
	for suffix: String in COPIES:
		if copies[suffix].state == "invalid":
			var moved := quarantine(path + suffix)
			if moved != OK:
				return moved
	# Restore the winning recovery file to main before reusing pending or backup.
	if current.has("suffix") and not current.suffix.is_empty():
		var recovered := DirAccess.rename_absolute(path + current.suffix, path)
		if recovered != OK:
			return recovered
	var serialized := JSON.stringify(doc, "", true, true)
	var pending := path + ".pending"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored := file.store_string(serialized)
	file.flush()
	var err := file.get_error()
	file.close()
	var expected := serialized.to_utf8_buffer()
	if not stored or err != OK or inspect(pending, expected).state != "valid":
		return ERR_FILE_CANT_WRITE
	if current.has("doc"):
		err = DirAccess.rename_absolute(path, path + ".bak")
		if err != OK:
			return err
	return promote_pending(expected)

func promote_pending(expected: PackedByteArray) -> Error:
	var err := DirAccess.rename_absolute(path + ".pending", path)
	if err != OK:
		return err
	return OK if inspect(path, expected).state == "valid" else ERR_FILE_CORRUPT
