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

func test_memory_rules() -> bool:
	var m = preload("res://world/favo_ring_memory.gd").new()
	var evt := {"serial": 1, "request_id": 1, "actor": &"pet", "id": "ring", "origin": "player", "outcome": "cancelled"}
	m.record(evt, 5.0)
	var ok: bool = m.serial == 0
	evt.outcome = "completed"
	evt.actor = &"princess"
	m.record(evt, 5.0)
	ok = ok and m.serial == 0
	evt.actor = &"pet"
	m.record(evt, 5.0)
	ok = ok and not m.eligible(12.0, 0.1) and m.eligible(25.0, 0.1)
	ok = ok and not m.eligible(25.0, 0.50) and not m.eligible(205.0, 0.1)
	var scores := {"ring": {"total": 0.60}, "explore": {"total": 0.625}, "rest": {"total": 0.82}}
	ok = ok and m.pick("explore", scores) and not m.pick("rest", scores)
	scores.explore.total = 0.70
	ok = ok and not m.pick("explore", scores) and not m.pick("explore", {"explore": scores.explore})
	m.consume()
	evt.serial = 2
	evt.origin = "autonomous"
	evt.request_id = 0
	m.record(evt, 30.0)
	ok = ok and m.serial == 1 and not m.eligible(50.0, 0.1)
	print("REENCONTRO regras_memoria=", ok)
	return ok

func run() -> void:
	if not test_memory_rules() or change_scene_to_file("res://world/island.tscn") != OK:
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
	var visits: Array[int] = []
	life.favo_ring_reencounter.connect(func(serial: int): visits.append(serial))
	started_at = Time.get_ticks_msec()
	var ready := await wait_until(func(): return ui.open_now() and ui.pet_offer, 18.0)
	if not ready or life.favo_ring_memory.serial != 0:
		print("REENCONTRO convite inicial não confirmado")
		quit(4)
		return
	var first_ok := await play_ring()
	var memory = life.favo_ring_memory
	if not first_ok or memory.serial <= 0 or not visits.is_empty():
		print("REENCONTRO primeira brincadeira falhou ou memória antes da hora: ", memory.serial)
		quit(4)
		return
	var original_memory: int = memory.serial
	var f = life.actors[1]
	var a = life.actors[0]
	# Deterministic second opportunity: age the real event; place both actors on dry land.
	# This is not a claim about natural wait time or a player-led path.
	a.finish_individual("cancelled", "qa_setup")
	a.global_position = Vector3(-3.65, 0.0, 1.55)
	a.state = &"idle"
	a.remaining = 60.0
	f.brain.curiosity = 0.97
	f.brain.fatigue = 0.04
	f.remaining = 60.0
	life.active_seconds = memory.remembered_at + 23.0
	life.ring_cooldown = 0.0
	life.actor_cooldowns[&"pet"] = 0.0
	life.flower_cooldown = 8.0
	life.environment_retry["puddle"] = life.active_seconds + 5.0
	life.environment_retry["ball"] = life.active_seconds + 5.0
	var staged := false
	var origin: Vector3 = life.ring.position
	for dist in [1.5, 1.8, 2.15, 2.5]:
		for n in range(12):
			var point: Vector3 = origin + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 12.0) * dist
			point.y = 0.0
			if not f.dry(point, f.body.radius):
				continue
			f.global_position = point
			await physics_frame
			var offer: Dictionary = life.offer("ring", f, false)
			if offer.get("cause") != "eligible":
				continue
			# Verify a legal native slide from the arrival position, without reserving the toy.
			f.global_position = offer.goal
			await physics_frame
			life.observer = f
			var outward: Vector3 = (life.ring.position - f.position).slide(Vector3.UP).normalized()
			var side := outward.cross(Vector3.UP)
			for direction: Vector3 in [(life.home - life.ring.position).normalized(), side, -side, outward]:
				var motion: Vector3 = direction * life.slide_distance
				if not motion.is_zero_approx() and (life.ring.position + motion).distance_to(life.home) <= life.HOME_RADIUS and life.lanes_clear(motion, motion):
					staged = true
					break
			life.observer = null
			f.global_position = point
			await physics_frame
			if staged:
				break
		if staged:
			break
	if not staged:
		print("REENCONTRO sem segunda rota elegível")
		quit(5)
		return
	life.decide(f)
	var auto_ok: bool = visits == [original_memory] and play.autonomous_revisit and life.observer == f and not ui.open_now()
	await create_timer(0.31).timeout
	var nod_ok: bool = absf(f.visual.rotation.x) > 0.18
	await capture("favo-reconhece-argola")
	var arrived := await wait_until(func(): return ui.action_button.visible and play.waits_for_ring(), 8.0)
	var use_click := OS.get_environment("MM_REVISIT_QA_CLICK") == "1"
	if use_click and arrived:
		await click(ui.action_button)
	var count := terminals.size()
	await wait_until(func(): return not play.active(), 10.0)
	var second := false
	for e in terminals.slice(count):
		if e.id == "ring" and e.actor == &"pet" and e.outcome == "completed" and e.origin == "autonomous" and e.request_id == 0:
			second = true
	var moved: float = life.ring.position.distance_to(origin)
	var released: bool = not play.active() and life.observer == null and not f.partnered and not ui.action_button.visible
	var consumed: bool = memory.serial == original_memory and memory.used == original_memory and visits.size() == 1
	life.tap_collider(life.ball)
	await process_frame
	var picker: bool = life.invite_picker.visible
	await click(life.get_node("Status/InvitePicker/Row/Choices/Cancel"))
	var free: bool = picker and not life.invite_picker.visible
	var result: bool = auto_ok and nod_ok and arrived and second and moved > 0.3 and released and consumed and free
	print("REENCONTRO autonomo=", auto_ok, " gesto=", nod_ok, " chegou=", arrived, " clique=", use_click, " completou=", second, " deslocamento=", moved, " liberou=", released, " memoria_unica=", consumed, " jogo_livre=", free, " terminais=", terminals.slice(count), " decisao=", life.last_autonomous_decisions.get(&"pet", {}))
	print("REENCONTRO_P0=", result)
	quit(0 if result else 6)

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
