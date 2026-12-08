extends SceneTree
var p
var out: String
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var mode := OS.get_cmdline_user_args()[0]
	out = OS.get_environment("FLOWERS_TEST_ROOT").path_join("evidence")
	p = load("res://pilot/episodic/episodic.tscn").instantiate()
	root.add_child(p)
	if not p.floral or not p.profile_admitted():
		quit(2)
		return
	var a = p.episodes[&"princess"]
	var f = p.episodes[&"pet"]
	match mode:
		"hold":
			p.set_physics_process(false)
			if not p._owns_episode_write():
				done(false)
				return
			p._individual_completed(&"princess", "rest")
			p._flush_episodes()
			print("QA OWNER READY")
			var deadline := Time.get_ticks_msec() + 25000
			while not FileAccess.file_exists(out + "-release") and Time.get_ticks_msec() < deadline:
				OS.delay_msec(30)
			done(p._owns_episode_write() and p.episode_write_status()=="salvo")
		"compete":
			var prior := FileAccess.get_sha256(p.episode_store.path)
			p._individual_completed(&"pet", "rest")
			print("QA SECOND locks=",p._owns_episode_write()," dirty=",p.episode_dirty," bytes_identical=",prior==FileAccess.get_sha256(p.episode_store.path))
			done(not p.session.writable and not p.writable and not p.flower_writable and p.episode_write_status()=="somente leitura" and p.episode_dirty and prior==FileAccess.get_sha256(p.episode_store.path))
		"limits":
			p.active_seconds = 2.0
			p.flower_interests[&"princess"].next_reinforcement = 32.00000000000001
			p.interests[&"princess"].next_reinforcement = 32.00000000000001
			var flowers = p.snapshot_flowers()
			var ring = p.snapshot_ring()
			var fv: bool = p.floral.valid_document({"flower_memory":{"version":1,"generation":1,"flowers":flowers}})
			var rv: bool = p.environmental.valid_document({"environmental_memory":{"version":1,"generation":1,"ring":ring}})
			print("QA LIMITS flowers=",JSON.stringify(flowers,"",true,true)," valid=",fv," ring=",JSON.stringify(ring,"",true,true)," valid=",rv)
			var ok: bool = fv and rv and flowers.princess.wait_s==30.0 and ring.princess.wait_s==30.0
			for sample in [30.0, -1.0, INF, -INF, NAN]:
				p.active_seconds=0.0
				p.flower_interests[&"princess"].next_reinforcement=sample
				p.interests[&"princess"].next_reinforcement=sample
				var ff = p.snapshot_flowers()
				var rr = p.snapshot_ring()
				if is_finite(sample):
					ok = ok and ff.princess.wait_s==clampf(sample,0.0,30.0) and rr.princess.wait_s==clampf(sample,0.0,30.0)
				else:
					ok = ok and ff.princess.wait_s==null and rr.princess.wait_s==null and not p.floral.valid_document({"flower_memory":{"version":1,"generation":1,"flowers":ff}}) and not p.environmental.valid_document({"environmental_memory":{"version":1,"generation":1,"ring":rr}})
			done(ok)
		"indicator":
			p._individual_completed(&"princess", "rest")
			p.flower_writable = false
			p._individual_completed(&"pet", "explore")
			var panel = p.get_node("Diagnostics/Status")
			panel.call("_process",1.0)
			print("QA PANEL dirty=",p.episode_dirty," source=",p.episode_source," text=",panel.text)
			done(p.episode_dirty and "Gravação: somente leitura" in panel.text)
		"seed":
			p.remember_visit(&"princess", &"ring", "concluída", false)
			p.remember_visit(&"pet", &"flowers", "concluída", false)
			p._flush_episodes()
			done(a.count()==1 and f.count()==1 and p.episode_write_status()=="salvo")
		"interrupt", "blocked":
			p._individual_completed(&"princess", "rest")
			p._flush_episodes()
			done(p.episode_dirty and p.episode_write_error and p.episode_write_status().begins_with("pendente"))
		"recover", "observe":
			print("RESTORED ",a.count(),"/",f.count()," source=",p.episode_source," locks=",p._owns_episode_write()," pre_tick=",p.active_seconds)
			var ok = a.count()==1 and f.count()==1 and a.latest().target==&"ring" and f.latest().target==&"flowers" and p.active_seconds==0 and p.episode_source=="principal"
			if mode=="observe":
				done(ok and not p._owns_episode_write() and FileAccess.file_exists(p.episode_store.path+".tmp"))
				return
			p._individual_completed(&"princess", "rest")
			p._flush_episodes()
			print("WRITE AFTER RESTART ",p.episode_source," locks=",p._owns_episode_write())
			done(ok and a.latest().order==2 and f.latest().order==1 and p.episode_write_status()=="salvo" and not FileAccess.file_exists(p.episode_store.path+".tmp"))
		"incompatible":
			var ok = not p.episode_store.compatible and a.count()==0 and f.count()==0
			p._individual_completed(&"princess", "rest")
			p._flush_episodes()
			done(ok and p.episode_dirty and p.episode_store.save_payload(p.episode_store.snapshot_payload(p.episodes))==ERR_UNAVAILABLE)
		"burst":
			p.set_physics_process(false)
			p._individual_completed(&"princess", "rest")
			var pending_first: bool = p.episode_write_status() == "pendente" and p.episode_confirmed == 0
			for i in 100:
				p._individual_completed(&"princess", "rest")
				p._individual_completed(&"pet", "explore")
			var full: bool = p.episode_pending_payload != "" and p.episode_coalesced >= 1
			var release := FileAccess.open(out+"-burst-release", FileAccess.WRITE)
			release.close()
			p._collect_episodes()
			var older_still_pending: bool = p.episode_confirmed < p.episode_revision and p.episode_write_status() == "pendente"
			p._flush_episodes()
			var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p.episode_store.path))
			print("BURST coalesced=",p.episode_coalesced," confirmed=",p.episode_confirmed," latest=",p.episode_revision," disk=",disk.actors.princess.back().order,"/",disk.actors.pet.back().order)
			done(pending_first and full and older_still_pending and p.episode_write_status()=="salvo" and p.episode_confirmed==201 and disk.actors.princess.size()==32 and disk.actors.pet.size()==32 and disk.actors.princess.front().order==70 and disk.actors.pet.front().order==69 and disk.actors.princess.back().order==101 and disk.actors.pet.back().order==100)
		"exitwrite":
			p._individual_completed(&"princess", "rest")
			p._individual_completed(&"pet", "explore")
			var path: String = p.episode_store.path
			p.free()
			var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
			var ok: bool = disk.actors.princess.size() == 1 and disk.actors.pet.size() == 1
			print("AUDIT exitwrite ", "PASS" if ok else "FAIL")
			quit(0 if ok else 1)
		"bench":
			await benchmark()
		"long":
			await prolonged()
		"base-long":
			await base_prolonged()
		"longread":
			var snapshot = JSON.parse_string(FileAccess.get_file_as_string(out))
			var current = JSON.parse_string(JSON.stringify([a.snapshot(), f.snapshot()]))
			print("LONG RESTORE ",a.count(),"/",f.count()," latest=",a.latest().order,"/",f.latest().order)
			done(p.active_seconds==0 and p.episode_source=="principal" and current==snapshot and a.count()==32 and f.count()==32 and p.session.source=="principal" and p.source=="principal" and p.flower_source=="principal")
		"visual1", "visual2":
			p.set_physics_process(false)
			if mode=="visual1":
				p.remember_visit(&"princess", &"ring", "concluída", false)
				p.remember_visit(&"pet", &"flowers", "concluída", false)
				p._flush_episodes()
			if a.count()!=1 or f.count()!=1 or p.active_seconds!=0:
				done(false)
				return
			var panel = p.get_node("Diagnostics/Status")
			panel.call("_process", 1.0)
			print("VISUAL: ",panel.text)
			if mode=="visual2" and (not "Episódios: principal" in panel.text or not "Gravação: sem alterações" in panel.text):
				done(false)
				return
			for i in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			done(img != null and img.save_png(out+"-"+mode+".png")==OK)
func done(ok: bool) -> void:
	print("AUDIT ", OS.get_cmdline_user_args()[0], " ", "PASS" if ok else "FAIL")
	p.free()
	quit(0 if ok else 1)
func benchmark() -> void:
	await process_frame
	var store = p.get("episode_store")
	var carry: Array[float] = []
	var idle: Array[float] = []
	var calls: Array[float] = []
	for i in 40:
		p._individual_completed(&"princess", "rest")
		p._individual_completed(&"pet", "explore")
	for i in 90:
		await process_frame
	for i in 360:
		var start := Time.get_ticks_usec()
		var event := i % 2 == 0
		if event:
			var start_save := Time.get_ticks_usec()
			p._individual_completed(&"princess" if i % 4 == 0 else &"pet", "rest" if i % 4 == 0 else "explore")
			calls.append((Time.get_ticks_usec() - start_save) / 1000.0)
		await process_frame
		var interval := (Time.get_ticks_usec() - start) / 1000.0
		if event:
			carry.append(interval)
		else:
			idle.append(interval)
	var drain_start := Time.get_ticks_usec()
	p._flush_episodes()
	print("QA bench drain_ms=", (Time.get_ticks_usec()-drain_start)/1000.0, " coalesced=", p.episode_coalesced)
	print("BENCH write=",stats(calls)," eventframes=",stats(carry)," idleframes=",stats(idle)," store=",store!=null," rendered=",root.size)
	done(store==null or (p.episode_write_status()=="salvo" and not p.episode_dirty))
func stats(xs: Array[float]) -> Array:
	xs.sort()
	return [xs[int(ceil(xs.size()*0.5))-1],xs[int(ceil(xs.size()*0.95))-1],xs.back()]
func prolonged() -> void:
	var a = p.episodes[&"princess"]
	var f = p.episodes[&"pet"]
	var last_a := 0
	var last_f := 0
	var dirty_frames := 0
	for i in 10800:
		await physics_frame
		if i % 45 == 0:
			p._individual_completed(&"princess", "rest")
		if i % 70 == 0:
			p._individual_completed(&"pet", "explore")
		var ao: int = a.latest().order if a.latest() else 0
		var fo: int = f.latest().order if f.latest() else 0
		if ao < last_a or fo < last_f or a.count()>32 or f.count()>32:
			print("LONG monotonicity/count FAIL frame=",i," order=",ao,"/",fo," previous=",last_a,"/",last_f)
			done(false)
			return
		if p.episode_dirty:
			dirty_frames += 1
			if dirty_frames==1:
				print("LONG first dirty frame=",i," src=",p.episode_source," locks=",p._owns_episode_write()," statuses=", flags())
		last_a = ao
		last_f = fo
	p._flush_episodes()
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify([a.snapshot(), f.snapshot()]))
	file.close()
	print("LONG frames=10800 sim_s=",p.active_seconds," orders=",last_a,"/",last_f," count=",a.count(),"/",f.count()," visits=",p.visit_serial,"/",p.flower_visit_serial," dirty_frames=",dirty_frames," end_dirty=",p.episode_dirty)
	done(last_a>=240 and last_f>=155 and a.count()==32 and f.count()==32 and not p.episode_dirty)

func flags() -> Array:
	return [p.session.writable,p.session.status,p.writable,p.write_status,p.flower_writable,p.flower_status]
func base_prolonged() -> void:
	var last: Array = []
	var first_failure := -1
	for i in 10800:
		await physics_frame
		if i % 45 == 0:
			p._individual_completed(&"princess", "rest")
		if i % 70 == 0:
			p._individual_completed(&"pet", "explore")
		var f := flags()
		if f!=last and (not f[0] or not f[2] or not f[4]) and first_failure<0:
			print("LONG BASE first read-only frame=",i," statuses=",f)
			first_failure=i
		last=f
	print("LONG BASE frames=10800 sim_s=",p.active_seconds," statuses=",last," visits=",p.visit_serial,"/",p.flower_visit_serial)
	done(first_failure < 0)
