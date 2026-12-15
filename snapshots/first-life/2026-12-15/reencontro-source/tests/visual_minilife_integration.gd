extends SceneTree
const Life := preload("res://world/first_life_runtime.gd")
const Card := preload("res://prototype/minilife_ai/hybrid/diary/panel.gd")
const Diary := preload("res://prototype/minilife_ai/hybrid/diary/invite_log.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if OS.has_environment(Life.TEST_ROOT) or change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	var life := current_scene.get_node_or_null("MiniLife") as Life
	var visual := current_scene.get_node_or_null("VisualPreviewV1")
	if life == null or visual == null:
		quit(3)
		return
	life.islandwide_player_invites = true
	var journal := Card.mount(life, Diary.mount(life, false))
	await process_frame
	var checks := [
		is_instance_valid(journal),
		life.profile_admitted() and life.folder.is_empty(),
		life.actors.size() == 2,
		visual.get("aguas") == true and visual.get("veu") == true,
		visual.get("mesh_both") != null and visual.get("upper_triangles") > 0,
		is_instance_valid(visual.get("curtain")) and visual.get("curtain").visible,
		current_scene.has_node("FirstLife/BlossomTree/PetalasP0"),
		current_scene.has_node("FirstLife/VentoNaturalP1"),
		current_scene.has_node("FirstLifeDaylight")
	]
	print("MINILIFE_VISUAL_INTEGRATION ", checks)
	quit(1 if checks.has(false) else 0)
