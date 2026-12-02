extends Control

const Model := preload("res://ai/garden_model.gd")
const Router := preload("res://hybrid/reflection_router.gd")
const Fake := preload("res://hybrid/fake_provider.gd")
const ReflectionMemory := preload("res://hybrid/reflection_memory.gd")
const Scorer := preload("res://ai/utility_scorer.gd")
const Routine := preload("res://hybrid/routine.gd")
const Ollama := preload("res://hybrid/ollama_provider.gd")

var model := Model.new()
var memory := ReflectionMemory.new()
var local := Fake.new()
var online := Fake.new()
var ollama := Ollama.new(self)
var router := Router.new(model, local, online, ollama)
var diagnostics := Label.new()
var saved: Dictionary
var native_preview := Scorer.new(1)
var biased_preview := Scorer.new(1)
var notice: String = ""
var refresh_elapsed: float = 0.0


func _ready() -> void:
	saved = memory.load_last()
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 20)
	var layout := VBoxContainer.new()
	margin.add_child(layout)
	var title := Label.new()
	title.text = "MiniLife Hybrid AI"
	title.add_theme_font_size_override("font_size", 26)
	layout.add_child(title)
	var modes := OptionButton.new()
	for label: String in ["Nativa", "Local simulado", "Online simulado", "Ollama local · qwen3:1.7b"]:
		modes.add_item(label)
	layout.add_child(modes)
	modes.item_selected.connect(_mode)
	_add_button(layout, "Solicitar reflexão de teste", _request)
	_add_button(layout, "Cancelar e voltar à IA nativa", func() -> void:
		router.cancel()
		modes.select(0)
		_mode(0))
	_add_button(layout, "Convidar para as flores (ação nativa)", func() -> void: model.invite("flores"))
	_add_button(layout, "Guardar prévia validada", _save)
	_add_button(layout, "Apagar memória de reflexão", func() -> void:
		var result := memory.clear()
		saved = memory.load_last()
		notice = "Memória removida" if result == OK else "Não foi possível apagar toda a memória")
	diagnostics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(diagnostics)
	_refresh()


func _add_button(layout: Control, caption: String, handler: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 44.0
	layout.add_child(button)
	button.pressed.connect(handler)


func _mode(index: int) -> void:
	router.cancel()
	router.local_enabled = index == 1 or index == 2
	router.ollama_enabled = index == 3
	router.online_enabled = index == 2
	router.online_authorized = index == 2
	router.online_first = index == 2


func _request() -> void:
	local.payload = '{"schema":1,"target":"sombra","reason":"descanso","boost":0.05,"ttl":20}'
	online.payload = local.payload
	notice = "" if router.request() else "Consulta em andamento ou intervalo mínimo ativo"
	_refresh()


func _save() -> void:
	var issue := router.choice_issue()
	if not issue.is_empty():
		notice = issue
		_refresh()
		return
	var error := memory.save_last(router.choice)
	if error == OK:
		saved = memory.load_last()
	notice = "Prévia guardada localmente" if error == OK else "Falha ao guardar a prévia"


func _physics_process(delta: float) -> void:
	model.step(delta)


func _process(delta: float) -> void:
	router.advance(delta)
	refresh_elapsed += delta
	if refresh_elapsed >= 0.18:
		refresh_elapsed = 0.0
		_refresh()


func _refresh() -> void:
	var proposal := "—"
	if router.choice_issue().is_empty():
		var target: String = router.choice.target
		var world := model.snapshot()
		var native := native_preview.choose(world, model.actions, model.memory, model.preferences.weights)
		var weights := model.preferences.weights.duplicate()
		var category: String = Routine.CATEGORIES[target]
		weights[category] = minf(1.0, weights[category] + router.choice.boost)
		var preview := biased_preview.choose(world, model.actions, model.memory, weights)
		var baseline_score := float(native_preview.factors.get(target, {}).get("total", 0.0))
		var preview_score := float(biased_preview.factors.get(target, {}).get("total", 0.0))
		proposal = "%s · pontuação %.3f → %.3f · escolha de prévia %s → %s" % [
			target, baseline_score, preview_score, native.id if native != null else "—",
			preview.id if preview != null else "—"]
	var stored: String = str(saved.get("target", "—"))
	diagnostics.text = "\n".join([
		"Fonte: " + router.source + " · " + router.status,
		"Proposta: " + proposal,
		"Última prévia guardada: " + stored,
		"Consultas online simuladas: %d/3 · latência simulada: %.2f s · custo real: zero" %
			[router.online_calls, router.simulated_latency],
		"Ollama local · latência da última consulta: " +
			("%.2f s" % router.real_latency if router.real_latency >= 0.0 else "—"),
		"Ações nativas concluídas: %d" % model.completed,
		"Preferências nativas: " + str(model.preferences.weights), notice,
		"A prévia é isolada. A simulação nativa continua responsável pelo jardim.",
	])
