extends SceneTree

var count := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, name: String) -> void:
	count += 1
	print(("PASS " if value else "FAIL ") + name)
	if not value:
		failures += 1

func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	var life = current_scene.get_node("MiniLife")
	var m = current_scene.get_node("MiranteVivo")
	var a = life.actors[0]
	var f = life.actors[1]
	a.global_position = m.lookout.global_position * 0.92
	f.global_position = a.global_position + Vector3(-1.3, 0, 0)
	var old_rotation: float = f.visual.rotation.x
	life.publish("explore", a, "player", "completed", "completed")
	check(not m.bubble.visible, "chegada sem fato não mostra fala")
	life.publish("puddle", f, "player", "completed", "observed_dry_bank")
	life.publish("puddle", a, "player", "cancelled", "blocked")
	life.publish("puddle", a, "player", "completed", "wrong_fact")
	life.publish("explore", a, "player", "completed", "completed")
	check(not m.bubble.visible, "sem memória cruzada, sem cancelamento e sem causa incorreta")
	life.publish("puddle", a, "player", "completed", "observed_dry_bank")
	life.publish("explore", a, "autonomous", "completed", "completed")
	check(not m.bubble.visible, "exploração autônoma não gera fala ao jogador")
	life.publish("explore", a, "player", "cancelled", "blocked")
	check(not m.bubble.visible, "chegada cancelada não mostra fala")
	life.publish("explore", a, "player", "completed", "completed")
	check(m.bubble.visible and m.bubble.text == "Parei pra olhar a poça.", "Acácia mostra o fato anterior confirmado")
	check(m.gesture_left > 0.0 and f.state == &"idle" and not f.partnered, "Favo reage sem receber ação")
	m._process(0.18)
	check(absf(f.visual.rotation.x - old_rotation) > 0.05, "gesto visível no nó visual")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	m._input(mouse)
	check(not m.bubble.visible and is_equal_approx(f.visual.rotation.x, old_rotation), "clique cancela apresentação e devolve pose")
	life.publish("explore", a, "player", "completed", "completed")
	check(not m.bubble.visible, "um comentário por fato")
	life.publish("rest", a, "player", "completed", "completed")
	m.fact_at -= 61.0
	life.publish("explore", a, "player", "completed", "completed")
	check(not m.bubble.visible, "fato expirado não é reaproveitado")
	life.publish("flowers", a, "autonomous", "completed", "concluída")
	f.partnered = true
	life.publish("explore", a, "player", "completed", "completed")
	check(m.bubble.visible and m.gesture_left == 0.0 and f.partnered, "não interrompe Favo ocupado")
	a.global_position = Vector3.ZERO
	m._process(0.01)
	check(not m.bubble.visible, "sair do mirante limpa a fala")
	print("MIRANTE_VIVO %s %d/%d" % ["PASS" if failures == 0 else "FAIL", count - failures, count])
	quit(1 if failures else 0)
