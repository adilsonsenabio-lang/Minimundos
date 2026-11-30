extends SceneTree

const Model := preload("res://ai/garden_model.gd")
const Action := preload("res://ai/action_candidate.gd")
const Snapshot := preload("res://ai/world_snapshot.gd")
const Scorer := preload("res://ai/utility_scorer.gd")
const Memory := preload("res://ai/experience_memory.gd")

var failures := 0
var checks := 0


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FALHOU: ", message)


func _initialize() -> void:
	var safety_ok := test_safety()
	var variety_ok := test_variety()
	var autonomy_ok := test_autonomy()
	expect(safety_ok and variety_ok and autonomy_ok, "todas as rotinas chegaram ao fim")
	print("BASE verificações=%d falhas=%d" % [checks, failures])
	quit(1 if failures else 0)


func test_safety() -> bool:
	var model := Model.new()
	var action := model.actions[0]
	expect(model.invite(action.id), "convite alcançável")
	expect(not model.executor.start(action, model.snapshot()), "uma ação por ator")
	model.step(0.1)
	var anchor := model.executor.position
	expect(anchor.length() > 0.0 and anchor.length() <= 0.24001, "movimento contínuo")
	model.paused = true
	model.step(10)
	expect(model.executor.position == anchor and not model.invite("sombra"), "pausa")
	model.paused = false
	model.places.erase(action.id)
	model.step(0.2)
	expect(model.executor.active == null and model.cancelled == 1 and model.completed == 0, "alvo removido no percurso")
	expect(model.invite("flores"), "convite substituto")
	model.step(1.6)
	expect(model.executor.phase == "interagindo", "chegou para interagir")
	model.blocked["flores"] = true
	model.step(0.1)
	expect(model.executor.active == null and model.completed == 0 and model.cancelled == 2, "bloqueio durante interação")
	for id: String in model.places:
		model.blocked[id] = true
	model.step(0.1)
	expect(model.executor.active == null and model.scorer.factors.is_empty(), "nenhum elegível")
	model.blocked.clear()
	expect(model.invite("flores") and model.invite("sombra") and model.cancelled == 3, "interrupção explícita")
	model.executor.cancel()
	model.places["sombra"] = Vector2(6.2, 0.0)
	expect(not model.invite("sombra"), "alvo fora do disco")
	model.executor.position = Vector2(6.2, 0.0)
	expect(not model.invite("flores"), "ator fora do disco")
	model.executor.position = Vector2(-5.9, 0.0)
	model.places["sombra"] = Vector2(5.9, 0.0)
	expect(not model.snapshot().positions.has("sombra"), "alvo fora da percepção")
	return true


func symmetric_trace(initial_seed: int, remember: bool, count: int, reverse: bool = false) -> Array[String]:
	var list: Array[Action] = []
	var places := {}
	for group: String in Model.NEUTRAL.keys().slice(0, count):
		list.append(Action.new(group, group, 1.0))
		places[group] = Vector2.RIGHT
	if reverse:
		list.reverse()
	var world := Snapshot.new(Vector2.ZERO, false, places, {}, Model.NEUTRAL, Model.NEUTRAL)
	var memory := Memory.new()
	var scorer := Scorer.new(initial_seed)
	var trace: Array[String] = []
	for i in 100:
		var chosen := scorer.choose(world, list, memory, {})
		if chosen == null or not chosen.eligible(world):
			return []
		trace.append(chosen.category)
		if remember:
			memory.completed(chosen.id)
	return trace


func metrics(trace: Array[String]) -> Dictionary:
	var histogram := {}
	var longest := 0
	var run := 0
	var previous := ""
	for group in trace:
		histogram[group] = int(histogram.get(group, 0)) + 1
		run = run + 1 if group == previous else 1
		longest = maxi(run, longest)
		previous = group
	var entropy := 0.0
	for n: int in histogram.values():
		var p := float(n) / trace.size()
		entropy -= p * log(p) / log(3.0)
	return {"distribuicao": histogram, "entropia": entropy, "sequencia": longest}


func test_variety() -> bool:
	for initial_seed: int in [7, 41, 2026]:
		var trace := symmetric_trace(initial_seed, true, 3)
		var result := metrics(trace)
		expect(trace.size() == 100 and result.distribuicao.size() == 3 and result.sequencia <= 3, "diversidade")
		expect(trace == symmetric_trace(initial_seed, true, 3, true), "replay inclusive com catálogo invertido")
		print("VARIEDADE seed=", initial_seed, " memória=", result, " controle=", metrics(symmetric_trace(initial_seed, false, 3)))
	var solo := symmetric_trace(41, true, 1)
	expect(solo.size() == 100 and metrics(solo).sequencia == 100, "única opção legítima")
	return true


func test_autonomy() -> bool:
	for profile: String in Model.PROFILES:
		var model := Model.new(41)
		model.profile = profile
		var visits := {}
		var valid := true
		for frame in 18000:
			model.step(1.0 / 60.0)
			var current := model.executor.active
			if current != null:
				visits[current.id] = true
				valid = valid and current.eligible(model.snapshot())
			valid = valid and model.executor.position.length() <= Snapshot.RADIUS
		expect(valid and model.cancelled == 0, "rota e decisões livres válidas")
		expect(visits.size() == 4 and model.completed >= 40, "cinco minutos autônomos")
		print("PERFIL ", profile, " conclusões=", model.completed, " objetos=", visits.keys())
	return true
