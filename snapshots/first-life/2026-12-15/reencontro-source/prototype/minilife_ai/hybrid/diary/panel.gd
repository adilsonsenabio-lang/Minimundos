extends PanelContainer

const Life := preload("res://world/first_life_runtime.gd")
const Coop := preload("res://prototype/minilife_ai/hybrid/diary/cooperative_policy.gd")
const Cloud := preload("res://prototype/minilife_ai/hybrid/diary/cloud_reflection.gd")
const CloudContract := preload("res://prototype/minilife_ai/hybrid/diary/cloud_memory_contract.gd")
const Local := preload("res://prototype/minilife_ai/hybrid/diary/local_reflection.gd")
const Traits := preload("res://prototype/minilife_ai/hybrid/diary/reflection_context.gd")
const FIRST_PERSON := {"ball": "brinquei com a bola", "puddle": "observei a poça", "flowers": "visitei as flores", "rest": "descansei", "company": "tive companhia", "ring": "brinquei de argola"}
const SENSATIONS := {
	"curiosidade": ["Isso despertou minha curiosidade.", "Fiquei bem curioso."],
	"apreco": ["Gostei desse momento.", "Foi bom pra mim!"],
	"calma": ["Isso me trouxe um pouco de calma.", "Fiquei bem sossegado."],
}
var transport := Local.new()
var cloud := Cloud.new()
var backend := 3
var coop_queue: Dictionary = {}
var qa_long_attempts: Dictionary = {}
var qa_focus_marks: Dictionary = {}
var coop_current: Dictionary = {}
var coop_generation := 0
var coop_cooldown: Dictionary = {}
var coop_labels: Dictionary = {}
# One transient diagnostic per actor; never serialized.
var coop_comparison: Dictionary = {}
var coop_replay: Dictionary = {}
var backend_picker: OptionButton
var recall_history: Dictionary = {}
var provider_labels: Dictionary = {}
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
	backend_picker = OptionButton.new()
	backend_picker.add_item("Fonte: Nativa", 0)
	backend_picker.add_item("Fonte: Local", 1)
	backend_picker.add_item("Fonte: Nuvem", 2)
	backend_picker.add_item("Modo: Cooperativo", 3)
	backend_picker.select(backend)
	backend_picker.item_selected.connect(choose_backend)
	compact.add_child(backend_picker)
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
		if backend != 3:
			_cancel()
		refresh()

func set_reflection(enabled: bool) -> void:
	if reflection_on != enabled:
		reflection_on = enabled
		_cancel()
		refresh()

func choose_backend(index: int) -> void:
	if index != backend:
		backend = clampi(index, 0, 3)
		_cancel()
		responses.clear()
		source.clear()
		provider_labels.clear()
		coop_labels.clear()
		refresh()

func _cancel() -> void:
	transport.cancel()
	cloud.cancel()
	ticket += 1
	waiting = false
	coop_generation += 1
	coop_current.clear()
	coop_queue.clear()

func _observe(event: Dictionary) -> void:
	if event.get("outcome", "") != "completed" or not SCENES.has(event.get("id", "")):
		return
	var id: StringName = StringName(event.get("actor", ""))
	var serial: int = event.get("serial", 0)
	if not IDS.has(id) or serial <= int(records.get(id, {}).get("serial", 0)):
		return
	var actor := life.actors[0 if id == &"princess" else 1]
	records[id] = Traits.snapshot(life, actor, event, records.get(id, {}), true)
	var episodes: Array = recall_history.get(id, [])
	var recalled: Dictionary = records[id].duplicate(true)
	recalled["outcome"] = "completed"
	episodes.push_front(recalled)
	if episodes.size() > 8:
		episodes.resize(8)
	recall_history[id] = episodes
	source.erase(id)
	provider_labels.erase(id)
	responses.erase(id)
	coop_labels.erase(id)
	coop_comparison.erase(id)
	coop_replay.erase(id)
	if backend == 3 and reflection_on:
		_enqueue_coop(id)
	elif id == IDS[chosen]:
		_cancel()
		refresh()

func _enqueue_coop(id: StringName, manual: bool = false) -> bool:
	if OS.get_environment("MM_COOP_LONG_10M") == "1" or OS.get_environment("MM_COOP_FOCUS_REAL") == "1":
		if qa_long_attempts.has(id) or not records.has(id) or records[id].get("origem", "") != "player":
			return false
	if backend != 3 or not reflection_on or not records.has(id):
		return false
	if coop_current.get("id") == id or coop_queue.has(id):
		if manual or int(coop_current.get("serial", 0)) == int(records[id].serial):
			return false
	if not manual and Time.get_ticks_msec() < int(coop_cooldown.get(id,0)):
		if id == IDS[chosen]:
			refresh()
		return false
	coop_queue[id] = int(records[id].serial)
	_drain_coop.call_deferred()
	return true

func _drain_coop() -> void:
	if not coop_current.is_empty() or coop_queue.is_empty() or backend != 3 or not reflection_on:
		return
	var id: StringName = coop_queue.keys()[0]
	var serial: int = coop_queue[id]
	coop_queue.erase(id)
	if not records.has(id) or records[id].serial != serial:
		_drain_coop.call_deferred()
		return
	var actor := life.actors[0 if id == &"princess" else 1]
	var context := Traits.snapshot(life, actor, records[id], {}, false)
	var episodes: Array = recall_history.get(id, [])
	var offer := CloudContract.build(context, episodes)
	if not offer.get("memorias", []).is_empty():
		context.lembranca = "outro_episodio_confirmado"
	coop_generation += 1
	var generation := coop_generation
	coop_current = {"id":id,"serial":serial,"event":context,"offer":offer,
		"local_pending":true,"cloud_pending":true,"local":{},"cloud":{}}
	if OS.get_environment("MM_COOP_LONG_10M") == "1" or OS.get_environment("MM_COOP_FOCUS_REAL") == "1":
		qa_long_attempts[id] = true
	if OS.get_environment("MM_COOP_FOCUS_REAL") == "1":
		qa_focus_marks[String(id)+":Qwen"] = {"start":Time.get_ticks_usec()}
	var local_ready := transport.begin(self,context,Traits.permitted(context),_coop_local.bind(generation))
	if OS.get_environment("MM_COOP_FOCUS_REAL") == "1" and not offer.get("memorias",[]).is_empty():
		qa_focus_marks[String(id)+":Groq"] = {"start":Time.get_ticks_usec()}
	var cloud_ready: bool = not offer.get("memorias",[]).is_empty() and cloud.begin(self,context,episodes,_coop_cloud.bind(generation))
	coop_current.local_pending = local_ready
	coop_current.cloud_pending = cloud_ready
	coop_current.cloud_attempted = cloud_ready
	coop_cooldown[id] = Time.get_ticks_msec() + 20000
	refresh()
	_finish_coop(generation)

func _coop_local(result: Dictionary, generation: int) -> void:
	if generation == coop_generation and not coop_current.is_empty():
		if OS.get_environment("MM_COOP_FOCUS_REAL") == "1":
			var label := String(coop_current.id)+":Qwen"
			if qa_focus_marks.has(label):
				qa_focus_marks[label]["end"] = Time.get_ticks_usec()
				qa_focus_marks[label]["valid"] = not result.is_empty()
		coop_current.local = result
		coop_current.local_pending = false
		_finish_coop(generation)

func _coop_cloud(result: Dictionary, generation: int) -> void:
	if generation == coop_generation and not coop_current.is_empty():
		if OS.get_environment("MM_COOP_FOCUS_REAL") == "1":
			var label := String(coop_current.id)+":Groq"
			if qa_focus_marks.has(label):
				qa_focus_marks[label]["end"] = Time.get_ticks_usec()
				qa_focus_marks[label]["valid"] = not result.is_empty()
		coop_current.cloud = result
		coop_current.cloud_pending = false
		_finish_coop(generation)

func _finish_coop(generation: int) -> void:
	if generation != coop_generation or coop_current.is_empty() or coop_current.local_pending or coop_current.cloud_pending:
		return
	var done := coop_current.duplicate(true)
	coop_current.clear()
	var id: StringName = done.id
	if backend == 3 and reflection_on and records.get(id, {}).get("serial") == done.serial:
		var response := Coop.compose(done.event,done.local,done.cloud,done.offer.get("memorias", []))
		responses[id] = response.text
		source[id] = "cooperativo"
		var label := "Nativa + local" if response.local else "Nativa"
		if response.cloud:
			label += " + nuvem (" + response.provider + ")"
			if done.cloud.get("memory_id") == null:
				label += " · sem lembrança escolhida"
		if life.isolated_profile():
			coop_comparison[id] = Coop.compare_memory(done.offer, done.cloud, response.cloud, done.cloud_attempted)
			coop_replay[id] = Coop.replay(done.event, done.local, done.cloud, done.offer)
		coop_labels[id] = label
		# Preserve V1.3's trusted local signal. Cloud never influences the action scorer.
		if response.local and not Traits.render(done.event,done.local).is_empty():
			life.register_valid_local_reflection(id,done.event,done.local)
	refresh()
	_drain_coop.call_deferred()

func request_reflection() -> bool:
	var id: StringName = IDS[chosen]
	if backend == 3:
		return not responses.has(id) and _enqueue_coop(id, true)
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
	if backend == 2:
		var episodes: Array = recall_history.get(id, [])
		var offer := CloudContract.build(context, episodes)
		if not offer.get("memorias", []).is_empty():
			context.lembranca = "outro_episodio_confirmado"
		if offer.is_empty() or offer.memorias.is_empty():
			_finish.bind(own_ticket, id, context, {}, "sem_lembranca").call_deferred()
		elif not cloud.begin(self, context, episodes, _cloud_result.bind(own_ticket,id,context)):
			_finish.bind(own_ticket, id, context, {}, "nuvem_indisponivel").call_deferred()
		return true
	if backend == 1:
		if transport.begin(self, context, Traits.permitted(context), _local_result.bind(own_ticket, id, context)):
			return true
		_finish.bind(own_ticket, id, context, {}, "local_indisponivel").call_deferred()
		return true
	_finish.bind(own_ticket, id, context, {}, "nativo").call_deferred()
	return true

func _cloud_result(result: Dictionary, own_ticket: int, id: StringName, event: Dictionary) -> void:
	if result.is_empty():
		_finish(own_ticket, id, event, {}, "nuvem_indisponivel")
		return
	if own_ticket != ticket or backend != 2 or id != IDS[chosen]:
		return
	var interpretation := Traits.fallback(event)
	interpretation.foco = "episodio" if result.memory_id == null else "lembranca"
	_finish(own_ticket, id, event, interpretation, "nuvem", result.provider + " / " + result.model)

func _local_result(interpretation: Dictionary, own_ticket: int, id: StringName, event: Dictionary) -> void:
	last_local_ms = transport.last_ms
	_finish(own_ticket, id, event, interpretation, "local_indisponivel" if interpretation.is_empty() else "local")

func _finish(own_ticket: int, id: StringName, event: Dictionary, interpretation: Dictionary, origin: String = "local", provider_label: String = "") -> void:
	if own_ticket != ticket or not reflection_on or id != IDS[chosen] \
			or records.get(id, {}).get("serial", 0) != event.serial:
		return
	waiting = false
	var sentence := "" if interpretation.is_empty() else Traits.render(event, interpretation)
	source[id] = origin if not sentence.is_empty() or origin != "local" else "local_indisponivel"
	if origin == "nuvem" and not sentence.is_empty():
		provider_labels[id] = provider_label
	elif origin == "nuvem":
		source[id] = "nuvem_indisponivel"
	if origin == "local" and not sentence.is_empty():
		life.register_valid_local_reflection(id, event, interpretation)
	responses[id] = Traits.render(event, Traits.fallback(event)) if sentence.is_empty() else sentence
	refresh()

func refresh() -> void:
	var id: StringName = IDS[chosen]
	actor_button.text = NAMES[chosen] + " ▾"
	mode_button.text = "Com reflexão" if reflection_on else "Só rotina"
	var event: Dictionary = records.get(id, {})
	body.text = SCENES[event.id][0] if not event.is_empty() else "Ainda não há uma experiência concluída."
	ask.visible = reflection_on
	var waiting_here: bool = (coop_current.get("id") == id or coop_queue.has(id)) if backend == 3 else waiting
	ask.disabled = waiting_here or event.is_empty() or responses.has(id)
	thought.visible = true
	if reflection_on:
		match String(source.get(id, "")):
			"cooperativo":
				footer.text = String(coop_labels.get(id,"Nativa"))
				var diag: Dictionary = coop_comparison.get(id,{})
				if not diag.is_empty():
					var selected: String = str(diag.online_id) if diag.online_id != null else ("nenhuma" if diag.status in ["igual","diferente"] else "—")
					footer.text += "\nEnsaio (%s): nativa %s · nuvem %s · %s" % [", ".join(diag.eligible_ids), str(diag.native_id) if diag.native_id != null else "nenhuma", selected, diag.status]
					var replay: Dictionary = coop_replay.get(id, {})
					if not replay.is_empty():
						footer.text += "\nNativa: %s\nCom local: %s\nCom nuvem: %s\nJuntas: %s" % [replay.native, replay.local, replay.online, replay.both]
			"local": footer.text = "Modelo local · interpretação guiada"
			"nuvem": footer.text = "Nuvem real · " + String(provider_labels.get(id, ""))
			"local_indisponivel": footer.text = "Reflexão nativa · local indisponível"
			"nuvem_indisponivel": footer.text = "Reflexão nativa · nuvem indisponível"
			"sem_lembranca": footer.text = "Reflexão nativa · sem lembrança para consultar"
			_: footer.text = ["Reflexão nativa · sem rede","Modelo local · ainda não consultado","Nuvem · ainda não consultada","Cooperativo · nativa sempre ativa"][backend]
	else:
		footer.text = "Decisão nativa · sem reflexão"
	thought.text = "Modo rotina: sem reflexão." if not reflection_on else ("Pensando…" if waiting_here else (NAMES[chosen] + ": “" + responses[id] + "”" if responses.has(id) else "Quando houver uma lembrança, toque em Refletir."))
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
	cloud.cancel()



