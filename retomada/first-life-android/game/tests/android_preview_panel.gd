extends SceneTree

var count := 0
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	count += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1

func run() -> void:
	var scene = load("res://android_preview/mobile.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var panel = scene.get_node("MobileMenu")
	var preview = scene.get_node("Island/VisualPreviewV1")
	var pane = panel.tester.get_parent()
	var menu_button = pane.get_parent().get_child(1)
	check(not pane.visible, "painel começa fechado")
	menu_button.pressed.emit()
	check(pane.visible, "botão abre painel")
	for id in panel.effect_buttons:
		var b = panel.effect_buttons[id]
		check(b.button_pressed and preview.get(id), "ligado por padrão: "+id)
		b.button_pressed = false
		check(not preview.get(id), "painel desliga: "+id)
		b.button_pressed = true
		check(preview.get(id), "painel religa: "+id)
	var now := Time.get_ticks_msec()
	check(panel.fire_fixture("acacia", 0, now).expression.mood == "curioso", "interesse na Acácia")
	check(panel.fire_fixture("favo", 1, now).expression.kind == "other", "recusa no Favo")
	check(panel.fire_fixture("acacia", 2, now + 2300).expression.mood == "satisfeito", "satisfação na Acácia")
	check(panel.badges.acacia.target == scene.get_node("Island/MiniLife/Acacia"), "âncora na ilha real")
	panel.kind_control.select(2)
	panel.actor_control.select(1)
	var play = panel.kind_control.get_parent().get_child(2)
	play.pressed.emit()
	check(pane.visible, "frequência limita spam")
	menu_button.pressed.emit()
	check(not pane.visible, "painel recolhe sem interromper ilha")
	var cam_input = scene.get_node("Island/CameraInput")
	check(cam_input.camera == scene.get_node("Island/Camera3D"), "gestos mantêm câmera existente")
	check(scene.get_node("Island/MiniLife/Tap") != null, "interação por toque da ilha preservada")
	check(not ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse"), "sem evento de toque duplicado do mouse")
	print("%d/%d integração do painel" % [count-failures, count])
	quit(1 if failures else 0)
