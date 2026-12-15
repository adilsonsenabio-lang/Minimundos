extends SceneTree

var life: Node
var ui: CanvasLayer
var play: RefCounted
var started_at := 0
var choices: Array[String] = []
var terminals: Array[Dictionary] = []
var decisions: Array[Dictionary] = []
var acacia_contacts := 0
var ring_ok := false
var ball_ok := false
var ignored_ok := false
var rest_ok := false
var busy_ok := false
var natural := {"ball": false, "ring": false}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	ui = life.get_node_or_null("AcaciaInvites")
	if ui == null or not life.isolated_profile():
		quit(3)
		return
	play = life.character_play
	ui.answered.connect(func(choice: String): choices.append(choice))
	life.request_decided.connect(func(ticket: Dictionary): decisions.append(ticket))
	life.interaction_finished.connect(func(event: Dictionary): terminals.append(event))
	life.ball_contact.connect(func(actor: StringName, _point: Vector3):
		if actor == &"princess":
			acacia_contacts += 1)
	started_at = Time.get_ticks_msec()

	# Exercise the existing object picker during Acácia's native initial rest.
	var acacia: Node3D = life.actors[0]
	await wait_until(func(): return acacia.state == &"rest", 4.0)
	life.tap_collider(life.ball)
	await process_frame
	await click(life.get_node("Status/InvitePicker/Row/Choices/Acacia"))
	await wait_until(func(): return not decisions.is_empty(), 1.0)
	rest_ok = not decisions.is_empty() and decisions.back().get("cause") == "resting" and acacia.state == &"rest"
	print("QA descanso respeitado=", rest_ok, " decisao=", last_decision())

	while age() < 168.0 and not (ball_ok and ring_ok):
		if not ui.open_now():
			await create_timer(0.05).timeout
			continue
		var pet: bool = ui.pet_offer
		var toy := "ring" if pet else "ball"
		var actor := &"pet" if pet else &"princess"
		var expected: bool = life.last_autonomous_decisions[actor].get("action") == toy
		var card_visible: bool = ui.pet_card.visible and not ui.card.visible if pet else ui.card.visible and not ui.pet_card.visible
		natural[toy] = natural[toy] or (expected and card_visible)
		print("QA convite ", toy, " tempo_s=", age(), " escolha_nativa=", expected, " cartao_unico=", card_visible)
		if (pet and ring_ok) or (not pet and ball_ok):
			await capture("convite-expiracao")
			await check_ignore()
		elif pet:
			await capture("convite-ring")
			ring_ok = await play_ring()
		else:
			await capture("convite-ball")
			ball_ok = await play_ball()

	print("QA RESULTADO natural=", natural, " bola=", ball_ok, " argola=", ring_ok,
			" expiracao=", ignored_ok, " descanso=", rest_ok, " ocupacao=", busy_ok)
	var mirante_ok := false
	if natural.ball and natural.ring and ball_ok and ring_ok:
		mirante_ok = await run_mirante()
	print("FIRST_LIFE_INTEGRADA_P0=", mirante_ok)
	quit(0 if mirante_ok else 6)

func play_ring() -> bool:
	var origin: Vector3 = life.ring.position
	var gesture: bool = is_instance_valid(ui.gesture)
	await click(ui.pet_accept)
	var serial: int = play.request_id
	var reached := await wait_until(func(): return play.waits_for_ring() and ui.action_button.visible, 12.0)
	if not reached:
		print("QA argola sem acao, decisao=", last_decision(), " terminal=", terminal_for(serial))
		return false
	var waiting: bool = life.observer == life.actors[1] and life.observing and not life.playing
	await create_timer(1.25).timeout
	var stayed: bool = life.ring.position.is_equal_approx(origin) and not life.playing
	life.tap_collider(life.ring)
	await process_frame
	await click(life.get_node("Status/InvitePicker/Row/Choices/Favo"))
	await wait_until(func(): return last_decision().get("request_id", 0) > serial, 1.0)
	busy_ok = last_decision().get("cause") == "busy" and play.request_id == serial
	await capture("deslizar-argola")
	await click(ui.action_button)
	var moving := await wait_until(func(): return life.playing and life.ring.position.distance_to(origin) > 0.08, 3.0)
	if moving:
		await capture("argola-em-movimento")
	await wait_until(func(): return not terminal_for(serial).is_empty(), 8.0)
	var terminal := terminal_for(serial)
	var moved: float = life.ring.position.distance_to(origin)
	var released: bool = life.observer == null and not life.actors[1].partnered and not play.active() \
			and not ui.action_button.visible and not ui.open_now() and not life.invite_picker.visible
	print("QA argola gesto=", gesture, " chegou=", waiting, " aguardou_clique=", stayed, " ocupacao=", busy_ok,
			" movimento=", moving, " deslocamento_m=", moved, " fim=", terminal, " liberou=", released)
	return gesture and waiting and stayed and moving and moved > 0.3 and released and terminal.get("outcome") == "completed"

func play_ball() -> bool:
	var contacts := acacia_contacts
	await click(ui.accept_button)
	var serial: int = play.request_id
	var reachable := await wait_until(func(): return ui.action_button.visible or not play.active(), 13.0)
	var terminal := terminal_for(serial)
	if not reachable or not ui.action_button.visible:
		var gap: float = life.actors[0].position.distance_to(life.ball.position)
		print("QA bola sem devolucao contato=", acacia_contacts > contacts, " distancia=", gap,
				" decisao=", last_decision(), " terminal=", terminal)
		return false
	var actor: Node3D = life.actors[0]
	var end_of_nudge: Vector3 = life.ball.position
	var gap_before := flat(end_of_nudge - actor.position).length()
	await capture("devolver-bola")
	await click(ui.action_button)
	var moving := await wait_until(func(): return play.returning and life.ball.position.distance_to(end_of_nudge) > 0.03, 2.0)
	if moving:
		await capture("bola-em-movimento")
	await wait_until(func(): return not play.active(), 4.0)
	var gain := gap_before - flat(life.ball.position - actor.position).length()
	var response: bool = life.request_label.text == "Bola devolvida!" and life.message_time > 0.0
	var stopped: bool = life.ball_motion.is_zero_approx()
	var released: bool = not play.active() and not ui.action_button.visible and not ui.open_now() \
			and not actor.partnered and actor.activity.is_empty()
	var contact: bool = acacia_contacts > contacts and terminal.get("cause") == "ball_contact"
	print("QA bola toque_nativo=", contact, " movimento=", moving, " retorno_m=", gain,
			" resposta=", response, " parou=", stopped, " liberou=", released, " fim_nativo=", terminal)
	if response:
		await capture("bola-devolvida")
	return contact and moving and gain >= 0.10 and response and stopped and released

func check_ignore() -> void:
	var before := choices.size()
	var serial: int = life.request_serial
	var closed := await wait_until(func(): return choices.size() > before, 10.0)
	var idle: bool = closed and choices.back() == "ignored" and not ui.open_now() and not play.active() \
			and life.invite_dispatch.is_empty() and life.player_requests.is_empty()
	var picker: Control = life.get_node("Status/InvitePicker")
	life.tap_collider(life.ball)
	await process_frame
	var reopened := picker.visible
	await click(life.get_node("Status/InvitePicker/Row/Choices/Cancel"))
	ignored_ok = idle and reopened and not picker.visible and serial == life.request_serial
	print("QA expiracao escolha=", choices.back() if closed else "", " ilha_livre=", ignored_ok)

func click(control: Control) -> void:
	if not control.is_visible_in_tree():
		return
	var point := control.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await process_frame

func capture(label: String) -> void:
	var out := OS.get_environment("MM_ACACIA_QA_OUT")
	if not out.is_absolute_path() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame and frame.save_png(out.path_join(label + ".png")) != OK:
		print("QA falha ao salvar captura ", label)

func age() -> float:
	return float(Time.get_ticks_msec() - started_at) / 1000.0

func wait_until(condition: Callable, seconds: float) -> bool:
	var deadline := age() + seconds
	while not condition.call() and age() < deadline:
		await physics_frame
	return condition.call()

func last_decision() -> Dictionary:
	return decisions.back() if not decisions.is_empty() else {}

func terminal_for(serial: int) -> Dictionary:
	if serial > 0:
		for event: Dictionary in terminals:
			if event.request_id == serial:
				return event
	return {}

func flat(point: Vector3) -> Vector3:
	return point.slide(Vector3.UP)

func run_mirante() -> bool:
	var m = current_scene.get_node("MiranteVivo")
	var a = life.actors[0]
	var f = life.actors[1]
	# Set a dry start using the native route eligibility, not a fabricated fact.
	f.finish_individual("cancelled", "qa_setup")
	f.global_position = Vector3(5.2, 0, 4.0)
	f.state = &"idle"
	f.remaining = 45.0
	a.remaining = 45.0
	a.brain.fatigue = 0.03
	a.brain.curiosity = 0.95
	var center: Vector3 = life.puddle.global_position
	var staged := false
	for dist in [1.35, 1.55, 1.8, 2.1, 2.5, 2.9, 3.3]:
		for n in range(16):
			var point: Vector3 = center + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 16.0) * dist
			point.y = 0.0
			if not a.dry(point, a.body.radius):
				continue
			a.global_position = point
			var eligibility: Dictionary = life.offer_environment("puddle", a, true, true)
			if eligibility.get("cause") == "eligible":
				staged = true
				break
		if staged:
			break
	if not staged:
		print("INTEGRADO sem ponto seco elegível para a poça")
		return false
	print("INTEGRADO partida seca da poça=", a.global_position)
	var original_seen: int = m.used_fact
	var count := terminals.size()
	life.tap_collider(life.puddle_pick)
	await process_frame
	await click(life.get_node("Status/InvitePicker/Row/Choices/Acacia"))
	if not await wait_until(func(): return saw_native(count, "puddle", "observed_dry_bank"), 14.0):
		print("INTEGRADO poça não concluiu: ", last_decision(), " últimos=", terminals.slice(count))
		return false
	var native_fact: int = m.fact_serial
	var correct: bool = native_fact > original_seen and m.fact == "Parei pra olhar a poça." and not m.bubble.visible
	a.brain.fatigue = 0.04
	a.brain.curiosity = 0.95
	f.remaining = 15.0
	var camera: Camera3D = current_scene.get_node("Camera3D")
	var initial_cam := camera.global_transform
	count = terminals.size()
	var start_route: Vector3 = a.global_position
	life.tap_collider(life.get_node("ExplorePick"))
	await process_frame
	await click(life.get_node("Status/InvitePicker/Row/Choices/Acacia"))
	if not await wait_until(func(): return saw_native(count, "explore", ""), 24.0):
		print("INTEGRADO rota não concluiu: ", last_decision(), " últimos=", terminals.slice(count))
		return false
	var actual: bool = m.bubble.visible and m.used_fact == native_fact and m.bubble.text == "Parei pra olhar a poça."
	await create_timer(0.35).timeout
	var nodded: bool = m.gesture_left > 0.0 and absf(m.favo_visual.rotation.x - m.visual_rest) > 0.2
	await capture("mirante-apos-poca")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e, true)
	await process_frame
	var esc: bool = not m.bubble.visible and is_zero_approx(float(m.gesture_left))
	m.show_moment()
	var no_repeat: bool = not m.bubble.visible
	life.tap_collider(life.ball)
	await process_frame
	var reopened: bool = life.invite_picker.visible
	await click(life.get_node("Status/InvitePicker/Row/Choices/Cancel"))
	var free: bool = reopened and not life.invite_picker.visible and not play.active() and camera.global_transform.is_equal_approx(initial_cam)
	print("INTEGRADO fato_nativo=", correct, " mirante=", actual, " caminhada_m=", start_route.distance_to(a.global_position), " aceno=", nodded, " esc=", esc, " sem_repetir=", no_repeat, " jogo_livre=", free)
	var mem = life.get_node("MemoryBubblesP0")
	m.used_fact = original_seen
	mem._show(a, 1.59, false, native_fact, native_fact + 1)
	m.show_moment()
	var exclusive: bool = not m.bubble.visible and m.used_fact == original_seen
	mem.box.queue_free()
	mem.box = null
	print("INTEGRADO conflito_balao_preservado=", exclusive)
	return correct and actual and nodded and esc and no_repeat and free and exclusive

func saw_native(from: int, kind: String, cause: String) -> bool:
	for event: Dictionary in terminals.slice(from):
		if event.actor == &"princess" and event.id == kind and event.origin == "player" and event.outcome == "completed" and (cause.is_empty() or event.cause == cause):
			return true
	return false
