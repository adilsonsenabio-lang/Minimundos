extends SceneTree
var failures := 0
var total := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	total += 1
	if not ok: failures += 1
	print("%s %s" % ["PASS" if ok else "FAIL",label])

func triangles(mesh: ArrayMesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		n += a[Mesh.ARRAY_INDEX].size()/3 if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()/3
	return n

func water_partition(mesh: ArrayMesh, expected_upper: int) -> bool:
	var lake := 0
	var upper := 0
	for s in mesh.get_surface_count():
		var material := mesh.surface_get_material(s)
		if not material is ShaderMaterial: continue
		var a := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vertices.size()))
		var shader := (material as ShaderMaterial).shader.resource_path
		if shader.ends_with("lago.gdshader"):
			lake += 1
			for j in ids:
				if vertices[j].y < 0.60 or vertices[j].y > 0.69: return false
		elif shader.ends_with("queda.gdshader"):
			upper += ids.size()/3
			for j in ids:
				if vertices[j].x >= 0.5: return false
		else: return false
	return lake == 3 and upper == expected_upper

func shape_snapshot(root_node: Node) -> Array:
	var result := []
	for p in root_node.find_children("*","CollisionShape3D",true,false):
		result.append([p,p.global_transform,p.shape,p.disabled])
	return result

func run() -> void:
	change_scene_to_file("res://world/island.tscn")
	await scene_changed
	await process_frame
	var x = current_scene.get_node("VisualPreviewV1")
	if x.mesh_both == null:
		push_error("Integração do lago não inicializada")
		quit(1)
		return
	var world: WorldEnvironment = current_scene.get_node("WorldEnvironment")
	var camera: Camera3D = current_scene.get_node("Camera3D")
	var sun: DirectionalLight3D = current_scene.get_node("Sun")
	var poses := camera.transform
	var shapes := shape_snapshot(current_scene)
	var experiment := world.environment
	check(x.lake_mesh.mesh == x.mesh_both and x.curtain.visible,"todos ativos ao abrir")
	check(x.upper_triangles > 0 and x.mesh_both.get_surface_count() == 21,"lago e queda superior separados do trecho de fora")
	check(water_partition(x.mesh_water,x.upper_triangles) and water_partition(x.mesh_both,x.upper_triangles),"shaders de Águas só no lago e queda superior, nunca na saída externa")
	check(triangles(x.mesh_base)==triangles(x.mesh_water) and triangles(x.mesh_veil)==triangles(x.mesh_both),"Águas não duplica nem perde faces nas duas configurações")
	check(triangles(x.mesh_veil)==triangles(x.mesh_base)-x.curtain.removed,"só o corte já validado pelo Véu remove faces")
	check(x.curtain.get_parent()==current_scene.get_node("FirstLife/LakeAndFalls") and x.curtain.film.mesh.get_aabb().end.y < -2.5,"Véu exclusivamente abaixo da saída externa")
	check(x.curtain.drops.multimesh.instance_count==25 and x.curtain.haze.size()==7,"mesmas 25 gotas e sete brumas")
	check(x.petals.multimesh.visible_instance_count==14,"14 pétalas padrão")
	check(x.wind.bindings.size()==14 and x.wind.rejeitados==0,"sete canteiros com duas superfícies de vento")
	for mask in range(32):
		x.aguas = bool(mask & 1)
		x.veu = bool(mask & 2)
		x.petalas = bool(mask & 4)
		x.vento = bool(mask & 8)
		x.luz = bool(mask & 16)
		x.petals.aplicar(1.2)
		x.wind.aplicar(1.2)
		var target = [x.mesh_base,x.mesh_water,x.mesh_veil,x.mesh_both][mask & 3]
		var wind_ok := true
		for b in x.wind.bindings:
			if b.m.get_surface_override_material(b.i) != (b.wind if x.vento else b.old): wind_ok = false
		var ok: bool = x.lake_mesh.mesh == target and x.curtain.visible == x.veu and x.curtain.is_processing()==x.veu
		ok = ok and x.petals.multimesh.visible_instance_count==(14 if x.petalas else 0) and wind_ok
		ok = ok and (world.environment==experiment)==x.luz and is_equal_approx(sun.light_energy,0.65 if x.luz else 0.57)
		check(ok,"combinação %02d" % mask)
	check(shape_snapshot(current_scene)==shapes and camera.transform==poses,"formas, colisões e câmera mantidas ao alternar tudo")
	print("%d/%d PASS" % [total-failures,total])
	quit(1 if failures else 0)
