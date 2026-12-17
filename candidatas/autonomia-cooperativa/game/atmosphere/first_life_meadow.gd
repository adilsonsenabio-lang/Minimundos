extends Node3D

signal dispersed(number: int, point: Vector3, drift: Vector3)

const GRASS := preload("res://atmosphere/first_life_meadow.gdshader")
const EDGE := 16.0
const SPACING := 0.29
const SEED_CAP := 72
const SEEDS_PER_BURST := 12
const RECOVER := 19.0
const FLOWERS := [
	Vector3(-4.15,0,-3.48), Vector3(-3.75,0,-3.65), Vector3(-4.31,0,-3.7),
	Vector3(2.35,0,-3.05), Vector3(2.7,0,-2.67), Vector3(2.5,0,-2.91),
	Vector3(-2.45,0,4.65), Vector3(-2.16,0,4.75), Vector3(-2.48,0,4.97),
	Vector3(3.65,0,3.22), Vector3(3.89,0,3.36), Vector3(3.98,0,3.13),
	Vector3(-2.55,0,-8.82), Vector3(-2.75,0,-8.61), Vector3(2.45,0,8.82)]
const PUFFS := [
	Vector3(0.65,0,-2.15), Vector3(3.15,0,-2.30), Vector3(-3.10,0,-1.40),
	Vector3(3.88,0,1.10), Vector3(-1.10,0,4.35), Vector3(0.38,0,6.40),
	Vector3(-7.9,0,-5.24), Vector3(-4.20,0,7.10)]

@onready var terrain: StaticBody3D = $"../Terrain/TerrainBody"
@onready var wind_node: Node3D = $"../FirstLife/VentoNaturalP1"
@onready var puddle: Node3D = $"../FirstLife/Puddle"
@onready var rest: Node3D = $"../FirstLife/Rest"
@onready var actors: Array[CharacterBody3D] = [$"../MiniLife/Acacia", $"../MiniLife/Favo"]
var previous: Array[Vector3] = []
var rng := RandomNumberGenerator.new()
var grass_material := ShaderMaterial.new()
var grass_count := 0
var flowers_count := 0
var bursts := 0
var plants: Array[Dictionary] = []
var seeds: Array[Dictionary] = []
var seed_batch: MultiMeshInstance3D
var ready_meadow := false
var wind := Vector2(1.0, 0.35)
var strength := 0.55

func _ready() -> void:
	rng.seed = 271845
	grass_material.shader = GRASS
	for actor in actors:
		previous.append(actor.global_position)

func _physics_process(_dt: float) -> void:
	if not ready_meadow:
		build()
		ready_meadow = true
		return
	var feet := PackedVector4Array()
	for i in actors.size():
		var actor := actors[i]
		var p := actor.global_position
		var old := previous[i]
		var walking := actor.is_visible_in_tree() and actor.is_on_floor() and p.distance_squared_to(old) < 0.63 * 0.63
		for plant in plants:
			var foot: Vector3 = plant.root
			if walking and plant.cooldown == 0.0 and absf(p.y-foot.y) < 0.45 and brushes(old, p, foot):
				burst(plant)
		previous[i] = p
		feet.append(Vector4(p.x,p.y,p.z,1.0 if actor.is_visible_in_tree() and actor.is_on_floor() else 0.0))
	grass_material.set_shader_parameter("feet",feet)

func brushes(old: Vector3, p: Vector3, foot: Vector3) -> bool:
	var a := Vector2(old.x,old.z)
	var b := Vector2(p.x,p.z)
	var f := Vector2(foot.x,foot.z)
	if a.distance_squared_to(b) < 0.000001:
		return false
	return Geometry2D.get_closest_point_to_segment(f,a,b).distance_squared_to(f) < 0.40 * 0.40

func support(p: Vector3, ray: PhysicsRayQueryParameters3D) -> Dictionary:
	var xz := Vector2(p.x,p.z)
	if xz.distance_to(Vector2(puddle.position.x,puddle.position.z)) < 1.51 or xz.distance_to(Vector2(rest.position.x,rest.position.z)) < 0.90:
		return {}
	ray.from = Vector3(p.x,5.0,p.z)
	ray.to = Vector3(p.x,-0.25,p.z)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider != terrain or hit.normal.y < 0.69:
		return {}
	# The stone crowns belong to the terrain mesh, but are not meadow.
	for a: Vector2 in [Vector2(-0.95,1.84), Vector2(-2.25,1.57), Vector2(1.05,1.12)]:
		var out := Vector2(cos(a.x),sin(a.x))
		var side := Vector2(-out.y,out.x)
		var offset := xz-out*8.4
		if absf(offset.dot(side)) < a.y+0.60 and absf(offset.dot(out)) < 0.90 and hit.position.y > 0.70:
			return {}
	return hit

func build() -> void:
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var poses: Array[Transform3D] = []
	var tints := PackedColorArray()
	var count := ceili(2.0 * EDGE / SPACING)
	for z in count:
		for x in count:
			var p := Vector3(-EDGE + (x + rng.randf_range(0.05,0.95))*SPACING,0,-EDGE + (z + rng.randf_range(0.05,0.95))*SPACING)
			var hit := support(p,ray)
			if hit.is_empty():
				continue
			var grove := 0.5 + 0.5 * sin(p.x*0.94 + 0.58*cos(p.z*0.78)) * cos(p.z*0.82)
			var size := Vector3(rng.randf_range(0.92,1.20),rng.randf_range(0.74,1.02)*(0.81+0.30*grove),rng.randf_range(0.92,1.20))
			var basis := Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(size)
			var at: Vector3 = hit.position
			poses.append(Transform3D(basis,at - Vector3.UP * 0.013))
			var warm := smoothstep(-6.4,3.0,p.z - 0.46*p.x)
			var tone := Color("#8cb573").lerp(Color("#aeca78"),warm)
			tints.append(tone.lightened(0.038*(grove-0.5)+rng.randf_range(-0.027,0.032)))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = grass_mesh()
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
		batch.set_instance_color(i,tints[i])
	var grass := MultiMeshInstance3D.new()
	grass.name = "GramaBaixa"
	grass.multimesh = batch
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	grass.extra_cull_margin = 0.25
	add_child(grass)
	grass_count = poses.size()
	var white := material(Color("#fff2cb"))
	var gold := material(Color("#f4c658"))
	var lilac := material(Color("#c5a6db"))
	var leaf := material(Color("#67994b"))
	var puff_mesh := gem(0.102,white)
	var pollen_mesh := gem(0.057,gold)
	var stem := CylinderMesh.new()
	stem.radial_segments = 5
	stem.rings = 0
	stem.height = 0.29
	stem.top_radius = 0.012
	stem.bottom_radius = 0.019
	stem.material = leaf
	var petal := gem(0.074,white)
	var purple := gem(0.074,lilac)
	for i in FLOWERS.size():
		var hit := support(FLOWERS[i],ray)
		if hit.is_empty():
			continue
		var at: Vector3 = hit.position
		var size := rng.randf_range(0.78,1.10)
		piece(stem,at + Vector3.UP * 0.136*size,Vector3.ONE*size)
		piece(pollen_mesh,at + Vector3.UP * 0.297*size,Vector3(0.90,0.48,0.90)*size)
		for j in 5:
			var a := TAU*j/5.0 + float(i)
			var edge := Vector3(cos(a),0,sin(a))
			piece(purple if i%3 == 1 else petal, at + (edge * 0.08 + Vector3.UP * 0.289)*size,
				Vector3(1.08,0.33,0.58)*size,-a)
		flowers_count += 1
	for requested: Vector3 in PUFFS:
		var hit := support(requested,ray)
		if hit.is_empty():
			continue
		var at: Vector3 = hit.position
		piece(stem,at + Vector3.UP*0.218,Vector3(1.12,1.5,1.12))
		var head := piece(puff_mesh,at + Vector3.UP*0.455,Vector3(1.12,0.93,1.12))
		plants.append({"root":at,"head":head,"cooldown":0.0})
	var flight := MultiMesh.new()
	flight.transform_format = MultiMesh.TRANSFORM_3D
	flight.mesh = seed_mesh(white)
	flight.instance_count = SEED_CAP
	flight.visible_instance_count = 0
	seed_batch = MultiMeshInstance3D.new()
	seed_batch.name = "SementesEmVoo"
	seed_batch.multimesh = flight
	seed_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seed_batch)

func grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	st.set_material(grass_material)
	for i in 5:
		var a: float = [0.0,1.12,2.39,3.62,5.04][i]
		var out := Vector3(cos(a),0,sin(a))
		var side := Vector3(-out.z,0,out.x)
		var foot := out * (0.023 + 0.013*i)
		var height: float = [0.130,0.084,0.116,0.094,0.107][i]
		var width: float = [0.028,0.025,0.032,0.022,0.029][i]
		var left := foot - side*width
		var right := foot + side*width
		var mid := foot + out*(0.045+0.004*i) + Vector3.UP*height*0.59
		var edge_left := mid - side*width*0.48 + out*0.020 - Vector3.UP*0.013
		var edge_right := mid + side*width*0.56 + out*0.020 - Vector3.UP*0.013
		var tip := foot + out*(0.086+0.006*i) + side*(0.016+0.002*i) + Vector3.UP*height
		add_blade(st, [left, mid, edge_left])
		add_blade(st, [mid, right, edge_right])
		add_blade(st, [edge_left, mid, tip])
		add_blade(st, [mid, edge_right, tip])
	st.generate_normals()
	return st.commit()

func add_blade(st: SurfaceTool, points: Array) -> void:
	for p: Vector3 in points:
		st.set_uv(Vector2(0,clampf(p.y / 0.15,0.0,1.0)))
		st.set_color(Color.WHITE)
		st.add_vertex(p)

func material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.93
	return m

func seed_mesh(source: StandardMaterial3D) -> ArrayMesh:
	var seed_material := source.duplicate() as StandardMaterial3D
	seed_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	st.set_material(seed_material)
	for i in 5:
		var a := TAU * i / 5.0
		var out := Vector3(cos(a),0,sin(a))
		var side := Vector3(-out.z,0,out.x)
		var end := out*0.056 + Vector3.UP*0.053
		for p: Vector3 in [Vector3.DOWN*0.016, end-side*0.014, end+side*0.014,
			Vector3.DOWN*0.096, side*0.007-Vector3.UP*0.012, -side*0.007-Vector3.UP*0.012]:
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()

func gem(radius: float, m: Material) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 7
	mesh.rings = 3
	mesh.material = m
	return mesh

func piece(mesh: Mesh, at: Vector3, size: Vector3, yaw := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation.y = yaw
	node.scale = size
	add_child(node)
	return node

func touch_puff(camera: Camera3D, point: Vector2) -> bool:
	var nearest := 14.0
	var selected := {}
	for plant in plants:
		var center: Vector3 = plant.head.global_position
		if plant.cooldown > 0 or not plant.head.is_visible_in_tree() or not camera.is_position_in_frustum(center):
			continue
		var pixel := camera.unproject_position(center)
		var distance := pixel.distance_to(point)
		if distance >= nearest:
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.project_ray_origin(pixel), center)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			selected = plant
			nearest = distance
	if selected.is_empty():
		return false
	burst(selected)
	return true

func airborne(number: int) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for s in seeds:
		if s.burst == number:
			sum += s.p
			count += 1
	return to_global(sum / count) if count else Vector3.INF

func burst(plant: Dictionary) -> void:
	if plant.cooldown > 0 or seeds.size() >= SEED_CAP:
		return
	plant.cooldown = RECOVER
	plant.head.hide()
	bursts += 1
	var center: Vector3 = plant.head.position
	for i in mini(SEEDS_PER_BURST,SEED_CAP-seeds.size()):
		var a := rng.randf_range(0.0,TAU)
		var spread := Vector3(cos(a),0.0,sin(a))
		seeds.append({"p":center + spread*0.07, "v":spread*rng.randf_range(0.18,0.78) + Vector3.UP*rng.randf_range(0.44,1.08),
			"burst":bursts,"age":0.0,"ttl":rng.randf_range(3.1,5.2),"phase":rng.randf_range(0.0,TAU)})
	dispersed.emit(bursts, to_global(center), Vector3(wind.x,0,wind.y) * (0.49 + strength*0.46))

func _process(dt: float) -> void:
	if not ready_meadow:
		return
	wind = wind_node.direcao.lerp(wind_node.stream_direction,wind_node.stream_strength).normalized()
	strength = wind_node.intensidade if wind_node.ativo else 0.0
	grass_material.set_shader_parameter("wind",wind)
	grass_material.set_shader_parameter("breeze",strength)
	for plant in plants:
		if plant.cooldown <= 0.0:
			continue
		plant.cooldown = maxf(0.0,plant.cooldown-dt)
		if plant.cooldown == 0.0:
			plant.head.show()
	var flight := seed_batch.multimesh
	var drift := Vector3(wind.x,0,wind.y) * (0.49 + strength*0.46)
	for i in range(seeds.size()-1,-1,-1):
		var s := seeds[i]
		s.age += dt
		if s.age >= s.ttl:
			seeds.remove_at(i)
			continue
		var age: float = s.age
		var phase: float = s.phase
		var velocity: Vector3 = s.v
		s.p += (velocity * exp(-age*0.75) + drift + Vector3(0.12*cos(age*2.9+phase),0.11*sin(age*3.0+phase)+0.14,0.11*sin(age*2.4+phase))) * dt
	for i in seeds.size():
		var s := seeds[i]
		var shrink := 1.0 - smoothstep(0.72,1.0,float(s.age)/float(s.ttl))
		var rotation := Basis(Vector3.FORWARD,0.43*sin(float(s.age)*2.0 + float(s.phase)))
		flight.set_instance_transform(i,Transform3D(rotation.scaled(Vector3(1.0,0.64,1.0)*shrink),s.p))
	flight.visible_instance_count = seeds.size()
