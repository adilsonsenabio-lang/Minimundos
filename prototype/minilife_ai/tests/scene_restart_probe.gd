extends SceneTree

const Garden := preload("res://demo/garden.gd")
const Demo := preload("res://demo/garden.tscn")


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["write", "read"] or not args[1].is_absolute_path():
		printerr("Use -- write|read /caminho/absoluto/sintetico.json")
		quit(2)
		return
	if args[0] == "write" and FileAccess.file_exists(args[1]):
		printerr("Use um save sintético novo para este teste.")
		quit(2)
		return
	var garden: Garden = Demo.instantiate()
	garden.save_path = args[1]
	root.add_child(garden)
	garden.set_physics_process(false)
	if args[0] == "write":
		var initially_new := garden.saves.load_source == "novo" and \
			garden.saves.write_status() == "nenhuma nesta sessão"
		garden.buttons.flores.pressed.emit()
		var pending := garden.saves.write_status() == "pendente"
		var learned: float = garden.model.preferences.weights.explorar
		print("Peso antes de fechar: ", learned)
		garden.free()
		quit(0 if initially_new and pending and learned == 0.625 and
			FileAccess.file_exists(args[1]) else 1)
	else:
		var loaded: float = garden.model.preferences.weights.explorar
		print("Peso antes de qualquer convite: ", loaded)
		var restored := garden.saves.load_source == "principal" and \
			garden.saves.write_status() == "nenhuma nesta sessão"
		garden.free()
		quit(0 if restored and loaded == 0.625 else 1)
