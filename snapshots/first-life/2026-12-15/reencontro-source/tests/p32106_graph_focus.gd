extends SceneTree
func _initialize() -> void:
	start.call_deferred()
func start() -> void:
	if OS.get_environment("MM_GRAPH_ONLY") != "p32106":
		quit(2)
		return
	root.title = "MiniMundos | janela auxiliar de foco"
	var label := Label.new()
	label.text = "Teste de foco sem LLM"
	root.add_child(label)
	root.grab_focus()
	await create_timer(25.0).timeout
	quit()
