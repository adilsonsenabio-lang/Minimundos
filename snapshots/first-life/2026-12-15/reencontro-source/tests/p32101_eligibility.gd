extends "res://tests/p324_check.gd"

func run() -> void:
	seed(3210)
	if OS.has_environment("MINIMUNDOS_P324_ONE_SYNTHETIC_REQUEST") or change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	panel = life.get_node("Status/SimulatedReflection")
	if not life.isolated_profile() or not panel.enabled or paused:
		quit(2)
		return
	var rows: Array = []
	var started := Time.get_ticks_usec()
	var origin := Engine.get_physics_frames()
	var step := 0
	while Time.get_ticks_usec() - started < 20000000:
		await physics_frame
		var tick := Engine.get_physics_frames() - origin
		if tick < step:
			continue
		step = tick + 6
		for actor: Actor in life.actors:
			var f := panel.facts(actor)
			var kept: Array = []
			for a in f.get("eligible", []):
				if a in ["explore","flowers","puddle","ball"]:
					kept.append(a)
			var router := Diagnostic.Router.new()
			var eligible := kept.size() >= 2
			var admitted := router.request(f,panel.binding(actor),Time.get_ticks_msec(),Callable(),false)
			if not eligible and admitted:
				print("E04: inequivalent guard; test stopped")
				quit(2)
				return
			rows.append({"actor":str(actor.actor_id),"tick":tick,"ms":float(Time.get_ticks_usec()-started)/1000.0,
				"eligible":kept,"raw_eligible":f.get("eligible",[]),"probe_admitted":admitted,
				"state":str(actor.state),"activity":actor.activity,"fatigue":actor.brain.fatigue,
				"curiosity":actor.brain.curiosity,"company":actor.company,"position":str(actor.position)})
			router.cancel()
		if paused or panel.local_probe != null:
			quit(2)
			return
	var out := FileAccess.open(OS.get_environment("MM32101_OUT"),FileAccess.WRITE)
	if not out:
		quit(2)
		return
	out.store_string(JSON.stringify({"rows":rows,"renderer":RenderingServer.get_video_adapter_name(),"issued":0,
		"active_seconds":life.active_seconds,"generator_started":false,"version":1}))
	out.close()
	quit()
