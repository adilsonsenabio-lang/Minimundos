extends Node3D

const Model := preload("res://ai/garden_model.gd")

var camera := Camera3D.new()
var princess := Node3D.new()
var figure := Node3D.new()
var stations: Dictionary = {}
var ball: MeshInstance3D
var butterfly := Node3D.new()
var clock := 0.0
var materials: Dictionary = {}


func material(tint: String) -> StandardMaterial3D:
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.roughness = 0.87
		materials[tint] = mat
	return materials[tint]


func shape(parent: Node3D, mesh: Mesh, p: Vector3, size_scale: Vector3, tint: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material(tint)
	parent.add_child(node)
	node.position = p
	node.scale = size_scale
	return node


func orb(parent: Node3D, p: Vector3, dims: Vector3, tint: String) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	return shape(parent, sphere, p, dims, tint)


func cone(parent: Node3D, p: Vector3, top: float, bottom: float, height: float, tint: String, sides: int = 12) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = sides
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	return shape(parent, cylinder, p, Vector3.ONE, tint)


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#cfdfd9")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f0f4ff")
	env.ambient_light_energy = 0.42
	var sky := WorldEnvironment.new()
	sky.environment = env
	add_child(sky)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-56, -32, 0)
	sun.light_energy = 0.42
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 24.0
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(8, 10, 12)
	camera.look_at(Vector3(0, 0.25, 0))
	camera.current = true
	get_viewport().size_changed.connect(_resize_camera)
	_resize_camera()
	cone(self, Vector3(0, -0.68, 0), 6.12, 4.85, 1.15, "#bd8c67", 40)
	cone(self, Vector3(0, -0.08, 0), 5.94, 6.12, 0.20, "#719863", 40)
	for id: String in Model.PLACES:
		var station := Node3D.new()
		add_child(station)
		var pos: Vector2 = Model.PLACES[id]
		station.position = Vector3(pos.x, 0.04, pos.y)
		stations[id] = station
	_create_stations()
	_create_princess()


func _resize_camera() -> void:
	var size_px := get_viewport().get_visible_rect().size
	camera.size = maxf(9.4, 13.3 * size_px.y / maxf(1.0, size_px.x))


func _create_stations() -> void:
	var nursery: Node3D = stations.flores
	for i in 7:
		var angle := i * 2.4
		var stem := Vector3(cos(angle), 0.02, sin(angle)) * sqrt(float(i)) * 0.29
		cone(nursery, stem + Vector3.UP * 0.22, 0.03, 0.05, 0.44, "#437254", 6)
		for petal in 5:
			var offset := Vector3(cos(petal * TAU / 5), 0, sin(petal * TAU / 5)) * 0.12
			orb(nursery, stem + Vector3.UP * 0.43 + offset, Vector3(0.24, 0.16, 0.24), ["#f196a5", "#ffcd84"][i % 2])
		orb(nursery, stem + Vector3.UP * 0.48, Vector3.ONE * 0.16, "#ffe39b")
	var tree: Node3D = stations.sombra
	cone(tree, Vector3(0.6, 0.77, -0.25), 0.15, 0.24, 1.55, "#956644", 8)
	for i in 4:
		var p := Vector3(cos(i * 2.1) * 0.65 + 0.6, 1.9 + i * 0.14, sin(i * 2.1) * 0.62 - 0.25)
		orb(tree, p, Vector3(1.9, 1.6, 1.8), ["#5b9577", "#79a471"][i % 2])
	var mat := cone(tree, Vector3(-0.32, 0.035, 0.2), 0.65, 0.68, 0.05, "#eac890")
	mat.scale.z = 0.7
	ball = orb(stations.bola, Vector3.UP * 0.42, Vector3.ONE * 0.84, "#ec826b")
	var stripe := cone(ball, Vector3.ZERO, 0.505, 0.505, 0.13, "#ffe9a7")
	stripe.rotation.z = 0.4
	stations.borboleta.add_child(butterfly)
	for side: int in [-1, 1]:
		var wing := orb(butterfly, Vector3(side * 0.18, 0.12, 0), Vector3(0.43, 0.45, 0.13), "#b59ada")
		wing.rotation.z = -side * 0.45
		orb(butterfly, Vector3(side * 0.13, -0.05, 0), Vector3(0.26, 0.24, 0.10), "#f3b099")
	orb(butterfly, Vector3.ZERO, Vector3(0.11, 0.32, 0.12), "#644d59")
	# Grupos baixos contornam a ilha e deixam a área de interação livre.
	for i in 9:
		var angle := i * TAU / 9 + 0.11 * sin(i * 1.8)
		var p := Vector3(cos(angle), 0.0, sin(angle)) * (5.15 + 0.2 * sin(i))
		for j in 3:
			var shift := Vector3(cos(j * 2.5), 0, sin(j * 2.5)) * 0.16
			var leaf := orb(self, p + shift + Vector3.UP * 0.17, Vector3(0.12, 0.38, 0.15), "#619057")
			leaf.rotation.z = 0.38 * cos(j * 2.5)
		if i % 2 == 0:
			orb(self, p + Vector3(0.35, 0.1, 0.05), Vector3(0.48, 0.23, 0.34), "#99a69a")


func _create_princess() -> void:
	add_child(princess)
	princess.add_child(figure)
	for side: int in [-1, 1]:
		orb(figure, Vector3(0.17 * side, 0.13, 0.035), Vector3(0.23, 0.25, 0.31), "#604657")
		orb(figure, Vector3(0.29 * side, 0.73, 0), Vector3(0.18, 0.35, 0.2), "#cb8b70")
	cone(figure, Vector3(0, 0.57, 0), 0.19, 0.41, 0.68, "#9b79bb")
	cone(figure, Vector3(0, 0.79, 0), 0.22, 0.24, 0.07, "#f0c87e")
	orb(figure, Vector3(0, 1.18, 0), Vector3(0.79, 0.76, 0.72), "#dda287")
	orb(figure, Vector3(0, 1.38, -0.065), Vector3(0.83, 0.49, 0.75), "#674852")
	orb(figure, Vector3(-0.33, 1.04, -0.08), Vector3(0.20, 0.58, 0.35), "#674852")
	for side: int in [-1, 1]:
		orb(figure, Vector3(side * 0.145, 1.20, 0.326), Vector3(0.058, 0.085, 0.035), "#473745")
	cone(figure, Vector3(0, 1.60, 0), 0.20, 0.17, 0.12, "#eaba61", 8)
	for i in 5:
		var angle := i * TAU / 5
		cone(figure, Vector3(cos(angle) * 0.16, 1.70, sin(angle) * 0.16), 0, 0.07, 0.18, "#f0c776", 5)


func update_pose(model: Model, delta: float) -> void:
	clock += delta
	for id: String in stations:
		stations[id].visible = model.places.has(id)
	var old := princess.position
	var p := model.executor.position
	princess.position = Vector3(p.x, 0.04, p.y)
	var motion := princess.position - old
	if Vector2(motion.x, motion.z).length_squared() > 0.000001:
		princess.rotation.y = atan2(motion.x, motion.z)
	var current := model.executor.active
	var interacting := current != null and model.executor.phase == "interagindo"
	var id := current.id if interacting else ""
	figure.position.y = absf(sin(clock * 9.0)) * 0.08 if model.executor.phase == "caminhando" else 0.0
	figure.rotation.z = 0.11 * sin(clock * 4.0) if id in ["bola", "borboleta"] else 0.0
	figure.rotation.x = 0.18 if id == "flores" else 0.0
	figure.scale.y = 0.8 if id == "sombra" else 1.0
	ball.position.y = 0.42 + (0.8 * absf(sin(clock * 5.0)) if id == "bola" else 0.0)
	butterfly.position = Vector3(cos(clock * 1.5) * 0.29, 0.85 + 0.2 * sin(clock * 2.4), sin(clock) * 0.22)
	butterfly.scale.x = 0.7 + 0.3 * sin(clock * 7.0)
	butterfly.rotation.y = 0.6 + sin(clock) * 0.35


func pick(point: Vector2) -> String:
	var closest := ""
	var best := INF
	for id: String in stations:
		var node: Node3D = stations[id]
		if not node.visible:
			continue
		# Elipse projetada ao redor do objeto e de sua base.
		var lift := 1.0 if id == "sombra" else 0.5
		var center := camera.unproject_position(node.position + Vector3.UP * lift)
		var radius := camera.unproject_position(node.position + camera.global_basis.x).distance_to(camera.unproject_position(node.position))
		var distance := center.distance_to(point) / maxf(1.0, radius)
		if distance < 1.25 and distance < best:
			best = distance
			closest = id
	return closest
