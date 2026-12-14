extends SceneTree

var failed := false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(1)
		return
	await scene_changed
	await physics_frame
	await physics_frame
	var garden := current_scene.get_node("FirstLife")
	var body: StaticBody3D = garden.get_node("Protection")
	var space := root.world_3d.direct_space_state
	var footprint := CylinderShape3D.new()
	footprint.radius = 0.62
	footprint.height = 1.95
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = footprint
	# This test covers the authored island. Actors and play objects use layer 2.
	query.collision_mask = 1
	query.exclude = [current_scene.get_node("Terrain/TerrainBody").get_rid()]
	for ring in range(1, 7):
		for sector in range(72):
			var theta := TAU * sector / 72.0
			var radius := 5.8 * ring / 6.0
			query.transform.origin = Vector3(cos(theta) * radius, 1.02, sin(theta) * radius)
			check(space.intersect_shape(query, 1).is_empty(), "collision inside walking disc")
	for slot: Marker3D in garden.get_node("Approaches").get_children():
		var target := slot.global_position
		for i in range(1, 13):
			query.transform.origin = target * i / 12.0 + Vector3.UP * 1.02
			check(space.intersect_shape(query, 1).is_empty(), "blocked approach to " + slot.name)
		var ground := PhysicsRayQueryParameters3D.create(target + Vector3.UP, target + Vector3.DOWN)
		check(space.intersect_ray(ground).get("collider") == current_scene.get_node("Terrain/TerrainBody"),
			"approach has no dry footing: " + slot.name)
	for sector in range(72):
		var angle := TAU * sector / 72.0
		var direction := Vector3(cos(angle), 0, sin(angle))
		var ray := PhysicsRayQueryParameters3D.create(direction * 8.5 + Vector3.UP * 1.4,
			direction * 10.3 + Vector3.UP * 1.4)
		check(space.intersect_ray(ray).get("collider") == body, "open perimeter")
	var shore := PhysicsRayQueryParameters3D.create(Vector3(5.5, 1, -0.38), Vector3(8.47, 1, -0.38))
	check(space.intersect_ray(shore).get("collider") == body, "lake admission")
	if not failed:
		print("PASS: 432 walking samples, 6 dry approach paths, 72 perimeter rays and lake guard.")
	quit(1 if failed else 0)

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true
