extends SceneTree
const Traits = preload("res://prototype/minilife_ai/hybrid/diary/reflection_context.gd")
const Contract = preload("res://prototype/minilife_ai/hybrid/diary/cloud_memory_contract.gd")
class ActorStub extends Node:
	var actor_id := &"pet"
	var brain := {"memory":{"ages":{}},"fatigue":0.12,"curiosity":0.8}
class LifeStub extends Node:
	func environment_affinity(_id,_actor): return 0.66
	func company_tendency(_id): return 0.2
	func ring_tendency(_id): return 0.4
func _initialize() -> void:
	var actor := ActorStub.new()
	var life := LifeStub.new()
	var recent := {"id":"ball","serial":3,"actor":"pet","traco":"brincadeira","preferencia":"habitual","emocao":"Alegria","cansaco":"baixo","curiosidade":"alta","origem":"player","outcome":"completed","lembranca":"outro_episodio_confirmado"}
	var context := Traits.snapshot(life,actor,recent,{},false)
	var m1 := recent.merged({"serial":2,"origem":"autonomous"},true)
	var m2 := recent.merged({"serial":1,"origem":"player"},true)
	var o := Contract.build(context,[recent,m1,m2])
	var no_contrast := Contract.build(context,[recent,m2])
	var checks := [context.emocao=="Alegria",context.origem=="player",o.version==2,o.memorias.size()==2,
		Contract.native_baseline(o)=="m1",o.memorias[1].id=="m2" and o.memorias[1].context=="player",no_contrast.memorias.is_empty()]
	print("MM_HYBRID_FOCUSED_PREFLIGHT ",checks)
	life.free()
	actor.free()
	quit(0 if not checks.has(false) else 3)
