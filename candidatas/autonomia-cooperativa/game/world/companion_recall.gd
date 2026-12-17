extends CanvasLayer
## This layer only reads island state. It never reserves an actor or a camera.
const Memory := preload("res://world/companion_memory.gd")
const Bubbles := preload("res://world/memory_bubbles_p0.gd")
const LINES := ["Você me devolveu a bola!", "A bola que você passou\nvoltou pra mim!"]
const DURATION := 3.4
const MIN_VISIBLE := 1.25
const COOLDOWN := 45.0
const SPACING := 10.0

@onready var life = get_parent()
@onready var memory: Memory = life.memories
@onready var mirante = life.get_node("../MiranteVivo")
var box: Control
var current := {}
var started := 0.0
var next_at := 0.0
var personal := {}
var last_actor := ""
var shown := 0
var source_state: StringName
var source_activity: String

func dismiss() -> void:
	if box == null:
		return
	if current.actor == "princess":
		life.targets.princess.pose.recall = 0.0
	box.hide()
	box.queue_free()
	box = null
	current = {}

func _input(event: InputEvent) -> void:
	if box and current.actor == "princess" and (event.is_action_pressed("cancel") or event.is_action_pressed("camera_reset") or (event is InputEventMouseButton and event.pressed) or event is InputEventScreenTouch):
		dismiss()

func _ready() -> void:
	layer = 35

func quiet() -> bool:
	return life.message_time <= 0.0 and not life.emotion_diagnostic.visible \
			and not mirante.watching and not mirante.foreground_busy() and life.player_requests.is_empty() \
			and (box != null or not life.discoveries.busy()) \
			and not mirante.bubble.visible and mirante.gesture_left <= 0.0

func placement(key: String) -> Rect2:
	var actor = life.targets[key]
	if not actor.available() or actor.partnered or actor.exploring or not actor.is_on_floor() \
			or actor.state not in [&"idle", &"walk"] or not life.hints.seen(key):
		return Rect2()
	var camera := get_viewport().get_camera_3d()
	var point: Vector3 = actor.global_position + Vector3.UP * actor.body.height
	var size := Vector2(230, 76) if key == "princess" else Vector2(138, 92)
	var rect := Rect2(camera.unproject_position(point) - Vector2(size.x / 2.0, size.y + (13.0 if key == "princess" else 34.0)), size)
	if not get_viewport().get_visible_rect().grow(-10.0).encloses(rect) \
			or rect.intersects(life.hints.reset.get_global_rect()):
		return Rect2()
	return rect

func _physics_process(_delta: float) -> void:
	var now: float = life.active_seconds
	if box:
		var rect := placement(current.actor)
		var actor = life.targets[current.actor]
		var changed: bool = current.actor == "princess" and (actor.state != source_state or actor.activity != source_activity)
		if changed and not current.recalled:
			next_at = now + 1.5
		if changed or now >= started + DURATION or not quiet() or not rect.has_area():
			dismiss()
		else:
			if current.actor == "princess":
				var t := now - started
				actor.pose.recall = smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(1.35, 1.9, t))
			# An invitation or a camera turn can preempt a fleeting glimpse.
			if not current.recalled and now >= started + MIN_VISIBLE:
				memory.mark_recalled(current)
				personal[current.actor] = started + COOLDOWN
				shown += 1
			box.position = rect.position
			box.modulate.a = clampf((started + DURATION - now) / 0.35, 0.0, 1.0)
		return
	if now < next_at or not quiet():
		return
	next_at = now + 0.2
	var order := ["pet", "princess"] if last_actor == "princess" else ["princess", "pet"]
	for key: String in order:
		if now < personal.get(key, 0.0):
			continue
		var entry := memory.candidate(key, now)
		if entry.is_empty():
			continue
		var rect := placement(key)
		if not rect.has_area():
			continue
		display(entry, rect)
		last_actor = key
		started = now
		next_at = now + SPACING
		return

func display(entry: Dictionary, rect: Rect2) -> void:
	source_state = life.targets[entry.actor].state
	source_activity = life.targets[entry.actor].activity
	current = entry
	box = make_bubble(rect, entry.actor == "pet", LINES[memory.next_line],
			Memory.location(entry.region, int(entry.cell)))

# Wishes and recollections share only drawing. Only display() owns recall state.
func make_bubble(rect: Rect2, thought: bool, text: String, point: Vector3, span := 10.5) -> Control:
	var bubble := Control.new()
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.position = rect.position
	bubble.size = rect.size
	add_child(bubble)
	var plate := Bubbles._plate(Bubbles.TINT, 20 if thought else 16, true)
	plate.size = rect.size - Vector2(0, 18)
	bubble.add_child(plate)
	if thought:
		for i in 2:
			var bead := Bubbles._plate(Bubbles.TINT, 8, false)
			bead.size = Vector2.ONE * (12 - 5 * i)
			bead.position = Vector2(61 + 6 * i, 71 + 12 * i)
			bubble.add_child(bead)
		landscape(plate, point, span)
	else:
		var tail := Bubbles._plate(Bubbles.TINT, 2, false)
		tail.size = Vector2(16, 16)
		tail.position = Vector2(rect.size.x / 2.0, plate.size.y - 12)
		tail.rotation = PI / 4.0
		bubble.add_child(tail)
		var line := Label.new()
		line.name = "Detail"
		line.text = text
		line.size = plate.size
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_theme_font_size_override("font_size", 17)
		line.add_theme_color_override("font_color", Color("#283649"))
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bubble.add_child(line)
	return bubble

func landscape(plate: Panel, point: Vector3, span: float) -> void:
	# A single view of the actual destination.
	var port := SubViewport.new()
	port.name = "Landscape"
	port.size = Vector2i(236, 120)
	port.gui_disable_input = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	plate.get_parent().add_child(port)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = span
	port.add_child(camera)
	camera.look_at_from_position(point + Vector3(0.4, 1.0, 0.6) * 6.0 if span < 10.5 \
			else point + point.normalized() * 10.0 + Vector3.UP * 6.0, point)
	camera.make_current()
	var icon := TextureRect.new()
	icon.texture = port.get_texture()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.position = Vector2(10, 7)
	icon.size = Vector2(118, 60)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(icon)
