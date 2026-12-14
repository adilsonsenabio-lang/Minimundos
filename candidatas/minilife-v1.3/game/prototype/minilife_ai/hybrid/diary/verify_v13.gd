extends SceneTree

const Model := preload("res://prototype/minilife_ai/hybrid/diary/reflection_influence.gd")
const Scorer := preload("res://ai/utility_scorer.gd")
const Snapshot := preload("res://ai/world_snapshot.gd")
const Memory := preload("res://ai/experience_memory.gd")
const Action := preload("res://ai/action_candidate.gd")

func compare(params: Dictionary, adjustments: Dictionary) -> String:
	var option: Array[Action] = [Action.new("ball", "ball", 0.0), Action.new("rest", "rest", 0.0)]
	var w := Snapshot.new(Vector2.ZERO, false, {"ball": Vector2.ZERO, "rest": Vector2.ZERO}, {},
		params, {"ball": 0.5, "rest": 0.5})
	return Scorer.new(22).choose(w, option, Memory.new(), {}, adjustments).id

func _initialize() -> void:
	var store := Model.new()
	var fact := {"actor": "pet", "id": "ball", "serial": 1, "preferencia": "habitual", "cansaco": "baixo"}
	var reflect := {"olhar": "apreco", "foco": "episodio"}
	var allowed: Array[String] = ["ball", "rest"]
	var no_ball: Array[String] = ["rest"]
	var first := store.accept(&"pet", fact, reflect, 100)
	var checks := [not first.is_empty(),
		store.accept(&"princess", fact, reflect, 100).is_empty(),
		store.accept(&"pet", fact, reflect, 101).is_empty(),
		store.take(&"princess", allowed, false, 102).is_empty(),
		store.take(&"pet", allowed, true, 103).is_empty(),
		store.take(&"pet", no_ball, false, 104).is_empty()]
	var second := fact.duplicate()
	second["serial"] = 2
	checks.append(not store.accept(&"pet", second, reflect, 105).is_empty() and store.signals.size() == 1)
	var taken := store.take(&"pet", allowed, false, 106)
	checks.append(taken.get("serial") == 2 and taken.get("status") == "consumed" and store.take(&"pet", allowed, false, 107).is_empty())
	var weights := Model.overlay({}, taken)
	var near := {"ball": 0.48, "rest": 0.50}
	var far := {"ball": 0.10, "rest": 0.90}
	checks.append(compare(near,{}) == "rest" and compare(near,weights) == "ball")
	checks.append(compare(far,weights) == "rest")
	checks.append(store.accept(&"pet", second, {"olhar":"apreco","foco":"episodio","extra":1},108).is_empty())
	checks.append(store.accept(&"pet", second, {"olhar":"apreco","foco":"lembranca"},108).is_empty())
	checks.append(store.accept(&"pet", second, reflect, 108).is_empty())
	second["serial"] = 3
	store.accept(&"pet", second, reflect, 108)
	checks.append(store.take(&"pet",allowed,false,45108).get("status") == "expired" and store.signals.is_empty())
	print("MINILIFE_V13_FOCAL ", checks)
	quit(1 if checks.has(false) else 0)

