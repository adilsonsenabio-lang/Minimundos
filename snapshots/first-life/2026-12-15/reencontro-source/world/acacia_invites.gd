extends CanvasLayer

signal answered(choice: String)
const WAIT := 9.0
const COOLDOWN := 38.0
var life: Node
var invited: Node
var card: PanelContainer
var until := 0.0
var next_at := 0.0
var accept_button: Button
var decline_button: Button
var action_button: Button

func _ready() -> void:
	life = get_parent()
	layer = 38
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	card.offset_left = -139
	card.offset_right = 139
	card.offset_top = 32
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#fff7e2")
	bg.set_corner_radius_all(17)
	bg.shadow_color = Color(0.09, 0.16, 0.14, 0.27)
	bg.shadow_size = 5
	bg.content_margin_left = 14
	bg.content_margin_right = 14
	bg.content_margin_top = 10
	bg.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", bg)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var title := Label.new()
	title.text = "Acácia"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#755565"))
	title.add_theme_font_size_override("font_size", 16)
	col.add_child(title)
	var question := Label.new()
	question.text = "Vamos brincar de bola?"
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_color_override("font_color", Color("#283649"))
	question.add_theme_font_size_override("font_size", 21)
	col.add_child(question)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	accept_button = make_button("Bora!", Color("#386d55"))
	decline_button = make_button("Agora não", Color("#5d5266"))
	row.add_child(accept_button)
	row.add_child(decline_button)
	accept_button.pressed.connect(answer.bind(true))
	decline_button.pressed.connect(answer.bind(false))
	card.hide()
	action_button = make_button("", Color("#386d55"))
	action_button.custom_minimum_size = Vector2(212, 46)
	action_button.add_theme_font_size_override("font_size", 18)
	add_child(action_button)
	action_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	action_button.offset_left = -106
	action_button.offset_right = 106
	action_button.offset_top = -100
	action_button.offset_bottom = -54
	action_button.hide()

func contains_point(point: Vector2) -> bool:
	return (card.visible and card.get_global_rect().has_point(point)) \
			or (action_button.visible and action_button.get_global_rect().has_point(point))

func make_button(caption: String, color: Color) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(110, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for mode: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color if mode == "normal" else (color.lightened(0.11) if mode == "hover" else color.darkened(0.12))
		style.set_corner_radius_all(10)
		b.add_theme_stylebox_override(mode, style)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color.WHITE)
	return b

func propose(actor: Node) -> bool:
	if not is_instance_valid(card) or open_now() or life.character_play.active() or life.active_seconds < next_at:
		return false
	if actor.actor_id != &"princess" or actor.state != &"idle" or not actor.activity.is_empty() or not actor.available():
		return false
	if life.invite_picker.visible or not life.invite_dispatch.is_empty():
		return false
	invited = actor
	until = life.active_seconds + WAIT
	actor.remaining = WAIT + 0.25
	card.show()
	return true

func _process(_delta: float) -> void:
	if not is_instance_valid(invited):
		return
	if life.active_seconds >= until:
		clear_offer("ignored")
	elif not still_available():
		clear_offer("withdrawn")

func still_available() -> bool:
	return is_instance_valid(invited) and invited.state == &"idle" and invited.activity.is_empty() and invited.available() and not invited.partnered and not life.invite_picker.visible and life.invite_dispatch.is_empty()

func open_now() -> bool:
	return is_instance_valid(invited)

func clear_offer(choice: String) -> void:
	var actor := invited
	invited = null
	next_at = life.active_seconds + COOLDOWN
	card.hide()
	if is_instance_valid(actor) and actor.state == &"idle" and actor.activity.is_empty():
		actor.remaining = 0.25
	answered.emit(choice)

func answer(yes: bool) -> void:
	if not open_now():
		return
	if yes and life.active_seconds < until and still_available():
		var actor := invited
		clear_offer("accepted")
		life.request("ball", actor, "", true)
	else:
		clear_offer("declined" if not yes else "withdrawn")
