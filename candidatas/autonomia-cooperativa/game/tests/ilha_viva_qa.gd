extends SceneTree

const Life := preload("res://world/first_life_runtime.gd")
const Actor := preload("res://world/island_actor.gd")
const Brain := preload("res://pilot/lab/brain.gd")
const Contract := preload("res://ai/island_suggestion_contract.gd")
const Main := "res://world/island.tscn"
const FIXTURES := "res://tests/ilha_viva_adaptadores.json"

var life: Life
var ui: CanvasLayer
var acacia: Actor
var favo: Actor
var ball_home: Vector3
var failures := 0
var contacts := 0
var terminals: Array[Dictionary] = []
var recorded: Array[Dictionary] = []
var organic := {"ball": false, "ring": false}
var organic_setup := {}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(960, 540)
	if OS.get_environment("MINIMUNDOS_ILHA_VIVA_MODE") != "teste" or change_scene_to_file(Main) != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	if life.experiences == null or not life.isolated_profile():
		quit(2)
		return
	ui = life.acacia_invites
	acacia = life.actors[0]
	favo = life.actors[1]
	ball_home = life.ball.position
	life.interaction_finished.connect(func(event: Dictionary): terminals.append(event))
	life.experience_recorded.connect(func(entry: Dictionary): recorded.append(entry))
	life.ball_contact.connect(func(actor: StringName, _point: Vector3):
		if actor == &"princess":
			contacts += 1)
	var version := Engine.get_version_info()
	check(version.major == 4 and version.minor == 7 and version.patch == 2, "Godot 4.7.2")
	print("QA_P1 ambiente windows=", OS.get_name(), " visor=", DisplayServer.get_name(), " versão=", version.string)
	var mode := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA")
	if mode == "retomada":
		check(life.experiences.status == "principal" and life.experiences.generation == 4, "retomada usa o principal de quatro conclusões")
		check_preferences(true)
		check(recorded.is_empty() and terminals.is_empty(), "retomada recupera registros sem emitir novos fatos")
	else:
		check(life.experiences.history == {"princess": [], "pet": []} and life.experiences.generation == 0, "perfil limpo sem lembranças")
		check(life.experiences.status == "novo" and life.experiences.can_write, "perfil novo e gravável")
		check(life.folder.is_empty() and life.session.storage == null, "persistência herdada em RAM no P1")
		check_fixtures()
		if mode == "manha":
			await morning()
		else:
			await create_timer(3.0).timeout
			check(life.experiences.history == {"princess": [], "pet": []}, "smoke sem entradas de jogador mantém memória vazia")
	print("QA_P1 modo=", mode, " falhas=", failures, " geração=", life.experiences.generation,
			" histórico=", JSON.stringify(life.experiences.history))
	quit(0 if failures == 0 else 1)

func morning() -> void:
	var mirante = current_scene.get_node("MiranteVivo")
	await process_frame
	await process_frame
	check(mirante.morning_hint.visible, "começo com instrução de exploração")
	var camera: Camera3D = current_scene.get_node("Camera3D")
	var initial := camera.size
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel, true)
	await process_frame
	check(camera.size < initial, "exploração responde ao zoom")
	await click(current_scene.get_node("Interface/ResetCamera"))
	check(is_equal_approx(camera.size, initial), "recentralização disponível")

	var limit := life.active_seconds + 105.0
	while life.active_seconds < limit and not (organic.ball and organic.ring):
		if not ui.open_now():
			await physics_frame
			continue
		if ui.discovery_offer:
			await click(ui.decline_button)
			continue
		var toy := "ring" if ui.pet_offer else "ball"
		var actor_id := &"pet" if ui.pet_offer else &"princess"
		if not organic[toy]:
			var native: Dictionary = life.last_autonomous_decisions[actor_id]
			await wait_signal()
			var unique: bool = ui.pet_card.visible != ui.card.visible
			var gesture: bool = toy == "ball" or is_instance_valid(ui.gesturing)
			await capture("convite-" + toy)
			var result := await play_toy(toy, ui.pet_accept if toy == "ring" else ui.accept_button)
			organic[toy] = unique and gesture and native.action == toy and result
			print("QA_P1 convite espontâneo ", toy, " conclusão=", organic[toy], " decisão=", native)
		else:
			await click(ui.pet_decline if toy == "ring" else ui.decline_button)
	for toy: String in ["ball", "ring"]:
		if not organic[toy]:
			print("QA_P1 ocorrência espontânea ", toy, " inconclusiva")
		var actor := acacia if toy == "ball" else favo
		if life.experiences.history[String(actor.actor_id)].is_empty():
			await staged_play(toy, actor)
	check_preferences(false)
	await observe_lookout(mirante, camera)

	print("QA_P1 início das verificações controladas de física e decisão")
	for toy: String in ["ball", "ring"]:
		var actor := acacia if toy == "ball" else favo
		if life.experiences.history[String(actor.actor_id)].size() == 1:
			await staged_play(toy, actor)
	check_preferences(true)
	var before: int = life.experiences.generation
	verify_deduplication()
	await decide_close(acacia, "ball")
	await decide_close(favo, "ring")
	await freeze_actors()
	acacia.brain.fatigue = 0.83
	life.decide(acacia)
	var rest: Dictionary = life.last_autonomous_decisions[acacia.actor_id].experience
	check(rest.base == "rest" and rest.final == "rest" and rest.reason == "necessidade_de_descanso"
			and acacia.activity == "rest" and acacia.brain.scorer.factors.keys() == ["rest"],
			"necessidade forte vence com evidência disponível")
	check(life.experiences.generation == before, "escolhas e reaparições não geram fatos")
	print("QA_P1 soberania ", rest, " atividade=", acacia.activity, " perfil=", life.experiences.status)

func play_toy(toy: String, accept: Button) -> bool:
	var ring_play := toy == "ring"
	var prop: Node3D = life.ring if ring_play else life.ball
	var actor := favo if ring_play else acacia
	var origin := prop.position
	var actor_start := actor.position
	var native_contacts := contacts
	var count: int = life.experiences.history[String(actor.actor_id)].size()
	await click(accept)
	await until(func(): return life.character_play.active(), 1.0)
	var ticket: int = life.character_play.request_id
	if ticket <= 0 or not await until(func(): return ui.action_button.visible or not life.character_play.active(), 14.0) \
			or not ui.action_button.visible:
		print("QA_P1 sem ação para ", toy, " id=", ticket, " terminais=", terminals.slice(-3))
		return false
	var before_action := prop.position
	var same_count: bool = life.experiences.history[String(actor.actor_id)].size() == count
	await capture("acao-" + toy)
	await click(ui.action_button)
	var moved := await until(func(): return prop.position.distance_to(before_action) > 0.035, 2.0)
	await until(func(): return not life.character_play.active(), 8.0)
	var finished := terminal(ticket, toy)
	var delta := prop.position.distance_to(before_action)
	var released: bool = not life.character_play.active() and not ui.action_button.visible and not actor.partnered
	var physical := delta > 0.30 if ring_play else contacts > native_contacts and origin.distance_to(before_action) > 0.10 \
			and life.ball_motion.is_zero_approx() and life.request_label.text == "Bola devolvida!"
	var stored: bool = life.experiences.history[String(actor.actor_id)].size() == count + 1
	print("QA_P1 físico ", toy, " deslocamento_m=", delta, " movimento=", moved, " liberou=", released,
			" antes_sem_fato=", same_count, " persistiu=", stored, " terminal=", finished)
	var complete: bool = moved and physical and released and same_count and stored and finished.get("outcome") == "completed"
	if complete and not organic_setup.has(toy):
		organic_setup[toy] = {"actor": actor_start, "prop": origin}
	return complete

func staged_play(toy: String, actor: Actor) -> void:
	await freeze_actors()
	life.ring.position = life.home
	life.ball.position = ball_home
	var prop: Node3D = life.ring if toy == "ring" else life.ball
	if organic_setup.has(toy):
		prop.position = organic_setup[toy].prop
	var target: Vector3 = life.ring.position if toy == "ring" else life.ball.position
	var starts: Array[Vector3] = []
	if organic_setup.has(toy):
		starts.append(organic_setup[toy].actor)
	for dir: Vector3 in [Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.LEFT]:
		starts.append(Actor.flat(target) + dir * 1.85 + Vector3.UP * 0.02)
	var count: int = life.experiences.history[String(actor.actor_id)].size()
	for point: Vector3 in starts:
		actor.position = point
		prop.position = target
		life.environment_retry.clear()
		life.ring_cooldown = 0.0
		life.actor_cooldowns.clear()
		await physics_frame
		if not actor.dry(actor.position, actor.body.radius) or life.offer(toy, actor, true, true).cause != "eligible":
			continue
		life.tap_collider(prop)
		await process_frame
		var name := "Favo" if toy == "ring" else "Acacia"
		var button: Button = life.get_node("Status/InvitePicker/Row/Choices/" + name)
		if await play_toy(toy, button):
			check(true, "brincadeira controlada e física " + toy)
			return
		if life.experiences.history[String(actor.actor_id)].size() != count:
			break
		actor.remaining = INF
	check(false, "brincadeira controlada e física " + toy)

func observe_lookout(mirante: Node, camera: Camera3D) -> void:
	# The visitor and the camera use the ordinary request and drag/zoom paths.
	await freeze_actors()
	var lookout: Vector3 = mirante.lookout.position
	acacia.position = lookout + Vector3(-1.65, 0.02, -0.25)
	favo.position = lookout + Vector3(-1.75, 0.02, 1.55)
	await physics_frame
	var start := acacia.position
	var pick: Area3D = life.get_node("ExplorePick")
	var camera_transform := camera.global_transform
	await push_click(camera.unproject_position(pick.global_position))
	await until(func(): return life.invite_picker.visible, 1.0)
	var raycast := life.pending_hit == "ExplorePick"
	if not raycast:
		life.tap_collider(pick)
		await process_frame
	check(life.invite_picker.visible and life.invite_prompt.text.begins_with("Mirante"), "Mirante abre seletor")
	await click(life.get_node("Status/InvitePicker/Row/Choices/Acacia"))
	var spoke := await until(func(): return mirante.bubble.visible, 15.0)
	var fact: bool = spoke and mirante.bubble.text == "A gente jogou bola."
	var had_nod := await until(func(): return mirante.gesture_left > 0.0 \
			and absf(mirante.favo_visual.rotation.x - mirante.visual_rest) > 0.20, 1.0)
	var walked := acacia.position.distance_to(start)
	await capture("mirante")
	await push_click(Vector2(34.0, 255.0))
	mirante.show_moment()
	var single: bool = not mirante.bubble.visible and mirante.gesture_left == 0.0
	life.tap_collider(life.ball)
	await process_frame
	var opened := life.invite_picker.visible
	await click(life.get_node("Status/InvitePicker/Row/Choices/Cancel"))
	var free := opened and not life.invite_picker.visible and camera.global_transform.is_equal_approx(camera_transform)
	check(fact and had_nod and walked > 1.0 and single and free, "Mirante factual, aceno e exploração após a visita")
	print("QA_P1 Mirante condições posicionadas, raio=", raycast, " fala=", fact, " aceno=", had_nod,
			" caminhada_m=", walked, " sem_repetição=", single, " livre=", free)

func freeze_actors() -> void:
	if ui.open_now():
		ui.clear_offer("withdrawn")
	life.close_invite()
	if life.observer:
		life.end_visit("cancelada pelo jogador")
	if life.phase != &"livre":
		life.finish("cancelamento", "cancelada pelo jogador")
	if life.character_play.active():
		life.character_play.clear()
	for actor: Actor in [acacia, favo]:
		actor.finish_individual("cancelled", "qa_setup")
		actor.state = &"idle"
		actor.remaining = INF
		actor.brain.fatigue = 0.08
		actor.brain.curiosity = 0.88
	acacia.position = Vector3(-2.7, 0.02, 0.5)
	favo.position = Vector3(4.7, 0.02, 1.1)
	life.ball_motion = Vector3.ZERO
	life.environment_retry.clear()
	life.ring_cooldown = 0.0
	life.actor_cooldowns.clear()
	life.cooldown = INF
	life.flower_cooldown = INF
	ui.next_at = 0.0
	ui.pet_next = 0.0
	await physics_frame

func decide_close(actor: Actor, target: String) -> void:
	await freeze_actors()
	if target == "ring":
		var recorded_at: float = life.experiences.newest_at.get("pet", 0.0)
		await until(func(): return life.active_seconds - recorded_at >= 12.0, 13.0)
	life.ring.position = life.home
	var prop: Node3D = life.ball if target == "ball" else life.ring
	var rival := favo if target == "ball" else acacia
	rival.position = Vector3(-4.0, 0.02, 1.0)
	life.environment_retry = {"puddle": INF}
	if target == "ball":
		life.ring_cooldown = INF
	else:
		life.environment_retry["ball"] = INF
	await physics_frame
	var preview := Brain.Scorer.new(1)
	var matched := false
	for distance: float in [1.3, 1.6, 1.9, 2.2, 2.5, 2.8, 3.1]:
		if matched:
			break
		for angle in 12:
			actor.position = Actor.flat(prop.position) + Vector3.RIGHT.rotated(Vector3.UP, angle * TAU / 12.0) * distance + Vector3.UP * 0.02
			if not actor.dry(actor.position, actor.body.radius):
				continue
			for age in 5:
				actor.brain.memory.ages = {target: age}
				var restore_rng := actor.rng.state
				var context := life.decision_context(actor)
				actor.rng.state = restore_rng
				preview.random.state = actor.brain.scorer.random.state
				var choice := preview.choose(context.snapshot, context.options, actor.brain.memory, context.weights)
				if choice == null or choice.id != "explore" or not preview.factors.has(target):
					continue
				var gap: float = preview.factors.explore.total - preview.factors[target].total
				if gap > 0.002 and gap < 0.043:
					matched = true
					break
			if matched:
				break
	if not matched:
		check(false, "calibragem de alternativas nativas próximas " + target)
		return
	var expected_rng := preview.random.state
	life.decide(actor)
	var trace: Dictionary = life.last_autonomous_decisions[actor.actor_id].experience
	var dispatched: bool = ui.open_now() and not ui.pet_offer and ui.question.text.contains("de novo") if target == "ball" \
			else life.observer == actor and life.character_play.autonomous_revisit
	check(trace.base == "explore" and trace.final == target and dispatched and trace.evidence.size() == 2
			and actor.brain.scorer.random.state == expected_rng, "mudança real com um sorteio " + target)
	print("QA_P1 controlado ", actor.actor_id, " ", trace, " executou=", dispatched)
	if target == "ring" and dispatched:
		var origin := life.ring.position
		var count := terminals.size()
		var native := await until(func(): return not life.character_play.active(), 17.0)
		var moved: float = life.ring.position.distance_to(origin)
		var completed := false
		for event: Dictionary in terminals.slice(count):
			completed = completed or (event.id == "ring" and event.actor == &"pet" \
					and event.origin == "autonomous" and event.outcome == "completed")
		check(native and completed and moved > 0.30, "Reencontro conclui com movimento autônomo")
		print("QA_P1 Reencontro controlado movimento_m=", moved, " completou=", completed)

func check_preferences(consolidated: bool) -> void:
	var a := life.experiences.preference(&"princess")
	var f := life.experiences.preference(&"pet")
	var size := 2 if consolidated else 1
	check(a.activity == "ball" and f.activity == "ring" and a.evidence.size() == size and f.evidence.size() == size
			and a.consolidated == consolidated and f.consolidated == consolidated, "individualidade e nível de evidência " + str(size))
	check(life.experiences.generation == size * 2 and life.experiences.can_write, "cada conclusão foi gravada uma vez")
	if not a.evidence.is_empty() and not f.evidence.is_empty():
		check(a.evidence.back() != f.evidence.back(), "identificadores individuais distintos")

func verify_deduplication() -> void:
	for actor: Actor in [acacia, favo]:
		var pref := life.experiences.preference(actor.actor_id)
		if pref.evidence.is_empty():
			continue
		var id: String = pref.evidence.back()
		var ticket := int(id.get_slice("/", 2))
		var duplicate := life.experiences.record_play(actor.actor_id, pref.activity, ticket, life.active_seconds)
		check(duplicate.is_empty(), "reapresentação do mesmo comprovante rejeitada " + String(actor.actor_id))

func check_fixtures() -> void:
	var fixtures: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES))
	if not fixtures is Array or fixtures.is_empty():
		check(false, "fixtures carregadas")
		return
	for fixture: Dictionary in fixtures:
		var sent := {"session": "ensaio", "actor": fixture.get("actor", "princess"), "revision": 7,
				"ticket": "manha-1", "sent_ms": 1000, "eligible": ["explore", "ball"]}
		var current := sent.duplicate(true)
		current["eligible"] = fixture.get("new_eligible", sent.eligible)
		current["revision"] = fixture.get("new_revision", sent.revision)
		current["blocked"] = fixture.get("blocked", false)
		var fallback := "breve" if fixture.channel == "local" else "explore"
		var raw: String = fixture.get("raw", JSON.stringify(fixture.get("body", {})))
		var answer := Contract.resolve(fixture.channel, raw, sent, current, fallback, fixture.get("now", 1300))
		check(answer.value == fixture.value and answer.reason == fixture.expected, "fixture " + str(fixture))
	print("QA_P1 contratos offline verificados=", fixtures.size())

func terminal(ticket: int, toy: String) -> Dictionary:
	for event: Dictionary in terminals:
		if event.request_id == ticket and event.id == toy:
			return event
	return {}

func wait_signal() -> void:
	if ui.signaling:
		await until(func(): return not ui.signaling, 1.8)
		await process_frame
		await process_frame

func click(button: Control) -> void:
	await wait_signal()
	if button.is_visible_in_tree():
		await push_click(button.get_global_rect().get_center())

func push_click(point: Vector2) -> void:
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
	var folder := OS.get_environment("MINIMUNDOS_ILHA_VIVA_QA_OUT")
	if DisplayServer.get_name() == "headless" or not folder.is_absolute_path():
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame != null:
		check(frame.save_png(folder.path_join(label + ".png")) == OK, "captura " + label)

func until(predicate: Callable, seconds: float) -> bool:
	var end := life.active_seconds + seconds
	while not predicate.call() and life.active_seconds < end:
		await physics_frame
	return predicate.call()

func check(condition: bool, message: String) -> void:
	if condition:
		print("QA_P1 OK ", message)
	else:
		failures += 1
		print("QA_P1 FALHA ", message)
