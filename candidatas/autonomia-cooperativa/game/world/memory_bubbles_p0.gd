extends CanvasLayer
## Isolated visual pilot. Observes native events; never writes back.
const RING := preload("res://pilot/ring/ring_pilot.glb")
const TINT := Color("#fff7df")
const DURATION := 4.4
const DELAY := 0.75
var life: Node
var box: Control
var displayed: Control
var anchor: Node3D
var lift := 0.0
var due := 0.0
var previous_ball := 0
var rest_refusal := 0
var previous_ring := 0
var last_serial := 0
var last_memory: Dictionary = {}

func _ready() -> void:
	life = get_parent()
	if not OS.has_environment("MM_MEMORY_BUBBLES_P0") or OS.get_environment("MM_MEMORY_BUBBLES_P0") != "1" or not life.isolated_profile():
		set_process(false)
		return
	layer = 35
	life.request_decided.connect(_decision)
	life.interaction_finished.connect(_terminal)

func _decision(event: Dictionary) -> void:
	if event.get("id") == "ball" and event.get("actor") == &"princess" and event.get("requested_actor") == "princess" and event.get("decision") == "refused" and event.get("cause") == "resting":
		rest_refusal = int(event.get("request_id", 0))

func _terminal(event: Dictionary) -> void:
	var serial := int(event.get("serial", 0))
	if serial <= last_serial:
		return
	last_serial = serial
	if event.get("outcome") != "completed":
		return
	if event.get("actor") == &"princess" and event.get("id") == "ball" and event.get("origin") == "player":
		var request := int(event.get("request_id", 0))
		if request <= 0:
			return
		if previous_ball > 0 and previous_ball < serial:
			_show(life.actors[0], 1.59, false, previous_ball, serial)
			previous_ball = 0
		if rest_refusal > 0 and rest_refusal < request:
			previous_ball = serial
			rest_refusal = 0
	elif event.get("actor") == &"pet" and event.get("id") == "ring":
		if previous_ring > 0 and previous_ring < serial and event.get("origin") == "player":
			_show(life.actors[1], 0.87, true, previous_ring, serial)
		previous_ring = serial

static func _plate(color: Color, radius: int, shade: bool) -> Panel:
	var result := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	if shade:
		style.shadow_size = 4
		style.shadow_color = Color(0.08, 0.16, 0.15, 0.28)
	result.add_theme_stylebox_override("panel", style)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

func _show(actor: Node3D, height: float, thought: bool, prior: int, current: int) -> void:
	if is_instance_valid(box):
		box.hide()
		box.queue_free()
	last_memory = {"character": String(actor.actor_id), "kind": "thought" if thought else "speech", "prior": prior, "current": current}
	anchor = actor
	lift = height
	due = Time.get_ticks_msec() / 1000.0 + DELAY
	box = Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size = Vector2(126, 78) if thought else Vector2(250, 74)
	var panel := _plate(TINT, 30 if thought else 16, true)
	panel.size = box.size - Vector2(0, 14)
	if thought:
		for i in 2:
			var bead := _plate(TINT, 9, false)
			bead.size = Vector2.ONE * (12 - 4 * i)
			bead.position = Vector2(58 - 4 * i, 60 + 11 * i)
			box.add_child(bead)
	else:
		var tail := _plate(TINT, 2, false)
		tail.size = Vector2(14, 14)
		tail.position = Vector2(125, 54)
		tail.rotation = PI / 4.0
		box.add_child(tail)
	box.add_child(panel)
	if thought:
		var port := SubViewport.new()
		port.size = Vector2i(240, 110)
		port.own_world_3d = true
		port.transparent_bg = true
		port.render_target_update_mode = SubViewport.UPDATE_ONCE
		box.add_child(port)
		port.add_child(RING.instantiate())
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 0.94
		port.add_child(camera)
		camera.position = Vector3(0.3, 1.0, 0.85)
		camera.look_at_from_position(camera.position, Vector3(0.0, 0.02, 0.0))
		camera.make_current()
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-54, -30, 0)
		port.add_child(light)
		var icon := TextureRect.new()
		icon.texture = port.get_texture()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(10, 6)
		icon.size = Vector2(106, 52)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon)
		displayed = icon
	else:
		var label := Label.new()
		label.text = "Da outra vez, descansei\nantes de brincar de bola."
		label.position = Vector2(10, 4)
		label.size = panel.size - Vector2(20, 8)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", Color("#283649"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(label)
		displayed = label
	box.hide()
	add_child(box)

func _process(_delta: float) -> void:
	if not is_instance_valid(box):
		return
	var elapsed := Time.get_ticks_msec() / 1000.0 - due
	if elapsed >= DURATION or not is_instance_valid(anchor):
		box.queue_free()
		box = null
		return
	var camera := get_viewport().get_camera_3d()
	var point := anchor.global_position + Vector3.UP * lift
	if elapsed < 0.0 or not camera or camera.is_position_behind(point):
		box.hide()
		return
	var bounds := get_viewport().get_visible_rect().size
	var screen := camera.unproject_position(point)
	var at := screen - Vector2(box.size.x * 0.5, box.size.y + 8.0)
	var min_at := Vector2(12, 12)
	var max_at := bounds - box.size - min_at
	# Avoid drawing misleading detached bubbles at the edge of the screen.
	box.visible = at.x >= min_at.x and at.y >= min_at.y and at.x <= max_at.x and at.y <= max_at.y
	if box.visible:
		box.position = at
		box.modulate.a = minf(clampf(elapsed / 0.2, 0.0, 1.0), clampf((DURATION - elapsed) / 0.4, 0.0, 1.0))
