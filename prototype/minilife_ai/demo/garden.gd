extends Control

const Model := preload("res://ai/garden_model.gd")
const GardenView := preload("res://demo/garden_view.gd")
const SaveSession := preload("res://ai/save_session.gd")
const NAMES := {"bola": "Jogar bola", "flores": "Cheirar as flores", "borboleta": "Observar a borboleta", "sombra": "Descansar à sombra"}
const INK := Color("#283e39")
const MUTED := Color("#4c675d")
const PAPER := Color("#f6f4e9")
const GREEN := Color("#355d4b")

var model := Model.new()
var save_path := "user://jardim.json"
var saves: SaveSession
var view := GardenView.new()
var viewport_box := SubViewportContainer.new()
var split := BoxContainer.new()
var safe_margin := MarginContainer.new()
var sidebar := PanelContainer.new()
var status := Label.new()
var feedback := Label.new()
var diagnostic := Label.new()
var tabs := TabContainer.new()
var buttons: Dictionary = {}
var pause_button: Button
var block_button: Button
var profile_picker := OptionButton.new()
var reset_button: Button
var ui_elapsed := 0.0
var backgrounded := false


func box_style(tint: Color, corners: int, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(corners)
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, pad)
	return style


func label(parent: Control, words: String, points: int, tint: Color = INK) -> Label:
	var item := Label.new()
	parent.add_child(item)
	item.text = words
	item.add_theme_font_size_override("font_size", points)
	item.add_theme_color_override("font_color", tint)
	return item


func button(parent: Control, words: String, callback: Callable) -> Button:
	var item := Button.new()
	parent.add_child(item)
	item.text = words
	item.custom_minimum_size.y = 48
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.add_theme_stylebox_override("normal", box_style(Color("#e2e9da"), 8, 7))
	item.add_theme_stylebox_override("hover", box_style(Color("#cfdec7"), 8, 7))
	item.add_theme_stylebox_override("pressed", box_style(GREEN, 8, 7))
	item.add_theme_color_override("font_color", INK)
	item.add_theme_color_override("font_hover_color", INK)
	item.add_theme_color_override("font_pressed_color", Color.WHITE)
	item.pressed.connect(callback)
	return item


func _ready() -> void:
	saves = SaveSession.new(save_path, model)
	model.state_changed.connect(saves.queue_state.bind(model))
	var background := ColorRect.new()
	background.color = PAPER
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe_margin)
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.add_child(split)
	split.add_theme_constant_override("separation", 0)
	split.add_child(viewport_box)
	viewport_box.stretch = true
	viewport_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewport_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var viewport := SubViewport.new()
	viewport.world_3d = World3D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_box.add_child(viewport)
	viewport.add_child(view)
	viewport_box.gui_input.connect(_world_input)
	split.add_child(sidebar)
	sidebar.add_theme_stylebox_override("panel", box_style(PAPER, 0, 18))
	var column := VBoxContainer.new()
	sidebar.add_child(column)
	column.add_theme_constant_override("separation", 7)
	label(column, "MINILIFE AI", 13, MUTED)
	var title := label(column, "Jardim das descobertas", 20)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	status.add_theme_color_override("font_color", GREEN)
	column.add_child(tabs)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_stylebox_override("panel", box_style(PAPER, 0, 6))
	for state: String in ["selected", "unselected", "hovered"]:
		var tint := GREEN if state == "selected" else Color("#dce5d6")
		tabs.add_theme_stylebox_override("tab_" + state, box_style(tint, 7, 13))
	tabs.add_theme_color_override("font_unselected_color", INK)
	tabs.add_theme_color_override("font_hovered_color", INK)
	var invites := _tab("Convites")
	label(invites, "Convide a princesa", 18)
	var help := label(invites, "Toque em um objeto do jardim ou escolha uma atividade.", 15, MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for id: String in NAMES:
		buttons[id] = button(invites, NAMES[id], _invite.bind(id))
	invites.add_child(feedback)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_color_override("font_color", MUTED)
	var adult := _tab("Diagnóstico")
	label(adult, "Painel para adultos", 17)
	adult.add_child(diagnostic)
	diagnostic.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diagnostic.add_theme_font_size_override("font_size", 14)
	diagnostic.add_theme_color_override("font_color", INK)
	label(adult, "Personalidade", 14, MUTED)
	adult.add_child(profile_picker)
	profile_picker.custom_minimum_size.y = 48
	for profile: String in Model.PROFILES:
		profile_picker.add_item(profile)
	profile_picker.item_selected.connect(func(index: int) -> void: model.profile = profile_picker.get_item_text(index))
	pause_button = button(adult, "Pausar", _toggle_pause)
	block_button = button(adult, "Bloquear rota da borboleta", _toggle_route)
	reset_button = button(adult, "Zerar preferências", _reset_preferences)
	if OS.get_name() == "Android":
		label(adult, "Build Android %s" % ProjectSettings.get_setting("application/config/version"), 13, MUTED)
		get_window().size_changed.connect(_layout)
	resized.connect(_layout)
	_layout()
	_update_panel()


func _tab(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	return content


func _layout() -> void:
	var insets := _safe_insets()
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		safe_margin.add_theme_constant_override("margin_" + ["left", "top", "right", "bottom"][side],
			int(ceilf(insets[side])))
	var usable := size - Vector2(insets.x + insets.z, insets.y + insets.w)
	split.vertical = usable.x < 740 and usable.x < usable.y * 1.25
	sidebar.custom_minimum_size = Vector2(0, minf(340, usable.y * 0.48)) if split.vertical \
		else Vector2(clampf(usable.x * 0.44, 244, 340), 0)


func _safe_insets() -> Vector4:
	if OS.get_name() != "Android":
		return Vector4.ZERO
	var window_size := Vector2(get_window().size)
	var area := DisplayServer.get_display_safe_area()
	if area.size.x <= 0 or area.size.y <= 0 or window_size.x <= 0 or window_size.y <= 0:
		return Vector4.ZERO
	var window_position := get_window().position
	var start := Vector2(area.position - window_position).clamp(Vector2.ZERO, window_size)
	var end := Vector2(area.end - window_position).clamp(start, window_size)
	var scale := size / window_size
	var trailing := (window_size - end) * scale
	return Vector4(start.x * scale.x, start.y * scale.y, trailing.x, trailing.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		backgrounded = true
		if saves != null:
			saves.finish()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		backgrounded = false
		if is_node_ready():
			_layout()


func _world_input(event: InputEvent) -> void:
	# Consume only mouse input, including the single click emulated from touch.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var id := view.pick(event.position)
		if not id.is_empty():
			_invite(id)
			viewport_box.accept_event()


func _invite(id: String) -> void:
	if model.invite(id):
		feedback.text = "Convite aceito · " + NAMES[id]
	else:
		feedback.text = "Atividade indisponível agora."
	_update_panel()


func _toggle_pause() -> void:
	model.paused = not model.paused
	pause_button.text = "Retomar" if model.paused else "Pausar"
	_update_panel()


func _toggle_route() -> void:
	var blocked := not bool(model.blocked.get("borboleta", false))
	model.blocked["borboleta"] = blocked
	block_button.text = "Abrir rota da borboleta" if blocked else "Bloquear rota da borboleta"
	_update_panel()


func _reset_preferences() -> void:
	model.preferences.reset()
	model.state_changed.emit()
	_update_panel()


func _physics_process(delta: float) -> void:
	if backgrounded:
		return
	model.step(delta)
	view.update_pose(model, 0.0 if model.paused else delta)


func _process(delta: float) -> void:
	saves.poll()
	ui_elapsed += delta
	if ui_elapsed >= 0.18:
		ui_elapsed = 0.0
		_update_panel()


func _update_panel() -> void:
	var active := model.executor.active
	status.text = "Em pausa" if model.paused else "Observando o jardim"
	if active != null and not model.paused:
		var prefix := "A caminho" if model.executor.phase == "caminhando" else "Agora"
		status.text = prefix + " · " + NAMES[active.id]
	var world := model.snapshot()
	for action in model.actions:
		buttons[action.id].disabled = not action.eligible(world)
	var lines := PackedStringArray(["Concluídas %d   ·   Interrompidas %d" % [model.completed, model.cancelled],
		"Percebidos %d   ·   Memórias %d" % [world.positions.size(), model.memory.ages.size()], "",
		"Necessidade / preferência"])
	for group: String in Model.NEUTRAL:
		lines.append("%s    %.2f / %.2f" % [group.capitalize(), model.needs[group], model.preferences.weights[group]])
	lines.append("")
	lines.append("Última decisão autônoma")
	lines.append("Total  ·  adequação / novidade / acesso / peso")
	for id: String in model.scorer.factors:
		var f: Dictionary = model.scorer.factors[id]
		lines.append("%s %.2f  ·  %.2f / %.2f / %.2f / %.2f" % [id, f.total, f.fit, f.novelty, f.access, f.weight])
	lines.append("")
	lines.append("Save aberto de · " + saves.load_source)
	lines.append("Última gravação · " + saves.write_status())
	diagnostic.text = "\n".join(lines)


func _exit_tree() -> void:
	if saves != null:
		saves.finish()
