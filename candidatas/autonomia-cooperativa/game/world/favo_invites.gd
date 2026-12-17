extends "res://world/acacia_invites.gd"

const LEAD := 1.22
var pet_offer := false
var pet_next := 0.0
var memory_id := ""
var label: Label
var pet_card: PanelContainer
var pet_accept: Button
var pet_decline: Button
var gesturing: Node3D
var visual_origin := Vector3.ZERO
var initial_yaw := 0.0
var destination_yaw := 0.0
var gesture_start := 0.0
var signaling := false
var observer_yaw := 0.0
var lead_time := 0.0

func _ready() -> void:
	super()
	pet_card = make_offer_panel(Color("#c79864"))
	var row := make_offer_row(pet_card)
	label = Label.new()
	label.text = "Favo · Argola"
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#60472f"))
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	pet_accept = make_invite_button("Brincar")
	pet_decline = make_invite_button("Agora não", true)
	row.add_child(pet_accept)
	row.add_child(pet_decline)
	pet_card.hide()

func propose(actor: Node) -> bool:
	if actor.actor_id != &"pet":
		return super(actor)
	if life.active_seconds < pet_next or not ready(actor, "ring"):
		return false
	present(actor, "ring", pet_accept, pet_decline)
	pet_offer = true
	begin_signal(life.ring.global_position)
	return true

func show_discovery(actor: Node, region: String) -> void:
	super(actor, region)
	if actor.actor_id == &"pet":
		card.hide()
		title.hide()
		question.hide()
		accept_button.text = "Favo · Encosta " + region
		accept_button.custom_minimum_size.x = 198
		begin_signal(life.discoveries.fact.point)

func begin_signal(point: Vector3) -> void:
	gesturing = invited.visual
	visual_origin = gesturing.position
	initial_yaw = gesturing.rotation.y
	var offset: Vector3 = point - invited.global_position
	destination_yaw = atan2(offset.x, offset.z)
	var camera := get_viewport().get_camera_3d()
	var view: Vector3 = camera.global_position - invited.global_position
	observer_yaw = atan2(view.x, view.z)
	lead_time = LEAD
	if invited.actor_id == &"princess":
		# Sample the observer once. At most a half turn, then hold the gaze.
		var arc := clampf(angle_difference(initial_yaw, observer_yaw), -2.96, 2.96)
		observer_yaw = initial_yaw + arc
		lead_time = 0.95 + absf(arc) * 0.17
	else:
		observer_yaw = atan2(camera.global_basis.z.x, camera.global_basis.z.z)
	gesture_start = life.active_seconds
	signaling = true
	# Same token and one deadline, also used by the discovery guide.
	until += lead_time

func show_rematch(evidence: String) -> void:
	memory_id = evidence
	label.text = "Favo · Outra rodada de argola"

func _physics_process(delta: float) -> void:
	super(delta)
	if not gesturing:
		return
	var elapsed: float = life.active_seconds - gesture_start
	var princess: bool = invited.actor_id == &"princess"
	if princess:
		var turn_end := lead_time - 0.59
		var progress := smoothstep(0.0, turn_end, elapsed)
		gesturing.rotation.y = lerpf(initial_yaw, observer_yaw, progress)
		invited.pose.attention = progress * (1.0 - smoothstep(lead_time, lead_time + 0.45, elapsed))
		invited.pose.ask = smoothstep(turn_end, turn_end + 0.31, elapsed) * (1.0 - smoothstep(lead_time - 0.06, lead_time + 0.34, elapsed))
	elif signaling:
		var yaw := lerp_angle(initial_yaw, destination_yaw, smoothstep(0.0, 0.27, elapsed))
		gesturing.rotation.y = lerp_angle(yaw, observer_yaw, smoothstep(0.40, 0.69, elapsed))
		invited.pose.glance = smoothstep(0.1, 0.3, elapsed) * (1.0 - smoothstep(0.4, 0.64, elapsed))
	if signaling:
		if elapsed >= lead_time:
			signaling = false
			var bar := pet_card if pet_offer else card
			bar.show()
			place_offer(bar)
			(pet_accept if pet_offer else accept_button).grab_focus()
	if princess:
		if elapsed >= lead_time + 0.45:
			gesturing = null
		return
	var jump := hop(elapsed - 0.68, 0.41)
	if not memory_id.is_empty():
		jump += 1.2 * hop(elapsed - lead_time - 0.78, 0.44)
	invited.pose.beckon = jump
	gesturing.position.y = visual_origin.y + 0.29 * jump
	if not signaling and (memory_id.is_empty() or elapsed > lead_time + 1.23):
		gesturing = null

# Choose a stable location once, before focus. Never chase a moving camera
# or relocate a button underneath the pointer during an answer.
func place_offer(bar: PanelContainer) -> void:
	bar.reset_size()
	var viewport_size := get_viewport().get_visible_rect().size
	var center := roundf((viewport_size.x - bar.size.x) * 0.5)
	bar.position = Vector2(center, INVITE_TOP)
	var camera := get_viewport().get_camera_3d()
	var face := camera.unproject_position(invited.global_position + Vector3.UP * invited.body.height * 0.78)
	if not bar.get_global_rect().grow(70).has_point(face):
		return
	var edge := viewport_size.x - bar.size.x - 16.0 if face.x < viewport_size.x * 0.5 else 16.0
	var side := Vector2(maxf(8, edge), 70 if edge > center else 16)
	if not Rect2(side, bar.size).grow(70).has_point(face):
		bar.position = side
	else:
		bar.position.y = maxf(16, viewport_size.y - bar.size.y - 88)

func hop(time: float, duration: float) -> float:
	var t := clampf(time / duration, 0.0, 1.0)
	return 4.0 * t * (1.0 - t)

func _input(event: InputEvent) -> void:
	if open_now() and invited.actor_id == &"pet" and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_E and not event.is_command_or_control_pressed() and not event.alt_pressed:
		answer(true, offer_id)
		get_viewport().set_input_as_handled()

func contains_point(point: Vector2) -> bool:
	return super(point) or (pet_card.visible and pet_card.get_global_rect().has_point(point))

func clear_offer(choice: String) -> void:
	if gesturing:
		gesturing.position = visual_origin
		invited.pose.ask = 0.0
		invited.pose.attention = 0.0
		invited.pose.glance = 0.0
		invited.pose.beckon = 0.0
		gesturing = null
	signaling = false
	if pet_offer:
		pet_offer = false
		memory_id = ""
		label.text = "Favo · Argola"
		pet_next = life.active_seconds + COOLDOWN
		pet_card.hide()
	if discovery_offer:
		title.show()
		question.show()
		accept_button.custom_minimum_size.x = INVITE_BUTTON_WIDTH
	super(choice)
