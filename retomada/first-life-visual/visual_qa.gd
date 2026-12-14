extends SceneTree

const FLAGS: Array[String] = ["aguas", "veu", "petalas", "vento", "luz"]
const TAG := "MiniMundos - First Life Visual QA - "
var cases := {"off": 0, "aguas": 1, "veu": 2, "petalas": 4, "vento": 8, "luz": 16, "all": 31}
var simulate := false
var results: Array[Dictionary] = []
var cam: Camera3D

func _initialize() -> void:
	call_deferred("run")

func fail(message: String, code: int) -> void:
	printerr(message)
	quit(code)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	simulate = args.size() == 3 and args[2] == "simulado"
	if args.size() < 2 or args.size() > 3 or (args.size() == 3 and not simulate):
		fail("Uso: -- suite|off|all|aguas|veu|petalas|vento|luz CAMINHO_JSON_ABSOLUTO [simulado]", 2)
		return
	if DisplayServer.get_name().to_lower() == "headless" and not simulate:
		fail("Headless só aceita resultados simulados.", 2)
		return
	var path := args[1]
	if not path.is_absolute_path() or not path.ends_with(".json"):
		fail("Informe um caminho JSON absoluto.", 2)
		return
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with(TAG) or OS.has_environment("MINIMUNDOS_FIRST_LIFE_TEST_ROOT"):
		fail("Use apenas a cópia de QA com perfil isolado e em memória.", 2)
		return
	var names: Array = cases.keys() if args[0] == "suite" else [args[0]]
	for n in names:
		if not cases.has(n):
			fail("Configuração desconhecida: " + n, 2)
			return
	if change_scene_to_file("res://world/island.tscn") != OK:
		fail("A ilha não abriu.", 3)
		return
	await scene_changed
	var ctl := current_scene.get_node_or_null("VisualPreviewV1")
	cam = current_scene.get_node_or_null("Camera3D") as Camera3D
	if ctl == null or cam == null or ctl.get("mesh_both") == null or not cam.has_method("orbit"):
		fail("Candidata sem controlador ou câmera esperada.", 3)
		return
	for n in names:
		var expected := {}
		var observed := {}
		for index in FLAGS.size():
			var state := (int(cases[n]) & (1 << index)) != 0
			expected[FLAGS[index]] = state
			ctl.set(FLAGS[index], state)
		await process_frame
		for effect in FLAGS:
			observed[effect] = ctl.get(effect)
		if expected != observed:
			fail("Configuração não aplicada: " + n, 4)
			return
		cam.call("reset_view")
		var initial: String = str(cam.global_transform)
		if simulate:
			for _x in 4:
				await process_frame
		else:
			await create_timer(2.0).timeout
		var fixed := await sample(false)
		if simulate:
			await process_frame
		else:
			await create_timer(0.5).timeout
		cam.call("reset_view")
		var orbit_start: String = str(cam.global_transform)
		var orbit := await sample(true)
		results.append({"configuration": n, "effects": observed, "camera_fixed_start": initial,
			"camera_orbit_start": orbit_start, "camera_fixed_end": fixed["camera_end"],
			"fixed": fixed, "orbit": orbit})
		print("Visual QA: ", n, " / ", "simulado" if simulate else "gráfico")
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		fail("Não foi possível escrever relatório: " + path, 5)
		return
	out.store_string(JSON.stringify({"schema": 1, "mode": "SIMULADO_SEM_GPU" if simulate else "GRAFICO",
		"godot": Engine.get_version_info().get("string"), "display_driver": DisplayServer.get_name(),
		"adapter": RenderingServer.get_video_adapter_name() if not simulate else null,
		"viewport_px": [root.size.x, root.size.y], "metrics": "intervalos entre frames do motor; não mede latência nem tempo de GPU isolado",
		"profile": "sintetico_em_memoria", "configurations": results}, "  ") + "\n")
	out.close()
	quit(0)

func sample(moving: bool) -> Dictionary:
	var times: Array[float] = []
	var orbit_x := 0.0
	var previous := Time.get_ticks_usec()
	var start := previous
	var elapsed := 0.0
	while (times.size() < 12 if simulate else elapsed < 6.0):
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - previous) / 1000.0
		previous = now
		elapsed = (now - start) / 1000000.0
		times.append((17.0 if times.size() % 4 == 0 else 16.0) if simulate else dt)
		if moving:
			var progress := minf((times.size() / 12.0) if simulate else elapsed / 6.0, 1.0)
			var next_x := lerpf(0.0, 150.0, progress)
			cam.call("orbit", Vector2(next_x - orbit_x, 0.0))
			orbit_x = next_x
	var sum_ms := 0.0
	var over_33 := 0
	for t in times:
		sum_ms += t
		if t > 33.3: over_33 += 1
	times.sort()
	return {"frames": times.size(), "mean_fps": times.size() * 1000.0 / maxf(sum_ms, 0.001),
		"p50_ms": times[ceili(times.size() * 0.50)-1], "p95_ms": times[ceili(times.size() * 0.95)-1],
		"max_ms": times.back(), "frames_above_33_3ms": over_33, "camera_end": str(cam.global_transform)}
