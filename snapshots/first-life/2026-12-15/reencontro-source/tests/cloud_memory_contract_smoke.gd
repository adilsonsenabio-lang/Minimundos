extends SceneTree
const Contract := preload("res://prototype/minilife_ai/hybrid/diary/cloud_memory_contract.gd")
func _initialize() -> void:
	var f := {"actor":"princess","id":"ball","emocao":"Encanto","traco":"companhia",
		"preferencia":"habitual","cansaco":"baixo","curiosidade":"moderada","serial":7,"name":"private"}
	var old := f.merged({"serial":6,"outcome":"completed"}, true)
	var other := old.merged({"actor":"pet"}, true)
	var distant := old.merged({"serial":4,"emocao":"Curiosidade"}, true)
	var pending := old.merged({"serial":2,"outcome":"pending"}, true)
	var ctx := Contract.build(f,[other,old,old,pending,distant])
	var offered: Array = ctx.get("memorias", [])
	var tests := [
		offered.size() == 2,
		not ctx.has("name") and not ctx.has("serial"),
		offered[0] == {"id":"m1","mood":"Encanto"},
		offered[1] == {"id":"m2","mood":"Curiosidade"},
		Contract.native_baseline(ctx) == "m1",
		Contract.parse('{"memory_id":"m1"}',offered).get("memory_id") == "m1",
		Contract.parse('{"memory_id":null}',offered).get("accepted") == true,
		Contract.parse('{"memory_id":"m3"}',offered).is_empty(),
		Contract.parse('{"memory_id":"m1","action":"accept"}',offered).is_empty(),
		Contract.parse('{"memory_id":"m2","memory_id":null}',offered).is_empty(),
		Contract.build(f.merged({"emocao":"untrusted"}, true),[old]).is_empty()
	]
	print("MINILIFE_CLOUD_CONTRACT ", tests)
	quit(int(tests.has(false)))
