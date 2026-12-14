extends SceneTree

const Life := preload("res://world/first_life_runtime.gd")
const Card := preload("res://prototype/minilife_ai/hybrid/diary/panel.gd")
const Diary := preload("res://prototype/minilife_ai/hybrid/diary/invite_log.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not OS.has_environment(Life.TEST_ROOT):
		push_error("Abra pelo arquivo Abrir-Caderno.cmd, que usa um perfil exclusivo de teste.")
		quit(2)
		return
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	var life := current_scene.get_node("MiniLife") as Life
	if life == null or not life.isolated_profile():
		quit(2)
		return
	life.invite_affinity_bonus = 0.025
	life.islandwide_player_invites = true
	life.reflection_influence_enabled = true
	var history := Diary.mount(life, OS.get_environment("MM_V11_LOG") == "1")
	Card.mount(life, history)
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--smoke":
			await process_frame
			print("MINILIFE_ENTRY_OK | perfil sintético | sem transporte")
			quit(0)

