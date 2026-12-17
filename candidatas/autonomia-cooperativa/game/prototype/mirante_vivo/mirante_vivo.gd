extends Node
## Presents the view and reacts to real arrivals. Never dispatches a request.

const FACT_WINDOW := 60.0
const LOOKOUT_RADIUS := 0.85
const FAVO_RADIUS := 3.0
const LINE_TIME := 3.2
const POINT_FIRST := 0.72
const GESTURE_TIME := 0.94
const GESTURE_IN := 0.28
const GESTURE_HOLD := 0.24
const GESTURE_PITCH := 0.42
const CONTROLS_HINT := "Clique para interagir    ·    Botão direito para girar    ·    Roda para aproximar"

@onready var life = get_parent().get_node("MiniLife")
@onready var lookout: Marker3D = get_parent().get_node("FirstLife/Approaches/Lookout")
var acacia: Node3D
var favo: Node3D
var bubble: Label3D
var fact := ""
var fact_at := -INF
var fact_serial := 0
var highest_serial := 0
var used_fact := 0
var line_left := 0.0
var gesture_left := 0.0
var favo_visual: Node3D
var visual_rest := 0.0
var exploration_line := false
var exploration_gesture := false
var morning_hint: Label
var morning_moment_seen := false
var intro_seen := false
var lookout_gesture := false
var visitors: Array[Node3D] = []
var solo: Button
var watching := false
var elapsed := 0.0
var origin_focus: Vector3
var origin_pitch: float
var origin_yaw: float
var origin_size: float
var sunlight: float
@onready var camera = $"../Camera3D"
@onready var sun: DirectionalLight3D = $"../Sun"
@onready var falls: Node3D = $"../FirstLife/LakeAndFalls"

# Only the solo choice moves the existing camera. Any manual input takes over
# at its current pose. A completed visit retraces the path automatically.
func start_view() -> void:
	if not life.invite_picker.visible or life.pending_object != "explore":
		return
	life.close_invite()
	dismiss()
	life.recall.dismiss()
	origin_focus = camera.focus
	origin_pitch = camera.pitch
	origin_yaw = camera.yaw
	origin_size = camera.size
	sunlight = sun.light_energy
	elapsed = 0.0
	watching = true
	if favo in visitors and favo_available_for_view():
		nod_at_lookout()

func favo_available_for_view() -> bool:
	return favo.available() and favo.state == &"idle" and favo.activity.is_empty() and not favo.partnered and flat_distance(favo, lookout) <= 1.65

func stop_view() -> void:
	if watching:
		watching = false
		sun.light_energy = sunlight
		if not exploration_gesture:
			end_gesture()
		morning_hint.hide()

func update_view(delta: float) -> void:
	if foreground_busy() or life.emotion_diagnostic.visible:
		stop_view()
		return
	elapsed += delta
	var amount := smoothstep(0.0, 1.55, elapsed) * (1.0 - smoothstep(7.4, 9.0, elapsed))
	var drift := smoothstep(1.55, 7.4, elapsed)
	var target := (falls.global_position + Vector3(-1.42 + 0.51 * drift, 1.05, 0.45)).limit_length(camera.island_radius * 0.82)
	camera.focus = origin_focus.lerp(target, amount)
	camera.yaw = origin_yaw + angle_difference(origin_yaw, -0.48 + 0.17 * drift) * amount
	camera.pitch = lerpf(origin_pitch, deg_to_rad(22.0 + 3.0 * drift), amount)
	camera.size = lerpf(origin_size, (6.35 - 0.55 * drift) * camera._portrait_scale(), amount)
	camera._update_pose()
	sun.light_energy = sunlight + 0.045 * amount
	if elapsed >= 9.0:
		stop_view()

func _ready() -> void:
	if life.session == null:
		set_process(false)
		set_process_input(false)
		return
	acacia = life.actors[0]
	favo = life.actors[1]
	favo_visual = favo.get_node("Visual")
	bubble = Label3D.new()
	bubble.name = "MiranteSpeech"
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.font_size = 30
	bubble.outline_size = 6
	bubble.modulate = Color(1.0, 0.97, 0.88)
	bubble.outline_modulate = Color(0.13, 0.10, 0.16)
	bubble.visible = false
	bubble.position = Vector3(0, 3.15, 0)
	bubble.pixel_size = 0.014
	acacia.add_child(bubble)
	life.interaction_finished.connect(on_native_result)
	if life.ilha_viva:
		solo = life.acacia_invites.make_button("Ver a cachoeira", Color("#306362"))
		solo.hide()
		life.invite_picker.get_node("Row").add_child(solo)
		morning_hint = Label.new()
		morning_hint.name = "MorningHint"
		morning_hint.text = CONTROLS_HINT
		morning_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		morning_hint.add_theme_color_override("font_color", Color("#fff7df"))
		var ribbon := StyleBoxFlat.new()
		ribbon.bg_color = Color("#183739ce")
		ribbon.set_corner_radius_all(14)
		ribbon.content_margin_left = 16
		ribbon.content_margin_right = 16
		ribbon.content_margin_top = 6
		ribbon.content_margin_bottom = 6
		morning_hint.add_theme_stylebox_override("normal", ribbon)
		morning_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		morning_hint.add_theme_font_size_override("font_size", 14)
		life.get_node("Status").add_child(morning_hint)
		morning_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		morning_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
		morning_hint.offset_left = 0
		morning_hint.offset_right = 0
		morning_hint.offset_top = -8
		morning_hint.offset_bottom = -8
		morning_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN

func on_native_result(event: Dictionary) -> void:
	var serial := int(event.get("serial", 0))
	if serial <= highest_serial:
		return
	highest_serial = serial
	if life.ilha_viva and event.id == "explore" and event.outcome == "completed" \
			and (event.origin == "player" or (watching and event.actor == &"princess")):
		var visitor: Node3D = life.targets[event.actor]
		if flat_distance(visitor, lookout) <= (1.65 if visitor == favo else LOOKOUT_RADIUS) and visitor.available():
			if visitor not in visitors:
				visitors.append(visitor)
			if visitor == favo and not foreground_busy() and gesture_left <= 0.0:
				nod_at_lookout()
			elif visitor == acacia:
				if watching:
					visitor.remaining = LINE_TIME
				show_moment()
		return
	if event.get("actor") != &"princess" or event.get("outcome") != "completed":
		return
	var action := String(event.get("id", ""))
	match action:
		"puddle":
			if event.get("cause") != "observed_dry_bank":
				return
			remember_fact("Parei pra olhar a poça.", serial)
		"flowers":
			remember_fact("Fui ver as flores!", serial)
		"rest":
			remember_fact("Tirei um tempinho pra descansar.", serial)
		"explore":
			if event.get("origin") == "player" and flat_distance(acacia, lookout) <= LOOKOUT_RADIUS:
				show_moment()

func remember_fact(line: String, serial: int) -> void:
	fact = line
	fact_at = float(life.active_seconds)
	fact_serial = serial

func show_moment() -> void:
	if foreground_busy() or (life.ilha_viva and (acacia not in visitors or not acacia.available() or acacia.state != &"idle" or acacia.partnered or not acacia.activity.is_empty() or flat_distance(acacia, lookout) > LOOKOUT_RADIUS)):
		return
	var recent_fact := not fact.is_empty() and fact_serial > used_fact \
			and float(life.active_seconds) - fact_at <= FACT_WINDOW
	if life.ilha_viva:
		if morning_moment_seen:
			return
		var played_ball: bool = life.experiences.history.princess.any(func(entry): return life.experiences.valid_entry(entry, "princess"))
		bubble.text = "Olha a cascata!" if watching else ("A gente jogou bola." if played_ball else (fact if recent_fact else "Olha a cascata!"))
	else:
		if not recent_fact:
			return
		used_fact = fact_serial
		bubble.text = fact
	bubble.visible = not life.ilha_viva
	line_left = LINE_TIME

func nod_at_lookout() -> void:
	lookout_gesture = true
	visual_rest = favo_visual.rotation.x
	gesture_left = GESTURE_TIME

func foreground_busy() -> bool:
	var invite = life.get_node_or_null("AcaciaInvites")
	if is_instance_valid(invite) and invite.open_now():
		return true
	if life.ilha_viva and (life.invite_picker.visible or not life.invite_dispatch.is_empty() or life.character_play.active() \
			or (life.discoveries and life.discoveries.guide)):
		return true
	var memory = life.get_node_or_null("MemoryBubblesP0")
	return is_instance_valid(memory) and is_instance_valid(memory.box)

func show_exploration(actor: Node, line: String) -> void:
	if actor == acacia:
		dismiss()
		exploration_line = true
		bubble.text = line
		bubble.show()
	else:
		end_gesture()
		exploration_gesture = true
		visual_rest = favo_visual.rotation.x
		gesture_left = GESTURE_TIME

func end_exploration(actor: Node) -> void:
	if actor == acacia and exploration_line:
		exploration_line = false
		bubble.hide()
	elif actor == favo and exploration_gesture:
		exploration_gesture = false
		end_gesture()

func favo_available() -> bool:
	return favo.available() and favo.state == &"idle" and not favo.partnered and favo.activity.is_empty() and flat_distance(favo, acacia) <= FAVO_RADIUS

func flat_distance(a: Node3D, b: Node3D) -> float:
	var offset := a.global_position - b.global_position
	return Vector2(offset.x, offset.z).length()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel") or event.is_action_pressed("camera_reset") or event is InputEventScreenTouch or event is InputEventScreenDrag or (event is InputEventMouseButton and event.pressed) or (event is InputEventMouseMotion and event.button_mask != 0):
		if watching:
			stop_view()
			if event.is_action_pressed("cancel"):
				get_viewport().set_input_as_handled()
		if line_left > 0.0 or (lookout_gesture and gesture_left > 0.0 and not exploration_gesture):
			dismiss()
		elif exploration_line:
			end_exploration(acacia)

func _process(delta: float) -> void:
	if watching:
		update_view(delta)
	if is_instance_valid(morning_hint):
		update_morning_hint()
		morning_hint.reset_size()
		morning_hint.position.x = roundf((get_viewport().get_visible_rect().size.x - morning_hint.size.x) * 0.5)
	for visitor: Node3D in visitors.duplicate():
		if visitor.state != &"idle" or not visitor.available() or visitor.partnered or not visitor.activity.is_empty():
			visitors.erase(visitor)
		elif not life.acacia_invites.open_now() or life.acacia_invites.invited != visitor:
			visitor.face(falls, delta)
	if gesture_left > 0.0:
		if exploration_gesture or (not foreground_busy() and (favo in visitors or favo_available())):
			update_gesture(delta)
		else:
			end_gesture()
	if line_left <= 0.0:
		return
	line_left = maxf(0.0, line_left - delta)
	if line_left == 0.0 or foreground_busy() or flat_distance(acacia, lookout) > LOOKOUT_RADIUS or (life.ilha_viva and (acacia not in visitors or life.emotion_diagnostic.visible or not life.player_requests.is_empty())):
		dismiss()
		return
	if life.ilha_viva:
		var t := LINE_TIME - line_left
		bubble.pixel_size = minf(0.014, camera.size / 790.0)
		if t >= POINT_FIRST and not bubble.visible:
			bubble.show()
			morning_moment_seen = true
			if bubble.text == fact:
				used_fact = fact_serial
			if favo_available() and not lookout_gesture:
				nod_at_lookout()
		acacia.pose.notice = smoothstep(0.05, 0.52, t) * (1.0 - smoothstep(1.45, 2.15, t))
		acacia.pose.attention = smoothstep(0.0, 0.38, t) * (1.0 - smoothstep(1.8, 2.45, t))

func update_gesture(delta: float) -> void:
	gesture_left = maxf(0.0, gesture_left - delta)
	var elapsed := GESTURE_TIME - gesture_left
	var dip := 0.0
	var rise := 0.12 if not exploration_gesture else GESTURE_IN
	if elapsed < rise:
		dip = smoothstep(0.0, rise, elapsed)
	elif elapsed < GESTURE_IN + GESTURE_HOLD:
		dip = 1.0
	else:
		dip = 1.0 - smoothstep(GESTURE_IN + GESTURE_HOLD, GESTURE_TIME, elapsed)
	if lookout_gesture and not exploration_gesture:
		favo.pose.beckon = dip * 0.75
	favo_visual.rotation.x = visual_rest + GESTURE_PITCH * dip
	if gesture_left == 0.0:
		end_gesture()

func end_gesture() -> void:
	if lookout_gesture and not exploration_gesture:
		favo.pose.beckon = 0.0
		lookout_gesture = false
	if gesture_left > 0.0:
		favo_visual.rotation.x = visual_rest
	gesture_left = 0.0

func dismiss() -> void:
	if line_left > 0.0 or acacia.pose.notice > 0.0:
		acacia.pose.attention = 0.0
	line_left = 0.0
	acacia.pose.notice = 0.0
	bubble.hide()
	if not exploration_gesture:
		end_gesture()

func update_morning_hint() -> void:
	if watching:
		morning_hint.text = "Mirante    ·    Esc ou mova a câmera para sair"
		morning_hint.visible = elapsed < 2.4 and line_left <= 0.0
		return
	if life.hints.thought or (life.acacia_invites.signaling and life.acacia_invites.alternative.is_empty()):
		morning_hint.hide()
		return
	if life.hints and life.hints.caption != "" and not life.emotion_diagnostic.visible:
		morning_hint.text = life.hints.caption
		morning_hint.visible = true
		return
	if life.discoveries and life.discoveries.guide and not life.acacia_invites.open_now():
		morning_hint.text = life.discoveries.hint()
		morning_hint.visible = true
		return
	intro_seen = intro_seen or life.invite_picker.visible or life.active_seconds >= 7.0
	morning_hint.visible = not intro_seen and not foreground_busy() and line_left <= 0.0 \
			and life.message_time <= 0.0 and not life.emotion_diagnostic.visible
	if morning_hint.visible:
		morning_hint.text = CONTROLS_HINT
