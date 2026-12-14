extends SceneTree
## External static evidence only. Does not change the candidate scene on disk.
func _initialize() -> void:
	call_deferred("run")

func mat(color: Color, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emission > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if color.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func expand(mm: MultiMeshInstance3D, n: int, model: Mesh, color_for: Callable, pose_for: Callable) -> void:
	for i in n:
		var mi := MeshInstance3D.new()
		mi.name = "%s_Vis_%d" % [mm.name,i]
		mi.mesh = model
		var pose: Transform3D = pose_for.call(i)
		mi.material_override = mat(color_for.call(i),0.08)
		mm.get_parent().add_child(mi)
		mi.transform = mm.transform * pose
		mi.force_update_transform()
	mm.multimesh = null

func run() -> void:
	change_scene_to_file("res://world/island.tscn")
	await scene_changed
	await process_frame
	var opt = current_scene.get_node("VisualPreviewV1")
	if opt.mesh_both == null:
		quit(1)
		return
	var t := 1.55
	opt.curtain.set_process(false)
	opt.wind.set_process(false)
	opt.petals.set_process(false)
	opt.petals.aplicar(t)
	opt.curtain.pose(t)
	var n: int = opt.petals.quantidade()
	expand(opt.petals,n,opt.petals.multimesh.mesh,
		func(i: int): return opt.petals.PALETA[i%opt.petals.PALETA.size()],
		func(i: int): return opt.petals.amostra(i,t))
	expand(opt.curtain.drops,25,opt.curtain.drops.multimesh.mesh,
		func(_i: int): return Color("#a7eee6"),
		func(i: int): return opt.curtain.drop_pose(i,t))
	var film: MeshInstance3D = opt.curtain.film
	var film_mat := mat(Color("#84dcd2"),0.18)
	film_mat.vertex_color_use_as_albedo = true
	film_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	film.material_override = film_mat
	var c: Camera3D = current_scene.get_node("Camera3D")
	var fog := []
	for h in opt.curtain.haze:
		var p: float = h.material_override.get_shader_parameter("opacity")
		var point := c.unproject_position(h.global_position)
		var view := root.get_visible_rect().size
		fog.append([point.x/view.x,point.y/view.y,h.scale.x,p])
		h.free()
	var w: ArrayMesh = opt.lake_mesh.mesh
	for s in w.get_surface_count():
		var material: Material = w.surface_get_material(s)
		if material is ShaderMaterial:
			var shader: Shader = material.shader
			var is_lake := shader.resource_path.ends_with("lago.gdshader")
			var m := mat(Color("#59bfb6") if is_lake else Color("#63d6cb"),0.10)
			m.vertex_color_use_as_albedo = not is_lake
			opt.lake_mesh.set_surface_override_material(s,m)
	var banks := {}
	for b in opt.wind.bindings:
		banks[b.m] = true
	for mesh_instance in banks:
		var mesh: ArrayMesh = mesh_instance.mesh
		var tr: Transform3D = mesh_instance.global_transform
		var baked := ArrayMesh.new()
		for i in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(i)
			if i==4 or i==5:
				var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				for j in points.size():
					points[j] = tr.affine_inverse()*opt.wind.amostra(points[j],tr,i,t)
				a[Mesh.ARRAY_VERTEX]=points
			baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			baked.surface_set_material(i,mesh.surface_get_material(i))
			mesh_instance.set_surface_override_material(i,null)
		mesh_instance.mesh = baked
	var sun: DirectionalLight3D = current_scene.get_node("Sun")
	var environment: Environment = current_scene.get_node("WorldEnvironment").environment
	var color := func(col: Color): return [col.r,col.g,col.b]
	var vec := func(v: Vector3): return [v.x,v.y,v.z]
	var data := {"fog":fog,"after":{"ambient":color.call(environment.ambient_light_color),"fill":environment.ambient_light_energy,
		"color":color.call(sun.light_color),"sun":sun.light_energy,
		"background":color.call(environment.background_color),"direction":vec.call(sun.global_basis.z),"opacity":sun.shadow_opacity},
		"camera":{"pos":vec.call(c.position),"size":c.size}}
	await process_frame
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path := OS.get_environment("FIRST_LIFE_EVIDENCE")
	if path.is_empty(): path = OS.get_temp_dir().path_join("first-life-preview-v1")
	DirAccess.make_dir_recursive_absolute(path)
	var file := FileAccess.open(path.path_join("light-scene.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	var err := doc.append_from_scene(current_scene,state)
	if err == OK: err = doc.write_to_filesystem(state,path.path_join("light-scene.glb"))
	print("GLB externo: ",err)
	quit(err)
