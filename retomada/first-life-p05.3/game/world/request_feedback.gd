extends Control

const BADGES := {
	"resting": Color("#554976"),
	"busy": Color("#375e78"),
	"waiting": Color("#715824"),
	"accepted": Color("#2d694d"),
}
const INK := Color("#fffae7")
const SIZE := Vector2(50.0, 40.0)

var form := "waiting"
var target: Node3D
var height := 0.6
var backdrop := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_corner_radius_all(13)
	backdrop.set_border_width_all(2)
	backdrop.border_color = INK
	backdrop.shadow_color = Color(0.11, 0.18, 0.16, 0.3)
	backdrop.shadow_size = 3
	hide()

func present(next_form: String, anchor: Node3D, offset: float) -> void:
	form = next_form
	target = anchor
	height = offset
	backdrop.bg_color = BADGES[form]
	place_badge()
	queue_redraw()

func place_badge() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or not is_instance_valid(target):
		hide()
		return
	var point := target.global_position + Vector3.UP * height
	var screen := camera.unproject_position(point)
	var bounds := get_viewport_rect()
	visible = not camera.is_position_behind(point) and bounds.has_point(screen)
	if visible:
		var max_position := (bounds.size - SIZE - Vector2(12, 12)).max(Vector2(12, 12))
		position = (screen - Vector2(SIZE.x / 2.0, SIZE.y + 9.0)).clamp(Vector2(12, 12), max_position)

func _draw() -> void:
	draw_style_box(backdrop, Rect2(Vector2.ZERO, SIZE))
	var center := SIZE / 2.0
	match form:
		"resting":
			draw_circle(center, 11.0, INK, true, -1.0, true)
			draw_circle(center + Vector2(5, -5), 9.0, backdrop.bg_color, true, -1.0, true)
		"busy":
			draw_arc(center, 10.0, 0.0, TAU, 32, INK, 2.5, true)
			draw_arc(center + Vector2(3, 0), 6.0, PI * 0.44, PI * 1.56, 16, INK, 2.0, true)
			draw_circle(center + Vector2(14, -8), 2.2, INK, true, -1.0, true)
		"waiting":
			lines(center, [Vector2(-8, -10), Vector2(8, -10), Vector2(-8, 10), Vector2(8, 10), Vector2(-8, -10)])
		"accepted":
			lines(center, [Vector2(-10, 0), Vector2(-3, 7), Vector2(11, -8)])

func lines(center: Vector2, points: PackedVector2Array) -> void:
	for i in range(1, points.size()):
		draw_line(center + points[i - 1], center + points[i], INK, 3.0, true)
