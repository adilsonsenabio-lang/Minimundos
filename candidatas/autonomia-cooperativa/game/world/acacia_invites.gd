extends CanvasLayer

const PromptInput := preload("res://world/prompt_input.gd")
const WAIT := 20.0
const GAP := 3.0
const COOLDOWN := 38.0
const INVITE_BUTTON_WIDTH := 92.0
const INVITE_TOP := 14.0
var responses := PromptInput.new()
var actions := PromptInput.new()
var offer_id := 0
var activity := ""
var free_after := 0.0
var next_review := 0.0
var life: Node
var invited: Node
var card: PanelContainer
var until := 0.0
var next_at := 0.0
var accept_button: Button
var decline_button: Button
var action_button: Button
var question: Label
var title: Label
var discovery_offer := false
var alternative := ""

func _ready() -> void:
	life = get_parent()
	layer = 38
	card = make_offer_panel(Color("#c7859c"))
	var row := make_offer_row(card)
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation", 1)
	row.add_child(copy)
	title = Label.new()
	title.text = "Acácia"
	title.add_theme_color_override("font_color", Color("#864260"))
	title.add_theme_font_size_override("font_size", 14)
	copy.add_child(title)
	question = Label.new()
	question.text = "Vamos brincar de bola?"
	question.add_theme_color_override("font_color", Color("#253b36"))
	question.add_theme_font_size_override("font_size", 17)
	copy.add_child(question)
	accept_button = make_invite_button("Bora!")
	decline_button = make_invite_button("Agora não", true)
	row.add_child(accept_button)
	row.add_child(decline_button)
	card.hide()
	action_button = make_button("", Color("#386d55"))
	action_button.custom_minimum_size = Vector2(212, 46)
	action_button.add_theme_font_size_override("font_size", 18)
	add_child(action_button)
	action_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	action_button.offset_left = -106
	action_button.offset_right = 106
	action_button.offset_top = -96
	action_button.offset_bottom = -50
	action_button.hide()

func make_offer_panel(accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = INVITE_TOP
	panel.offset_bottom = INVITE_TOP
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#fff9ed")
	paper.border_color = accent
	paper.set_border_width_all(1)
	paper.border_width_left = 4
	paper.set_corner_radius_all(15)
	paper.content_margin_left = 13
	paper.content_margin_right = 7
	paper.content_margin_top = 6
	paper.content_margin_bottom = 6
	paper.shadow_color = Color(0.12, 0.21, 0.17, 0.26)
	paper.shadow_size = 6
	paper.shadow_offset = Vector2(0, 2)
	panel.add_theme_stylebox_override("panel", paper)
	return panel

func make_offer_row(panel: PanelContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	return row

func make_invite_button(caption: String, quiet := false) -> Button:
	var b := make_button(caption, Color("#245c48"))
	b.custom_minimum_size = Vector2(INVITE_BUTTON_WIDTH, 46)
	b.add_theme_font_size_override("font_size", 15)
	for state: String in ["normal", "hover", "pressed"]:
		var surface := StyleBoxFlat.new()
		surface.set_corner_radius_all(10)
		surface.content_margin_left = 9
		surface.content_margin_right = 9
		if quiet:
			surface.bg_color = Color("#eee9dc") if state == "normal" else (Color("#e5ddcc") if state == "hover" else Color("#ddd2bf"))
		else:
			surface.bg_color = Color("#245c48") if state == "normal" else (Color("#326d57") if state == "hover" else Color("#1c4838"))
		b.add_theme_stylebox_override(state, surface)
	if quiet:
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, Color("#3f4842"))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(11)
	focus.border_color = Color("#95461f")
	focus.set_expand_margin_all(2.0)
	b.add_theme_stylebox_override("focus", focus)
	return b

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

func can_present() -> bool:
	return not open_now() and life.active_seconds >= free_after and not life.character_play.active() \
			and not life.invite_picker.visible and life.invite_dispatch.is_empty() and not life.tap_pending \
			and life.player_requests.is_empty() and life.phase == &"livre" and not life.p1_mirante_visible() \
			and not life.emotion_diagnostic.visible and not (life.recall and life.recall.box) \
			and not (life.discoveries and life.discoveries.guide)

func present(actor: Node, id: String, yes: Button, no: Button) -> void:
	offer_id += 1
	invited = actor
	activity = id
	until = life.active_seconds + WAIT
	actor.remaining = INF
	responses.bind_button(yes, answer.bind(true, offer_id))
	responses.bind_button(no, answer.bind(false, offer_id))

func propose(actor: Node) -> bool:
	if actor.actor_id != &"princess" or life.active_seconds < next_at or not ready(actor, "ball"):
		return false
	present(actor, "ball", accept_button, decline_button)
	title.text = "Acácia"
	question.text = "Vamos brincar de bola?"
	accept_button.text = "Jogar bola"
	begin_signal(life.ball.global_position)
	return true

func ready(actor: Node, id: String) -> bool:
	return can_present() and actor.state == &"idle" and actor.activity.is_empty() and actor.available() \
			and not actor.partnered and (not life.ilha_viva or life.offer(id, actor, true).cause == "eligible")

func show_discovery(actor: Node, region: String) -> void:
	discovery_offer = true
	present(actor, "discovery", accept_button, decline_button)
	if actor.actor_id == &"princess":
		title.text = "Acácia"
		question.text = "Fui à encosta %s. Vamos?" % region
	else:
		title.text = "Encosta %s" % region
		question.text = "Acompanhar Favo?"
	accept_button.text = "Acompanhar"
	if actor.actor_id == &"princess":
		begin_signal(life.discoveries.fact.point)

func begin_signal(_point: Vector3) -> void:
	card.show()
	accept_button.grab_focus()

func _physics_process(_delta: float) -> void:
	if not open_now():
		return
	if life.active_seconds >= until:
		clear_offer("ignored")
	elif not invited.available():
		clear_offer("needs_rest")
	elif invited.state != &"idle" or not invited.activity.is_empty() or invited.partnered:
		clear_offer("busy")
	elif not alternative.is_empty() and (invited.brain.fatigue >= 0.50 or invited.brain.curiosity < 0.60):
		clear_offer("changed")
	elif not discovery_offer and life.ilha_viva and life.active_seconds >= next_review:
		next_review = life.active_seconds + 0.25
		var cause: String = life.offer(activity, invited, true).cause
		if cause != "eligible":
			clear_offer(cause)

func open_now() -> bool:
	return is_instance_valid(invited)

func clear_offer(choice: String) -> void:
	if not open_now():
		return
	var actor := invited
	var was_discovery := discovery_offer
	var id := activity
	responses.reset()
	free_after = life.active_seconds + GAP
	alternative = ""
	activity = ""
	invited = null
	discovery_offer = false
	card.hide()
	if actor.state == &"idle" and actor.activity.is_empty() and not actor.partnered:
		actor.remaining = 0.25
	if was_discovery:
		life.discoveries.answer(choice, offer_id)
		return
	if id == "ball":
		next_at = life.active_seconds + COOLDOWN
	if choice not in ["accepted", "declined"]:
		var reason: String = "Convite expirado" if choice == "ignored" else life.REFUSAL_TEXT.get(choice, "Convite encerrado")
		life.present_feedback({"target": actor.actor_id, "badge": ""}, life.TITLES[id] + " · " + reason)

func answer(yes: bool, token: int) -> void:
	if token != offer_id or not open_now():
		return
	if life.active_seconds >= until:
		clear_offer("ignored")
		return
	if not yes or discovery_offer:
		clear_offer("accepted" if yes else "declined")
		return
	var actor := invited
	var id := activity
	if actor.state != &"idle" or not actor.activity.is_empty() or actor.partnered:
		clear_offer("busy")
		return
	if not alternative.is_empty() and (actor.brain.fatigue >= 0.50 or actor.brain.curiosity < 0.60):
		clear_offer("changed")
		return
	life.request(id, actor, "", token)

func consume_play(token: int, actor: Node, id: String) -> bool:
	if not open_now() or discovery_offer or token != offer_id or actor != invited or id != activity:
		return false
	if life.active_seconds >= until:
		clear_offer("ignored")
		return false
	clear_offer("accepted")
	return true
