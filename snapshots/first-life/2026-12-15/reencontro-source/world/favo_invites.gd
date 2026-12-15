extends "res://world/acacia_invites.gd"

const RING := preload("res://pilot/ring/ring_pilot.glb")
var pet_offer := false
var pet_next := 0.0
var pet_card: PanelContainer
var pet_accept: Button
var pet_decline: Button
var gesture: Tween
var gesturing: Node3D
var visual_origin := Vector3.ZERO
var port: SubViewport

func _ready() -> void:
	super()
	pet_card = PanelContainer.new()
	pet_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pet_card)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#fff7e2")
	bg.set_corner_radius_all(18)
	bg.shadow_color = Color(0.09, 0.16, 0.14, 0.28)
	bg.shadow_size = 5
	bg.content_margin_left = 8
	bg.content_margin_right = 8
	bg.content_margin_top = 5
	bg.content_margin_bottom = 7
	pet_card.add_theme_stylebox_override("panel", bg)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 1)
	pet_card.add_child(col)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(124, 54)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(icon)
	port = SubViewport.new()
	port.size = Vector2i(220, 110)
	port.own_world_3d = true
	port.transparent_bg = true
	port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	icon.add_child(port)
	port.add_child(RING.instantiate())
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.96
	port.add_child(camera)
	camera.position = Vector3(0.31, 1.0, 0.85)
	camera.look_at(Vector3(0, 0.02, 0))
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -30, 0)
	port.add_child(light)
	icon.texture = port.get_texture()
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	pet_accept = make_button("✓", Color("#386d55"))
	pet_decline = make_button("×", Color("#5d5266"))
	for b: Button in [pet_accept, pet_decline]:
		b.custom_minimum_size = Vector2(53, 42)
		b.add_theme_font_size_override("font_size", 24)
		row.add_child(b)
	pet_accept.tooltip_text = "Brincar de argola"
	pet_decline.tooltip_text = "Agora não"
	pet_accept.pressed.connect(answer.bind(true))
	pet_decline.pressed.connect(answer.bind(false))
	pet_card.hide()

func propose(actor: Node) -> bool:
	if actor.actor_id != &"pet":
		return super(actor)
	if not is_instance_valid(pet_card) or open_now() or life.character_play.active() or life.active_seconds < pet_next:
		return false
	if actor.state != &"idle" or not actor.activity.is_empty() or not actor.available() or actor.partnered:
		return false
	if life.invite_picker.visible or not life.invite_dispatch.is_empty():
		return false
	invited = actor
	pet_offer = true
	until = life.active_seconds + WAIT
	actor.remaining = WAIT + 0.25
	pet_card.show()
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	place_pet_card()
	gesturing = actor.visual
	visual_origin = gesturing.position
	gesture = create_tween()
	for height: float in [0.17, 0.0, 0.11, 0.0]:
		gesture.tween_property(gesturing, "position", visual_origin + Vector3.UP * height, 0.14).set_trans(Tween.TRANS_SINE)
	return true

func _process(delta: float) -> void:
	super(delta)
	if pet_offer and open_now():
		place_pet_card()

func contains_point(point: Vector2) -> bool:
	return super(point) or (pet_card.visible and pet_card.get_global_rect().has_point(point))

func place_pet_card() -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	var anchor: Vector3 = invited.global_position + Vector3.UP * 0.72
	if camera.is_position_behind(anchor):
		pet_card.hide()
		return
	pet_card.show()
	var position2d := camera.unproject_position(anchor)
	var rect := get_viewport().get_visible_rect().size
	pet_card.position = Vector2(clampf(position2d.x - pet_card.size.x / 2.0, 8.0, maxf(8.0, rect.x - pet_card.size.x - 8.0)), clampf(position2d.y - pet_card.size.y - 10.0, 12.0, maxf(12.0, rect.y - pet_card.size.y - 8.0)))

func clear_offer(choice: String) -> void:
	if not pet_offer:
		super(choice)
		return
	var actor := invited
	invited = null
	pet_offer = false
	pet_next = life.active_seconds + COOLDOWN
	pet_card.hide()
	if is_instance_valid(gesture):
		gesture.kill()
	if is_instance_valid(gesturing):
		gesturing.position = visual_origin
	gesturing = null
	if is_instance_valid(actor) and actor.state == &"idle" and actor.activity.is_empty():
		actor.remaining = 0.25
	answered.emit(choice)

func answer(yes: bool) -> void:
	if not pet_offer:
		super(yes)
		return
	if not open_now():
		return
	if yes and life.active_seconds < until and still_available():
		var actor := invited
		clear_offer("accepted")
		life.request("ring", actor, "", true)
	else:
		clear_offer("declined" if not yes else "withdrawn")
