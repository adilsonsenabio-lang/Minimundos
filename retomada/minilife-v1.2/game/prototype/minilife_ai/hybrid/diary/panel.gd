extends PanelContainer

const Life := preload("res://world/first_life_runtime.gd")
const Local := preload("res://prototype/minilife_ai/hybrid/diary/local_reflection.gd")
const Traits := preload("res://prototype/minilife_ai/hybrid/diary/reflection_context.gd")
const FIRST_PERSON := {"ball": "brinquei com a bola", "puddle": "observei a poça", "flowers": "visitei as flores", "rest": "descansei", "company": "tive companhia", "ring": "brinquei de argola"}
const SENSATIONS := {
	"curiosidade": ["Isso despertou minha curiosidade.", "Fiquei bem curioso."],
	"apreco": ["Gostei desse momento.", "Foi bom pra mim!"],
	"calma": ["Isso me trouxe um pouco de calma.", "Fiquei bem sossegado."],
}
var transport := Local.new()
var source := {}
var footer: Label
var last_local_ms := 0
var last_fact: Dictionary = {}

const SCENES := {
	"ball": ["Brincou com a bola", "A brincadeira me animou.", "Gostei de correr atrás da bola!"],
	"puddle": ["Observou a poça", "A água me deixou curiosa.", "Parei para olhar a água."],
	"flowers": ["Visitou as flores", "Gostei de parar perto das flores.", "Quero visitar aquelas flores de novo."],
	"rest": ["Descansou", "Uma pausa me fez bem.", "Foi bom descansar um pouco."],
	"company": ["Passou um tempo em companhia", "Gostei de ter companhia.", "Foi bom ficar por perto."],
	"ring": ["Brincou de argola", "Gostei da brincadeira de argola.", "Brincar de argola foi divertido."],
}
const IDS := [&"princess", &"pet"]
const NAMES := ["Acácia", "Favo"]
var life: Life
var records: Dictionary = {}
var responses: Dictionary = {}
var ticket := 0
var chosen := 0
var reflection_on := true
var waiting := false
var actor_button: Button
var mode_button: Button
var ask: Button
var body: Label
var thought: Label
var compact: VBoxContainer
var history: Node
var invitation_lines: Label
const INVITE_NAMES := {"ball":"Bola", "puddle":"Poça", "flowers":"Flores", "ring":"Argola", "company":"Companhia", "explore":"Explorar", "rest":"Descanso"}
const DECISION_EXPLANATIONS := {
	"resting":"estava descansando", "needs_rest":"precisava descansar", "trip_needs_rest":"a caminhada cansaria demais",
	"rest_not_needed":"ainda não precisava descansar", "busy":"já estava fazendo outra atividade", "already_doing":"já estava fazendo isso",
	"shared_busy":"a atividade estava ocupada", "partner_rest":"o outro precisava descansar", "partner_busy":"o outro estava ocupado",
	"object_interest":"preferiu fazer outra coisa", "company_interest":"preferiu ficar só", "partner_interest":"o outro preferiu fazer outra coisa",
	"exploration_interest":"preferiu ficar por aqui", "activity_cooldown":"precisava esperar um pouquinho", "visitor_cooldown":"tinha acabado de fazer isso",
	"no_safe_path":"não encontrou caminho seguro", "trip_too_long":"não conseguia chegar pelo caminho atual",
	"position_adjustment":"precisava se posicionar melhor", "out_of_reach":"não conseguiu se aproximar",
}


static func mount(runtime: Life, decision_history: Node = null) -> PanelContainer:
	var layer := CanvasLayer.new()
	layer.name = "MiniLifePreview"
	layer.layer = 10
	runtime.get_parent().add_child(layer)
	var node := new()
	node.name = "ReflectionCard"
	node.life = runtime
	node.history = decision_history
	layer.add_child(node)
	return node

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_right = -12.0
	offset_left = -280.0
	offset_top = 68.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#24372cee")
	style.border_color = Color("#adc69c")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	for side: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 10)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var collapse := Button.new()
	collapse.text = "Caderno da ilha  −"
	collapse.pressed.connect(func() -> void:
		compact.visible = not compact.visible
		collapse.text = "Caderno da ilha  −" if compact.visible else "Caderno da ilha  +"
		if not compact.visible:
			reset_size())
	box.add_child(collapse)
	compact = VBoxContainer.new()
	compact.add_theme_constant_override("separation", 5)
	box.add_child(compact)
	var row := HBoxContainer.new()
	compact.add_child(row)
	actor_button = Button.new()
	actor_button.pressed.connect(func() -> void: choose(1 - chosen))
	row.add_child(actor_button)
	mode_button = Button.new()
	mode_button.pressed.connect(func() -> void: set_reflection(not reflection_on))
	row.add_child(mode_button)
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 15)
	var event_heading := Label.new()
	event_heading.text = "1. O que aconteceu"
	compact.add_child(event_heading)
	compact.add_child(body)
	var thought_heading := Label.new()
	thought_heading.text = "2. O que pensou"
	compact.add_child(thought_heading)
	ask = Button.new()
	ask.text = "Refletir sobre isso"
	ask.pressed.connect(func() -> void: request_reflection())
	compact.add_child(ask)
	thought = Label.new()
	thought.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	thought.add_theme_font_size_override("font_size", 15)
	thought.add_theme_color_override("font_color", Color("#f2ddaa"))
	compact.add_child(thought)
	footer = Label.new()
	footer.text = "Prévia simulada · sem IA ou rede"
	footer.add_theme_font_size_override("font_size", 12)
	compact.add_child(footer)
	if is_instance_valid(history):
		var history_heading := Label.new()
		history_heading.text = "3. Últimos convites"
		compact.add_child(history_heading)
		invitation_lines = Label.new()
		invitation_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		invitation_lines.add_theme_font_size_override("font_size", 14)
		compact.add_child(invitation_lines)
		history.connect("changed", _refresh_invites)
	life.interaction_finished.connect(_observe)
	refresh()

func choose(index: int) -> void:
	if chosen != index:
		chosen = clampi(index, 0, 1)
		_cancel()
		refresh()

func set_reflection(enabled: bool) -> void:
	if reflection_on != enabled:
		reflection_on = enabled
		_cancel()
		refresh()

func _cancel() -> void:
	transport.cancel()
	ticket += 1
	waiting = false

func _observe(event: Dictionary) -> void:
	if event.get("outcome", "") != "completed" or not SCENES.has(event.get("id", "")):
		return
	var id: StringName = StringName(event.get("actor", ""))
	var serial: int = event.get("serial", 0)
	if not IDS.has(id) or serial <= int(records.get(id, {}).get("serial", 0)):
		return
	var actor := life.actors[0 if id == &"princess" else 1]
	records[id] = Traits.snapshot(life, actor, event, records.get(id, {}), true)
	source.erase(id)
	responses.erase(id)
	if id == IDS[chosen]:
		_cancel()
		refresh()

func request_reflection() -> bool:
	var id: StringName = IDS[chosen]
	if not reflection_on or waiting or not records.has(id) or responses.has(id):
		return false
	var event: Dictionary = records[id].duplicate()
	ticket += 1
	var own_ticket := ticket
	waiting = true
	refresh()
	var actor := life.actors[chosen]
	var context := Traits.snapshot(life, actor, event, {}, false)
	last_fact = context.duplicate()
	var allowed := Traits.permitted(context)
	if not transport.begin(self, context, allowed, _local_result.bind(own_ticket, id, context)):
		get_tree().create_timer(0.28).timeout.connect(_finish.bind(own_ticket, id, context, {}), CONNECT_ONE_SHOT)
	return true

func _local_result(interpretation: Dictionary, own_ticket: int, id: StringName, event: Dictionary) -> void:
	last_local_ms = transport.last_ms
	_finish(own_ticket, id, event, interpretation)

func _finish(own_ticket: int, id: StringName, event: Dictionary, interpretation: Dictionary) -> void:
	if own_ticket != ticket or not reflection_on or id != IDS[chosen] \
			or records.get(id, {}).get("serial", 0) != event.serial:
		return
	waiting = false
	var sentence := "" if interpretation.is_empty() else Traits.render(event, interpretation)
	source[id] = "simulado" if sentence.is_empty() else "local"
	responses[id] = Traits.render(event, Traits.fallback(event)) if sentence.is_empty() else sentence
	refresh()

func refresh() -> void:
	var id: StringName = IDS[chosen]
	actor_button.text = NAMES[chosen] + " ▾"
	mode_button.text = "Com reflexão" if reflection_on else "Só rotina"
	var event: Dictionary = records.get(id, {})
	body.text = SCENES[event.id][0] if not event.is_empty() else "Ainda não há uma experiência concluída."
	ask.visible = reflection_on
	ask.disabled = waiting or event.is_empty() or responses.has(id)
	thought.visible = true
	footer.text = "Modelo local · interpretação guiada" if source.get(id, "") == "local" and reflection_on else "Reflexão simulada · sem nuvem"
	thought.text = "Modo rotina: sem reflexão." if not reflection_on else ("Pensando…" if waiting else (NAMES[chosen] + ": “" + responses[id] + "”" if responses.has(id) else "Quando houver uma lembrança, toque em Refletir."))
	_refresh_invites()

func _refresh_invites() -> void:
	if not is_instance_valid(invitation_lines):
		return
	var lines := PackedStringArray()
	var all: Array = history.get("rows")
	for i in range(all.size() - 1, maxi(-1, all.size() - 4), -1):
		var row: Dictionary = all[i]
		lines.append(explain_invite(row))
	invitation_lines.text = "\n".join(lines) if not lines.is_empty() else "Clique num objeto da ilha e escolha quem convidar."

static func explain_invite(row: Dictionary) -> String:
	var actor := str(row.get("personagem", ""))
	var subject := "Acácia" if actor == "princess" else ("Favo" if actor == "pet" else "Convite")
	var title: String = INVITE_NAMES.get(row.get("atividade", ""), "Atividade")
	var prefix := subject + " · " + title + ": "
	if row.get("desfecho") == "completed":
		return prefix + "concluiu."
	if row.get("desfecho") in ["cancelled", "interrupted"]:
		var why: String = DECISION_EXPLANATIONS.get(row.get("motivo_desfecho", ""), "")
		return prefix + ("não terminou: " + why + "." if not why.is_empty() else "não terminou.")
	if row.get("decisao") == "refused" or row.get("desfecho") in ["refused", "recusado"]:
		var reason: String = row.get("motivo_desfecho", row.get("motivo_nativo", ""))
		return prefix + String(DECISION_EXPLANATIONS.get(reason, "recusou; motivo não registrado")) + "."
	if row.get("decisao") == "accepted":
		return prefix + "aceitou; ainda não terminou."
	return prefix + "convite em aberto."


func _exit_tree() -> void:
	transport.cancel()



