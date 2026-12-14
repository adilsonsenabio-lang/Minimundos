extends PanelContainer

const LocalProbe := preload("res://world/p324_local_probe.gd")
const Router := preload("res://world/p31_reflection.gd")
const Actor := preload("res://world/island_actor.gd")
const LABELS := {"explore":"Explorar", "flowers":"Flores", "puddle":"Poça", "ball":"Bola"}

@onready var life: Node = get_parent().get_parent()
var router: Router
var local_probe: LocalProbe
var actor_picker: Button
var selected_actor := 0
var detail: Label
var advice: Label
var count: Dictionary = {&"princess": 0, &"pet": 0}
var since: Dictionary = {&"princess": {}, &"pet": {}}
var last: Dictionary = {}
var enabled := false
var next_validate := 0

func _ready() -> void:
	hide()
	set_process(false)
	enabled = life.isolated_profile()
	if not enabled:
		set_process_unhandled_key_input(false)
		return
	router = Router.new()
	life.interaction_finished.connect(record_native)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#f7f0da")
	style.border_color = Color("#8b986f")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	for side: int in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, 10)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var header := Label.new()
	header.text = "Reflexão simulada · somente prévia"
	header.add_theme_color_override("font_color", Color("#243d2c"))
	header.add_theme_font_size_override("font_size", 19)
	box.add_child(header)
	var controls := HBoxContainer.new()
	box.add_child(controls)
	actor_picker = Button.new()
	actor_picker.text = "Acácia ↔"
	actor_picker.pressed.connect(func() -> void: select_actor(1 - selected_actor))
	controls.add_child(actor_picker)
	var ask := Button.new()
	ask.text = "Simular"
	ask.pressed.connect(func() -> void: request_sample())
	controls.add_child(ask)
	var cancel := Button.new()
	cancel.text = "Cancelar"
	cancel.pressed.connect(cancel_request)
	controls.add_child(cancel)
	detail = Label.new()
	detail.add_theme_color_override("font_color", Color("#38543c"))
	box.add_child(detail)
	advice = Label.new()
	advice.add_theme_color_override("font_color", Color("#243d2c"))
	advice.add_theme_font_size_override("font_size", 18)
	box.add_child(advice)
	refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	if not enabled or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_F5:
		if visible:
			cancel_request()
			hide()
		else:
			show()
			refresh()
		get_viewport().set_input_as_handled()
	elif visible and event.physical_keycode == KEY_F6:
		request_sample()
		get_viewport().set_input_as_handled()

func record_native(event: Dictionary) -> void:
	if event.get("outcome") != "completed":
		return
	var id: StringName = event.actor
	count[id] = int(count[id]) + 1
	var entries: Dictionary = since[id]
	if event.id in Router.TARGETS:
		entries[event.id] = count[id]
	last[id] = String(event.id)

func select_actor(index: int) -> void:
	selected_actor = clampi(index, 0, 1)
	actor_picker.text = "Acácia ↔" if selected_actor == 0 else "Favo ↔"
	cancel_request()

func actor() -> Actor:
	return life.actors[selected_actor]

func binding(person: Actor) -> Dictionary:
	return {"actor": String(person.actor_id), "profile": OS.get_environment("MINIMUNDOS_FIRST_LIFE_TEST_ROOT"),
			"session": life.relationship.run_id, "scene": life.get_parent().scene_file_path}

func band(x: float) -> String:
	return "baixo" if x < 0.33 else ("moderado" if x < 0.67 else "alto")

func facts(person: Actor, subset: Array = Router.TARGETS) -> Dictionary:
	var eligible: Array[String] = []
	var preferred: Array[String] = []
	var recent := {}
	var id: StringName = person.actor_id
	if not person.available() or person.state == &"rest" or person.activity == "rest" \
			or (not person.activity.is_empty() and person.activity_origin == "player") or person.partnered \
			or life.player_requests.keys().any(func(k: String) -> bool: return k.ends_with("/" + String(id))):
		return {}
	for option: String in Router.TARGETS:
		if not option in subset or not person.brain.scorer.factors.has(option) or life.offer(option, person, false).cause != "eligible":
			continue
		eligible.append(option)
		if (option == "flowers" and life.flower_interests[id].weight > 0.5) \
				or (option in ["ball", "puddle"] and life.environment_affinity(option, person) > 0.5):
			preferred.append(option)
		if since[id].has(option):
			recent[option] = mini(8, int(count[id]) - int(since[id][option]))
	return {"schema": 1, "actor": String(id), "eligible": eligible,
			"needs": {"cansaço": band(person.brain.fatigue), "curiosidade": band(person.brain.curiosity)},
			"preferred": preferred, "recent": recent, "last_completed": last.get(id, "")}

func request_sample() -> bool:
	if not enabled or not visible:
		return false
	var now := Time.get_ticks_msec()
	var person := actor()
	var ok := false
	if local_probe:
		if local_probe.issued > 0:
			return false
		ok = router.request(facts(person), binding(person), now, local_probe.cancel, false)
		if ok and not local_probe.begin(self, router.pending.token, router.pending.sent.eligible, _local_reply):
			router.cancel()
			router.reject("transporte local indisponivel", now)
			ok = false
	else:
		ok = router.request(facts(person), binding(person), now)
	set_process(not router.pending.is_empty() or not router.preview.is_empty())
	refresh()
	return ok

func cancel_request() -> void:
	router.cancel()
	set_process(false)
	refresh()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var changed := false
	if not router.pending.is_empty():
		changed = router.watchdog(binding(actor()), now)
	if router.ready(now):
		var response := router.queued.duplicate()
		var person := actor()
		var former: Array = router.pending.sent.eligible
		router.receive(response.token, response.raw, binding(person), facts(person, former), now)
		next_validate = now + 250
		changed = true
	var had := not router.preview.is_empty()
	router.expire(now)
	if not router.preview.is_empty() and now >= next_validate:
		var current := facts(actor(), [router.preview.target])
		if not router.supports(current, router.preview):
			router.preview.clear()
			router.status = "ação não está mais disponível"
		next_validate = now + 250
	if changed or (had and router.preview.is_empty()):
		refresh()
	if router.pending.is_empty() and router.preview.is_empty():
		set_process(false)

func refresh() -> void:
	detail.text = "Sem rede · sem influência no jogo"
	advice.text = router.status.capitalize() if router.preview.is_empty() else "Sugestão: " + LABELS[router.preview.target]

func _exit_tree() -> void:
	if router:
		router.cancel()

func enable_local_probe() -> bool:
	var transport := preload("res://world/p324_local_probe.gd")
	if not enabled or not life.isolated_profile() or local_probe or not router.pending.is_empty() \
			or OS.get_environment(transport.PERMIT) != "approved-test-only":
		return false
	local_probe = transport.new()
	return true

func _local_reply(token: Dictionary, raw: String) -> void:
	# Late callbacks cannot mutate a newer request or show a stale preview.
	if router.pending.is_empty() or token != router.pending.token:
		router.trace_outcome(token.get("ticket"), "stale_callback")
		return
	var now := Time.get_ticks_msec()
	router.receive(token, raw, binding(actor()), facts(actor(), router.pending.sent.eligible), now)
	next_validate = now + 250
	refresh()
