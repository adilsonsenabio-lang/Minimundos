extends "res://tests/first_life_integration.gd"

const Diagnostic := preload("res://world/p31_diagnostic.gd")
var panel: Diagnostic

func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e, true)

func contract() -> void:
	var binding := {"actor":"princess","profile":"A","session":"S","scene":"I"}
	var facts := {"actor":"princess","eligible":["flowers","explore"],"preferred":["flowers"],"last_completed":"explore"}
	var good := '{"schema":1,"target":"flowers","reason":"preferencia","boost":0.01,"ttl":8}'
	var router := Diagnostic.Router.new()
	check(router.request(facts,binding,0), "one request")
	var old: Dictionary = router.queued.token.duplicate()
	check(not router.request(facts,binding,1), "no parallel request")
	check(router.receive(old,good,binding,facts,200), "valid proposal")
	check(not router.receive(old,good,binding,facts,201), "duplicate rejected")
	router.expire(8200)
	check(router.preview.is_empty(), "TTL respected")
	for bad: String in [good.replace('"ttl":8','"ttl":9'), good.replace('"ttl":8','"ttl":8,"extra":0'),
			good.replace('"ttl":8','"target":"flowers"'), good.replace("flowers","company"),
			good.replace("0.01","0.03"), good + " extra", good.left(30), " ".repeat(512) + good]:
		router = Diagnostic.Router.new()
		router.request(facts,binding,0)
		check(not router.receive(router.queued.token,bad,binding,facts,200)
				and router.status == "sugestão descartada" and router.next_at == 30200, "malformed/invalid uses backoff")
	router = Diagnostic.Router.new()
	router.request(facts,binding,0)
	check(not router.receive(router.queued.token,"",binding,facts,200) and router.status == "sem sugestão"
			and router.rejected == 0, "legitimate abstention distinct")
	for changed: String in ["actor","session","profile","scene"]:
		router = Diagnostic.Router.new()
		router.request(facts,binding,0)
		var current := binding.duplicate()
		current[changed] = "other"
		check(not router.receive(router.queued.token,good,current,facts,200), "wrong binding " + changed)
	router = Diagnostic.Router.new()
	router.request(facts,binding,0)
	check(not router.receive(router.queued.token,good,binding,{"actor":"princess","eligible":["explore"]},200),
			"stale eligibility rejected before showing")
	router = Diagnostic.Router.new()
	router.request(facts,binding,0)
	check(not router.receive(router.queued.token,good,binding,facts,15000) and router.status == "tempo limite", "hard deadline")
	router = Diagnostic.Router.new()
	router.request(facts,binding,0)
	old = router.queued.token.duplicate()
	router.cancel()
	router.request(facts,binding,10000)
	var fresh: Dictionary = router.queued.token.duplicate()
	check(not router.receive(old,good,binding,facts,10200) and router.receive(fresh,good,binding,facts,10200), "cancelled callback cannot replace newer request")

func scene_test() -> void:
	await position_pair(Vector3(-1.1,0,0.8),Vector3(0.75,0,0.8))
	for person: Actor in [acacia,favo]:
		person.brain.scorer.factors = {"explore":{},"flowers":{},"puddle":{},"ball":{}}
		person.activity = ""
	key(KEY_F5)
	check(panel.visible, "F5 opens preview")
	var person := panel.actor()
	var f := panel.facts(person)
	print("actual initial ", f.get("eligible", []))
	var attempts := panel.router.attempts
	var origin := life.result_serial
	check(life.get_node("Tap").outside_controls(panel.get_global_rect().get_center()) == false, "panel is not a world click")
	check(panel.request_sample(), "authorized alternatives at test positioning")
	for i in 100:
		if not panel.router.preview.is_empty():
			break
		await process_frame
	check(not panel.router.preview.is_empty() and panel.router.attempts == attempts + 1, "preview rendered from real fixture")
	check(life.result_serial == origin and not person.partnered, "preview does not trigger gameplay")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		check(img.save_png(fixture.path_join("preview.png")) == OK, "capture")
	var previous := panel.binding(person)
	panel.select_actor(1)
	check(panel.router.preview.is_empty() and panel.binding(panel.actor()).actor != previous.actor, "actor switch isolates previews")
	acacia.brain.fatigue = 0.9
	check(panel.facts(acacia).is_empty() and life.offer("company", acacia, false).cause == "needs_rest", "fatigue blocks preview and Company")
	key(KEY_F5)
	check(not panel.visible, "F5 closes without a pending request")

func sample_trace(sim: bool) -> void:
	var stream := FileAccess.open(fixture.path_join("trace.jsonl"),FileAccess.WRITE)
	var seen := 0
	await position_pair(Vector3(-1.1,0,0.8),Vector3(0.75,0,0.8))
	for person: Actor in [acacia,favo]:
		person.brain.scorer.factors = {"explore":{},"flowers":{},"puddle":{},"ball":{}}
		person.activity = ""
	if sim:
		panel.show()
		check(panel.request_sample(), "controlled valid request at start")
		OS.delay_msec(230)
		panel._process(0.0)
	for i in 300:
		if false:
			break
		await process_frame
	if sim:
		check(panel.router.accepted == 1, "controlled valid suggestion accepted")
	# Restore identical seeded game state after priming the preview.
	await position_pair(Vector3(-1.1,0,0.8),Vector3(0.75,0,0.8))
	for i in 2:
		var person: Actor = life.actors[i]
		person.rng.seed = 731 + i
		person.brain.scorer.random.seed = 1731 + i
	life.active_seconds = 0.0
	acacia.remaining = 0.0
	favo.remaining = 0.0
	for tick in 36000:
		await physics_frame
		if sim and tick % 150 == 0:
			if panel.router.pending.is_empty() and panel.router.preview.is_empty():
				panel.select_actor(floori(tick / 150.0) % 2)
				panel.request_sample()
		if tick % 30 != 0:
			continue
		var line: Array = []
		for person: Actor in [acacia,favo]:
			var point := person.position
			var dest := person.destination
			line.append([String(person.actor_id),String(person.state),person.activity,
					roundi(point.x*100000.0),roundi(point.z*100000.0),roundi(dest.x*100000.0),roundi(dest.z*100000.0),
					roundi(person.brain.fatigue*100000),roundi(person.company*100000),
					str(person.rng.state),str(person.brain.scorer.random.state),
					life.last_autonomous_decisions.get(person.actor_id,{})])
		line.append(events.slice(seen))
		seen = events.size()
		stream.store_line(JSON.stringify(line))
	stream.close()
	if sim:
		check(panel.router.attempts > 0, "simulated requests exercised during parity")
	print("P31_TRACE samples=1200 terminal=", events.size(), " accepted=", panel.router.accepted, " attempts=", panel.router.attempts)

func perf(sim: bool) -> void:
	await position_pair(Vector3(-1.1,0,0.8),Vector3(0.75,0,0.8))
	for person: Actor in [acacia, favo]:
		person.brain.scorer.factors = {"explore":{},"flowers":{},"puddle":{},"ball":{}}
		person.activity = ""
	if sim:
		key(KEY_F5)
	var durations: Array[float] = []
	var previous := Time.get_ticks_usec()
	for i in 900:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 120:
			durations.append((now-previous)/1000.0)
		previous = now
		if sim and i == 150:
			panel.request_sample()
		if i == 360:
			acacia.remaining = 0.0
			favo.remaining = 0.0
	durations.sort()
	print("P31_PERF frames=",durations.size()," p50=",durations[int(durations.size()*0.50)],
			" p95=",durations[int(durations.size()*0.95)]," p99=",durations[int(durations.size()*0.99)],
			" max=",durations.back()," attempts=",panel.router.attempts)
	if sim:
		check(panel.router.attempts > 0, "sim activity measured")

func run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	fixture = OS.get_environment(Life.TEST_ROOT)
	panel = life.get_node("Status/SimulatedReflection")
	if not life.isolated_profile() or not life.relationship.can_write or not panel.enabled:
		quit(2)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	life.interaction_finished.connect(record_event)
	for i in 2:
		var person: Actor = life.actors[i]
		person.rng.seed = 731 + i
		person.brain.scorer.random.seed = 1731 + i
	var mode := OS.get_cmdline_user_args()[0]
	match mode:
		"contract":
			contract()
			await scene_test()
		"trace-native", "trace-sim":
			await sample_trace(mode == "trace-sim")
		"perf-native", "perf-sim":
			await perf(mode == "perf-sim")
		_:
			failures += 1
	print("P31 ", mode, " ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
