extends CanvasLayer

# Debug overlay, off by default. Reads the engine FPS counter but does not
# change frame limits, rendering, time scale, or input in the world.
var badge: PanelContainer
var readout: Label
var countdown := 0.0

func _ready() -> void:
	layer = 42
	badge = PanelContainer.new()
	badge.name = "FPSBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -126
	badge.offset_right = -12
	badge.offset_top = -79
	badge.offset_bottom = -48
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07,0.145,0.11,0.91)
	style.border_color = Color(0.76,0.86,0.72,0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	badge.add_theme_stylebox_override("panel",style)
	readout = Label.new()
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	readout.add_theme_font_size_override("font_size",14)
	readout.add_theme_color_override("font_color",Color("#f2ffe9"))
	badge.add_child(readout)
	badge.hide()
	set_process(false)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		badge.visible = not badge.visible
		set_process(badge.visible)
		countdown = 0.0
		if badge.visible:
			refresh()
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	countdown -= dt
	if countdown <= 0.0:
		refresh()

func refresh() -> void:
	countdown = 0.35
	var fps := Engine.get_frames_per_second()
	readout.text = "FPS: %d  ·  F8" % fps
