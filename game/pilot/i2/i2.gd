extends "res://pilot/episodic/episodic.gd"

const ENTRY := "res://pilot/i2/i2.tscn"
const I2_PROFILE := "user://minilife_i2_v1"
const MANIFEST := "res://pilot/i2/manifest.json"
const EXPECTED := {"schema":"1","candidate":"minimundos-r3-i2-v1","mode":"synthetic-only","target":"windows-x86_64","entry":"res://pilot/i2/i2.tscn","profile":"minilife_i2_v1","root_prefix":"minimundos-i2-","dll_sha256":"c0bd98eefad5b95540ec4224b6cfcb24df1abf11126aa124e4d3264de71397b8"}

func _init() -> void:
	folder = I2_PROFILE

func _requires_profile_lease() -> bool:
	return true

func _profile_denied_reason() -> String:
	return "I2 ADMISSION REFUSED"

func profile_admitted() -> bool:
	if OS.get_name() != "Windows" or scene_file_path != ENTRY or folder != I2_PROFILE:
		return false
	for forbidden: String in ["MINIMUNDOS_LAUNCHER_ROOT", "MINIMUNDOS_LAUNCHER_SHA", "FLOWERS_TEST_ROOT"]:
		if OS.has_environment(forbidden):
			return false
	if OS.get_environment("MINIMUNDOS_I2_ENTRY_CONTRACT") != "wrapper-i2.2":
		return false
	if OS.get_environment("MINIMUNDOS_I2_ID") != EXPECTED.candidate:
		return false
	var project := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var root := OS.get_environment("MINIMUNDOS_I2_ROOT")
	var temp := OS.get_temp_dir().replace("\\", "/").trim_suffix("/")
	var token := root.get_file().trim_prefix(EXPECTED.root_prefix)
	if not root.get_file().begins_with(EXPECTED.root_prefix) or token.length() != 32 or not token.is_valid_hex_number(false) or token != token.to_lower():
		return false
	if root != temp.path_join(EXPECTED.root_prefix + token) or not _safe_directory(root):
		return false
	var roaming := root.path_join("roaming")
	var local := root.path_join("local")
	var data := roaming.path_join("Godot/app_userdata/MiniMundos")
	var profile := data.path_join(EXPECTED.profile)
	if OS.get_environment("APPDATA").replace("\\", "/") != roaming or OS.get_environment("LOCALAPPDATA").replace("\\", "/") != local:
		return false
	if OS.get_user_data_dir().replace("\\", "/") != data or ProjectSettings.globalize_path(folder) != profile:
		return false
	for directory: String in [project.path_join("pilot/i2"), project.path_join("native/lease"), local, profile]:
		if not _safe_directory(directory):
			return false
	var files := DirAccess.open(profile)
	var config := DirAccess.open(project.path_join("pilot/i2"))
	var native := DirAccess.open(project.path_join("native/lease"))
	if files == null or config == null or native == null or config.is_link("manifest.json") or native.is_link("minimundos_lease.dll"):
		return false
	files.include_hidden = true
	for name: String in files.get_files() + files.get_directories():
		if files.is_link(name):
			return false
	var input := FileAccess.open(MANIFEST, FileAccess.READ)
	if input == null or input.get_length() > 4096:
		return false
	var parsed: Variant = JSON.parse_string(input.get_as_text())
	return parsed is Dictionary and parsed == EXPECTED and FileAccess.get_sha256("res://native/lease/minimundos_lease.dll") == EXPECTED.dll_sha256

func _safe_directory(path: String) -> bool:
	if path.length() < 3 or path.substr(1, 2) != ":/" or path != path.simplify_path():
		return false
	var here := path.left(3)
	for part: String in path.substr(3).split("/", false):
		if part != part.strip_edges() or part.ends_with(".") or ":" in part or "~" in part:
			return false
		var parent := DirAccess.open(here)
		if parent == null or parent.is_link(part) or not parent.dir_exists(part):
			return false
		here = here.path_join(part)
	return true

