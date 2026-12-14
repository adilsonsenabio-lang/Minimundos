extends RefCounted

const Life := preload("res://world/first_life_runtime.gd")
const Actor := preload("res://world/island_actor.gd")
const Brain := preload("res://pilot/lab/brain.gd")

var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func score_cases() -> void:
	var options: Array[Brain.Action] = [Brain.Action.new("ball", "ball", 0.0), Brain.Action.new("explore", "explore", 0.0)]
	var places := {"ball": Vector2.ZERO, "explore": Vector2.ZERO}
	var needs := {"ball": 0.6, "explore": 0.6}
	var affinities := {"ball": 0.5, "explore": 0.5}
	var tied := Brain.Snapshot.new(Vector2.ZERO, false, places, {}, needs, affinities)
	var memory := Brain.Memory.new()
	var scorer := Brain.Scorer.new(1)
	var neutral := Brain.Scorer.new(1)
	var baseline_wins := 0
	var adjusted_wins := 0
	for i in 100:
		var baseline := scorer.choose(tied, options, memory, {})
		var unchanged := neutral.choose(tied, options, memory, {}, {"explore": 0.0})
		check(baseline.id == unchanged.id and scorer.random.state == neutral.random.state,
				"D02 zero adjustment preserves tie decisions and RNG state")
		check(neutral.factors["explore"].total == scorer.factors["explore"].total, "D02 neutral score parity")
		var matched := Brain.Scorer.new(i + 1)
		var weighted := Brain.Scorer.new(i + 1)
		baseline_wins += int(matched.choose(tied, options, memory, {}).id == "explore")
		var adjusted := weighted.choose(tied, options, memory, {}, {"explore": 0.05})
		adjusted_wins += int(adjusted.id == "explore")
	check(baseline_wins > 0 and baseline_wins < adjusted_wins and adjusted_wins == 100, "D03 balanced choices respond to the adjustment")

	var close := Brain.Snapshot.new(Vector2.ZERO, false, places, {},
			{"ball": 0.64, "explore": 0.6}, affinities)
	check(scorer.choose(close, options, memory, {}).id == "ball"
			and scorer.choose(close, options, memory, {}, {"ball": -0.04}).id == "explore",
			"D03 a slight initial preference for the ball yields to a bounded reluctance to repeat it")
	var blocked := Brain.Snapshot.new(Vector2.ZERO, false, places, {"ball": true}, needs, affinities)
	check(scorer.choose(blocked, options, memory, {}, {"ball": 0.05}).id == "explore"
			and not scorer.factors.has("ball"), "D05 an unsafe candidate does not reach scoring")
	var full := Brain.Snapshot.new(Vector2.ZERO, false, places, {}, {"ball": 1.0, "explore": 1.0},
			{"ball": 1.0, "explore": 1.0})
	scorer.choose(full, options, memory, {"ball": 1.0, "explore": 1.0}, {"ball": 0.5, "explore": -0.5})
	check(scorer.factors.ball.total == 1.0 and scorer.factors.ball.emotion == 0.0
			and is_equal_approx(scorer.factors.explore.emotion, -0.05), "D04 hard bounds at full score")
	var totals := {}
	for i in 120:
		scorer.choose(tied, options, memory, {}, {"ball": -0.5, "explore": 0.5})
		if i == 0:
			totals = scorer.factors.duplicate(true)
		check(scorer.factors == totals, "D04 re-scoring the same inputs cannot accumulate adjustments")
	check(is_equal_approx(totals.ball.emotion, -0.05) and is_equal_approx(totals.explore.emotion, 0.05),
			"D04 both limits are enforced")
	print("D02/D03 tied choices across 100 calls: exploration without influence=", baseline_wins,
			"; with +0.05=", adjusted_wins, ". D04 effective adjustments=", totals.ball.emotion,
			" / ", totals.explore.emotion)


func check_tendencies(life: Life) -> void:
	var cases := [
		["ball", "ball_contact", "ball", -0.022],
		["puddle", "observed_dry_bank", "explore", 0.020],
		["rest", "completed", "explore", 0.0105],
		["company", "passearam juntos", "company", -0.020],
		["flowers", "concluída", "flowers", -0.018],
	]
	for example: Array in cases:
		var state := Life.Emotion.new(&"pet")
		state.record({"actor": &"pet", "serial": 1, "id": example[0], "cause": example[1], "outcome": "completed"})
		var adjustment := life.emotional_adjustments(state.snapshot())
		check(adjustment.size() == 1 and is_equal_approx(adjustment.get(example[2], 0.0), example[3]),
				"D03 each allowed terminal cause yields its one documented tendency")


func press(tree: SceneTree, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	tree.root.push_input(event)


func check_decisions(tree: SceneTree, life: Life) -> int:
	score_cases()
	check_tendencies(life)
	var acacia: Actor = life.actors[0]
	var favo: Actor = life.actors[1]
	check(not life.emotional_influence_enabled and not life.emotion_diagnostic.visible, "D09 opt-in defaults off")
	press(tree, KEY_F4)
	check(not life.emotional_influence_enabled, "D09 F4 is reserved for the open diagnostic")
	press(tree, KEY_F3)
	check(life.emotion_diagnostic.visible and "Influência desligada" in life.emotion_diagnostic.text, "D09 F3 exposes off state")

	life.cooldown = INF
	life.ring_cooldown = INF
	life.flower_cooldown = INF
	life.environment_retry = {"ball": INF, "puddle": INF}
	var actor_random := acacia.rng.state
	var scorer_random := acacia.brain.scorer.random.state
	life.decide(acacia)
	var disabled: Dictionary = life.last_autonomous_decisions[acacia.actor_id]
	var disabled_factors := acacia.brain.scorer.factors.duplicate(true)
	var disabled_goal := acacia.destination
	var disabled_actor_rng := acacia.rng.state
	var disabled_scorer_rng := acacia.brain.scorer.random.state
	life.refresh_emotion_diagnostic()
	check("desligada" in life.emotion_diagnostic.text and "Escolha:" in life.emotion_diagnostic.text, "D09 last autonomous choice is visible")

	acacia.activity = ""
	acacia.state = &"idle"
	acacia.rng.state = actor_random
	acacia.brain.scorer.random.state = scorer_random
	press(tree, KEY_F4)
	life.decide(acacia)
	var neutral: Dictionary = life.last_autonomous_decisions[acacia.actor_id]
	check(life.emotional_influence_enabled and neutral.action == disabled.action and neutral.status == "neutra"
			and neutral.contribution == 0.0 and acacia.brain.scorer.factors == disabled_factors
			and acacia.destination == disabled_goal and acacia.rng.state == disabled_actor_rng
			and acacia.brain.scorer.random.state == disabled_scorer_rng, "D02 neutral scene choice and both RNGs match")

	# Complete the actual rest timer before asking the scene to score again.
	acacia.start_individual("rest", acacia.position, 0.2, "autonomous")
	for tick in 20:
		await tree.physics_frame
	var emotion: Dictionary = life.emotions[acacia.actor_id].snapshot()
	var serene: Dictionary = life.last_autonomous_decisions[acacia.actor_id]
	check(emotion.emotion == "Tranquilidade" and emotion.event.id == "rest"
			and serene.action == "explore" and serene.contribution > 0.0
			and serene.contribution <= 0.03, "D03 real rest completion biases the next safe exploration")
	check(life.emotions[favo.actor_id].snapshot().emotion == "Neutra", "D07 Acácia's rest does not bias Favo")
	life.refresh_emotion_diagnostic()
	check("Escolha: Exploração" in life.emotion_diagnostic.text and serene.status in life.emotion_diagnostic.text,
			"D09 F3 shows chosen action and effective positive contribution")

	acacia.activity = ""
	acacia.state = &"idle"
	acacia.remaining = INF
	acacia.brain.fatigue = 0.67
	acacia.brain.curiosity = 1.0
	life.decide(acacia)
	var required: Dictionary = life.last_autonomous_decisions[acacia.actor_id]
	check(required.action == "rest" and required.contribution == 0.0 and required.status == "descanso obrigatório"
			and acacia.brain.scorer.factors.keys() == ["rest"], "D05 fatigue gate takes priority over a real active emotion")
	check(life.offer("ball", acacia, true).cause in ["resting", "needs_rest"], "D05 player request cannot override rest")
	var home := Actor.flat(life.ball.position)
	acacia.position = home + Vector3.LEFT * 2.0
	favo.position = home + Vector3.FORWARD * 2.0
	for actor: Actor in [acacia, favo]:
		actor.activity = ""
		actor.state = &"idle"
		actor.remaining = INF
		actor.brain.fatigue = 0.12
		actor.brain.curiosity = 0.44
	life.environment_retry.clear()
	for tick in 3:
		await tree.physics_frame
	check(life.offer("ball", favo, false).cause == "eligible" and life.offer("ball", acacia, false).cause == "object_interest",
			"D07 the existing differences in preferences determine eligibility with influence on")
	print("D02 scene action=", neutral.action, "; D03 causal rest choice=", serene,
			"; D05 fatigue=0.67 choice=", required, "; D07 Favo admits ball and Acácia declines at equal needs")
	return failures


func observe_session(tree: SceneTree, life: Life, events: Array[Dictionary]) -> int:
	check(not life.emotional_influence_enabled, "D06 starts from default off")
	life.emotional_influence_enabled = true
	var counts: Dictionary[StringName, Dictionary] = {&"princess": {}, &"pet": {}}
	var previous := {}
	var last_completion := {&"princess": 0, &"pet": 0}
	var consecutive := {&"princess": 0, &"pet": 0}
	var longest_run := 0
	var max_gap := 0.0
	var event_index := 0
	var max_delta := 0.0
	for tick in 36000:
		await tree.physics_frame
		for actor: Actor in life.actors:
			for factors: Dictionary in actor.brain.scorer.factors.values():
				var delta: float = factors.get("emotion", 0.0)
				max_delta = maxf(max_delta, absf(delta))
				check(absf(delta) <= 0.0500001 and factors.total >= 0.0 and factors.total <= 1.0, "D06 scores stay bounded")
			if tick % 30 == 0:
				check(actor.dry(actor.position, actor.body.radius) and absf(actor.position.y) < 0.05,
						"D05/D06 the actor stays on dry ground")
		while event_index < events.size():
			var event := events[event_index]
			event_index += 1
			if event.outcome != "completed":
				continue
			var actor_counts := counts[event.actor]
			actor_counts[event.id] = actor_counts.get(event.id, 0) + 1
			consecutive[event.actor] = consecutive[event.actor] + 1 if previous.get(event.actor) == event.id else 1
			longest_run = maxi(longest_run, consecutive[event.actor])
			max_gap = maxf(max_gap, (tick - last_completion[event.actor]) / 60.0)
			last_completion[event.actor] = tick
			previous[event.actor] = event.id
	for id in counts:
		check(counts[id].size() >= 4 and counts[id].get("rest", 0) > 0 and counts[id].get("explore", 0) > 0,
				"D06 each actor maintains a diverse routine with rest and exploration")
		max_gap = maxf(max_gap, (36000 - last_completion[id]) / 60.0)
	check(longest_run <= 6 and max_gap < 40.0 and max_delta > 0.0,
			"D06 no repeated activity loop or stall under an actively applied adjustment")
	print("D06 fixed run: active seconds=", life.active_seconds, "; completions=", counts, "; longest repeat=",
			longest_run, "; longest completion gap (s)=", max_gap, "; max |delta|=", max_delta)
	return failures
