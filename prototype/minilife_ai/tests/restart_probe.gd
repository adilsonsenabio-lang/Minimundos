extends SceneTree

const Model := preload("res://ai/garden_model.gd")
const Session := preload("res://ai/save_session.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(1)
		return
	var model := Model.new()
	var session := Session.new(args[1], model)
	if args[0] == "write":
		for i in 4:
			model.invite("bola")
		model.memory.completed("sombra")
		session.queue_state(model)
		session.finish()
	elif args[0] == "read":
		if session.load_source != "principal" or model.memory.ages != {"sombra": 0}:
			quit(1)
			return
	else:
		quit(1)
		return
	if absf(model.preferences.weights.brincar - 0.841796875) > 1e-6:
		quit(1)
		return
	print("RESTART_OK ", args[0])
	quit(0)
