extends SceneTree

const Scene := preload("res://pilot/memory/memory.tscn")
const Duo := preload("res://pilot/memory/duo.gd")
var failures: Array[String] = []
var suite_dir: String

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)

func setup(label: String):
	var lab := Scene.instantiate()
	lab.folder = suite_dir.path_join(label)
	root.add_child(lab)
	for actor in lab.actors:
		actor.wait_here()
		actor.brain.fatigue = 0.1
		actor.company = 0.5
	return lab

func close_to(value: float, target: float) -> bool:
	return absf(value - target) < 0.000001

func trajectory(label: String, initiator: int, player: bool) -> void:
	var lab = setup(label)
	var leader = lab.actors[initiator]
	var other = lab.actors[1 - initiator]
	var profiles: Dictionary = lab.session.duo.profiles
	# Two clear lanes; the same approach and stroll for either initiator.
	lab.actors[0].position = Vector3(-0.39, 0.06, -0.22)
	lab.actors[1].position = Vector3(-1.15, 0.06, 3.42)
	for tick in 12:
		await physics_frame
	var initial_distance: float = leader.position.distance_to(other.position)
	var stroll: Array = []
	var together := false
	var phases := []
	if player:
		lab.invite(leader, true)
	else:
		leader.company = 0.95
	for tick in 750:
		await physics_frame
		if phases.is_empty() or phases.back() != lab.phase:
			phases.append(lab.phase)
		if lab.phase == &"passeio" and stroll.is_empty():
			check(leader.position.distance_to(other.position) < initial_distance - 0.4, label + " approach")
			stroll = [leader.position, other.position]
		if lab.phase == &"companhia":
			together = true
		if lab.result == "conclusão":
			break
	print(label, " ", phases, " seq=", lab.session.duo.last_seq, " weights=", profiles.princess.weight, "/", profiles.pet.weight)
	check(together and stroll.size() == 2 and leader.position.distance_to(stroll[0]) > 0.5 and other.position.distance_to(stroll[1]) > 0.5, label + " stroll")
	check(lab.result == "conclusão" and lab.inviter == leader and lab.session.duo.last_seq == 1, label + " terminal")
	check(close_to(profiles[leader.actor_id].weight, 0.55 if player else 0.60), label + " initiator")
	check(close_to(profiles[other.actor_id].weight, 0.55), label + " partner")
	for actor in lab.actors:
		var p = profiles[actor.actor_id]
		check(p.memory.ages == {"company": 0} and p.counts.completed == 1 and not actor.partnered, label + " individual state")
	lab.finish("conclusão", "replay")
	check(lab.session.duo.last_seq == 1, "L03 duplicate finish")
	lab.free()

func individual() -> void:
	var lab = setup("individual")
	var a = lab.actors[0]
	var f = lab.actors[1]
	var duo: Duo = lab.session.duo
	var p = duo.profiles.princess
	var other: Dictionary = duo.profiles.pet.snapshot()
	check(duo.last_seq == 0 and duo.profiles.keys() == Duo.IDS and p.weight == 0.5 and other.company_weight == 0.5, "L01 neutral")
	check(a.brain.memory == p.memory and a.brain.memory != f.brain.memory, "L01 separate brains")
	p.weight = 0.70
	p.memory.completed("company")
	duo.advance(1000)
	check(p.memory.novelty("company") == 0.0, "L05 no wall-clock expiry")
	for i in 4:
		if i % 2 == 0:
			a.walk_to(a.position)
		else:
			a.state = &"rest"
			a.remaining = 0.01
		a._physics_process(1.0 / 60.0)
		check(duo.last_seq == i + 1, "L05 one terminal per arrival/rest")
		check(p.memory.novelty("company") == (i + 1) / 4.0, "L05 novelty horizon")
	check(close_to(p.weight, 0.68) and p.alternatives == 0 and duo.profiles.pet.snapshot() == other, "L01/L05 independent decay")
	a.walk_to(a.position + Vector3.RIGHT)
	a.remaining = 0.001
	a._physics_process(1.0 / 60.0)
	a.walk_to(a.position + Vector3.RIGHT)
	a.start_walk() # Same retry used by is_on_wall().
	check(duo.last_seq == 4, "L05 timeout/blocked retry")
	lab.free()

func reject_and_cancel() -> void:
	var lab = setup("reject")
	var a = lab.actors[0]
	var f = lab.actors[1]
	var duo: Duo = lab.session.duo
	var p = duo.profiles.princess
	f.brain.fatigue = 0.8
	for repeat in 12:
		lab.invite(a, true)
	check(duo.last_seq == 0 and lab.counts["convite/jogador"] == 1, "L03 clicks")
	lab._physics_process(0)
	lab.invite(a, true)
	lab.finish("recusa", "replay")
	check(duo.last_seq == 1 and lab.phase == &"livre", "L03 cooldown/refusal")
	for blocked: bool in [false, true]:
		f.brain.fatigue = 0.1
		for actor in lab.actors:
			actor.wait_here()
		lab.cooldown = 0
		lab.invite(a, true)
		lab._physics_process(0)
		a.blocked = blocked
		lab.deadline = 1.0 if blocked else 0.0
		lab._physics_process(0)
		lab.finish("cancelamento", "replay")
	check(duo.last_seq == 3 and p.counts == {"completed": 0, "refused": 1, "cancelled": 2} and p.counts == duo.profiles.pet.counts, "L03 counts")
	check(p.memory.ages.is_empty() and p.weight == 0.5 and p.wait_s == 0, "L03 neutral")
	var event := duo.terminal("company", "pet", "player", "completed", "completed")
	var before := duo.snapshot(0)
	for mutation: Dictionary in [{"seq": 3}, {"seq": true}, {"stage": "invite"}, {"activity": "tap"},
			{"participant_ids": ["pet", "pet"]}, {"participant_ids": ["pet"]}, {"initiator_id": "unknown"},
			{"origin": "touch"}, {"reason": "timeout"}, {"version": 2}, {"outcome": "waiting"}]:
		var invalid := event.duplicate(true)
		invalid.merge(mutation, true)
		check(not duo.apply(invalid) and duo.snapshot(0) == before, "L03 invalid/replay")
	lab.free()

func bounds() -> void:
	var duo := Duo.new()
	var p = duo.profiles.princess
	for i in 102:
		if i == 1:
			duo.advance(29.99)
		elif i >= 2:
			duo.advance(30)
		var event := duo.terminal("company", "princess", "autonomous", "completed", "completed")
		check(duo.apply(event) and not duo.apply(event), "L04 exactly once")
		if i == 1:
			check(close_to(p.weight, 0.6) and p.counts.completed == 2, "L04 wait")
		if i == 2:
			check(close_to(p.weight, 0.68), "L04 elapsed wait")
	check(p.weight == 0.85 and p.counts.completed == 102, "L04 cap")
	p.counts.completed = 9999
	duo.apply(duo.terminal("company", "pet", "player", "completed", "completed"))
	check(p.counts.completed == 9999 and p.memory.ages.size() == 1 and JSON.stringify(duo.snapshot(1)).length() < 1024, "L04 bounded")
	duo.last_seq = Duo.LIMIT
	check(not duo.apply(duo.terminal("rest", "pet", "autonomous", "completed", "completed")), "L04 sequence limit")

func decisions() -> void:
	var lab = setup("decision")
	var a = lab.actors[0]
	var f = lab.actors[1]
	var duo: Duo = lab.session.duo
	a.company = 0.70
	lab._physics_process(0)
	check(lab.phase == &"livre" and close_to(duo.score("princess", a.company), 0.70), "L06 neutral threshold")
	print("L06 companhia=0.70 peso=0.50 score=", duo.score("princess", a.company), " fase=", lab.phase)
	duo.profiles.princess.weight = 0.75
	var position_before: Vector3 = f.position
	for gate in ["fatigue", "rest", "cooldown", "distance"]:
		a.brain.fatigue = 0.70 if gate == "fatigue" else 0.1
		a.state = &"rest" if gate == "rest" else &"idle"
		lab.cooldown = 1.0 if gate == "cooldown" else 0.0
		f.position = position_before + Vector3.RIGHT * 15 if gate == "distance" else position_before
		lab._physics_process(0)
		check(lab.phase == &"livre", "L06 gate " + gate)
	f.position = position_before
	for recipient in ["tired", "low", "threshold"]:
		f.brain.fatigue = 0.7 if recipient == "tired" else 0.1
		f.company = 0.21 if recipient == "low" else 0.22
		lab.cooldown = 0.0
		lab._physics_process(0)
		check(lab.phase == &"convite" and lab.inviter == a and close_to(duo.score("princess", a.company), 0.75), "L06 learned choice")
		if recipient == "threshold":
			print("L06 companhia=0.70 peso=0.75 score=", duo.score("princess", a.company), " fase=", lab.phase)
		lab._physics_process(0)
		check(lab.result == ("aceito" if recipient == "threshold" else "recusa") and duo.profiles.princess.weight == 0.75, "L06 recipient " + recipient)
	lab.free()
	lab = setup("ties")
	a = lab.actors[0]
	f = lab.actors[1]
	a.company = 0.72
	f.company = 0.72
	check(lab.select_initiator() == a and lab.select_initiator() == f, "L06 stable rotating ties")
	lab.session.duo.profiles.pet.weight = 0.8
	check(lab.select_initiator() == f, "L06 highest score")
	lab.free()

func run() -> void:
	suite_dir = OS.get_temp_dir().path_join("duo-learning-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	individual()
	await trajectory("L02-princess", 0, false)
	await trajectory("L02-pet", 1, false)
	await trajectory("L02-player", 1, true)
	reject_and_cancel()
	bounds()
	decisions()
	print("L01–L06 ", "PASS" if failures.is_empty() else failures)
	quit(0 if failures.is_empty() else 1)
