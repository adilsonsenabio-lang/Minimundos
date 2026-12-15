extends Node
## Read-only observer of First Life events. No gameplay actions or saves.

const FACT_WINDOW := 60.0
const LOOKOUT_RADIUS := 0.85
const FAVO_RADIUS := 3.0
const LINE_TIME := 3.2
const GESTURE_TIME := 0.94
const GESTURE_IN := 0.28
const GESTURE_HOLD := 0.24
const GESTURE_PITCH := 0.42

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

func _ready() -> void:
	acacia = life.actors[0]
	favo = life.actors[1]
	favo_visual = favo.get_node("Visual")
	bubble = Label3D.new()
	bubble.name = "MiranteSpeech"
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.font_size = 30
	bubble.outline_size = 6
	bubble.pixel_size = 0.021
	bubble.modulate = Color(1.0, 0.97, 0.88)
	bubble.outline_modulate = Color(0.13, 0.10, 0.16)
	bubble.visible = false
	bubble.position = Vector3(0, 5.30, 0)
	acacia.add_child(bubble)
	life.interaction_finished.connect(on_native_result)

func on_native_result(event: Dictionary) -> void:
	var serial := int(event.get("serial", 0))
	if serial <= highest_serial:
		return
	highest_serial = serial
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
	if fact.is_empty() or fact_serial <= used_fact or float(life.active_seconds) - fact_at > FACT_WINDOW or foreground_busy():
		return
	used_fact = fact_serial
	bubble.text = fact
	bubble.show()
	line_left = LINE_TIME
	if favo_available():
		if gesture_left <= 0.0:
			visual_rest = favo_visual.rotation.x
		gesture_left = GESTURE_TIME

func foreground_busy() -> bool:
	var invite = life.get_node_or_null("AcaciaInvites")
	if is_instance_valid(invite) and invite.open_now():
		return true
	var memory = life.get_node_or_null("MemoryBubblesP0")
	return is_instance_valid(memory) and is_instance_valid(memory.box)

func favo_available() -> bool:
	return favo.state == &"idle" and not favo.partnered and favo.activity.is_empty() and flat_distance(favo, acacia) <= FAVO_RADIUS

func flat_distance(a: Node3D, b: Node3D) -> float:
	var offset := a.global_position - b.global_position
	return Vector2(offset.x, offset.z).length()

func _input(event: InputEvent) -> void:
	if line_left <= 0.0:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("interact"):
		dismiss()

func _process(delta: float) -> void:
	if line_left <= 0.0:
		return
	line_left = maxf(0.0, line_left - delta)
	if line_left == 0.0 or foreground_busy() or flat_distance(acacia, lookout) > LOOKOUT_RADIUS:
		dismiss()
		return
	if gesture_left > 0.0:
		if not favo_available():
			end_gesture()
			return
		gesture_left = maxf(0.0, gesture_left - delta)
		var elapsed := GESTURE_TIME - gesture_left
		var dip := 0.0
		if elapsed < GESTURE_IN:
			dip = smoothstep(0.0, GESTURE_IN, elapsed)
		elif elapsed < GESTURE_IN + GESTURE_HOLD:
			dip = 1.0
		else:
			dip = 1.0 - smoothstep(GESTURE_IN + GESTURE_HOLD, GESTURE_TIME, elapsed)
		favo_visual.rotation.x = visual_rest + GESTURE_PITCH * dip

func end_gesture() -> void:
	if gesture_left > 0.0:
		favo_visual.rotation.x = visual_rest
	gesture_left = 0.0

func dismiss() -> void:
	line_left = 0.0
	bubble.hide()
	end_gesture()
