extends "res://tests/first_life_integration.gd"

func run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	fixture = OS.get_environment(Life.TEST_ROOT)
	if not life.isolated_profile() or not life.relationship.can_write:
		quit(2)
		return
	life.interaction_finished.connect(record_event)
	var args := OS.get_cmdline_user_args()
	var seed_value := int(args[1])
	for i in life.actors.size():
		life.actors[i].rng.seed = seed_value * 10 + i
		life.actors[i].brain.scorer.random.seed = seed_value * 20 + i
	life.relationship_enabled = args[0] == "on"
	# Both arms start with the same high synthetic bond to test the largest available effect.
	life.relationship.familiaridade = 1000
	life.relationship.confianca = 1000
	life.relationship.afinidade = 1000
	failures += await InfluenceQA.new().observe_session(self, life, events)
	var completions := events.filter(func(e: Dictionary) -> bool: return e.id == "company" and e.outcome == "completed" and e.origin == "autonomous").size()
	print("P24_AB ", args[0], " seed=", seed_value, " company=", completions, " terminals=", events.size(), " ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
