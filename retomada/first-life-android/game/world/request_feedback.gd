extends Control

const BADGES := {
	"resting": Color("#554976"),
	"busy": Color("#375e78"),
	"waiting": Color("#715824"),
	"accepted": Color("#2d694d"),
	"distance": Color("#375d67"),
	"blocked": Color("#7a4b3d"),
	"disinterest": Color("#705364"),
}
const INK := Color("#fffae7")
const SIZE := Vector2(50.0, 40.0)

var form := ""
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
	if not form.is_empty():
		backdrop.bg_color = BADGES[form]
	place_badge()
	queue_redraw()

func place_badge() -> void:
	var camera := get_viewport().get_camera_3d()
	if form.is_empty() or not camera or not is_instance_valid(target):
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
			# A rolling ball with a faceted seam and two motion strokes.
			draw_circle(center + Vector2(6, 0), 9.0, INK, true, -1.0, true)
			draw_polyline([center + Vector2(7, -8), center + Vector2(3, 1),
					center + Vector2(12, 5)], backdrop.bg_color, 2.0, true)
			lines(center, [Vector2(-14, -4), Vector2(-6, -4)])
			lines(center, [Vector2(-16, 3), Vector2(-8, 3)])
		"waiting":
			lines(center, [Vector2(-8, -10), Vector2(8, -10), Vector2(-8, 10), Vector2(8, 10), Vector2(-8, -10)])
		"accepted":
			lines(center, [Vector2(-10, 0), Vector2(-3, 7), Vector2(11, -8)])
		"distance":
			# Two figures with an open space between them.
			for x in [-12, 12]:
				draw_circle(center + Vector2(x, -6), 3.5, INK, true, -1.0, true)
				draw_colored_polygon([center + Vector2(x, -1), center + Vector2(x - 5, 7),
						center + Vector2(x + 5, 7)], INK)
			for x in [-4, 0, 4]:
				draw_circle(center + Vector2(x, 4), 1.1, INK, true, -1.0, true)
		"blocked":
			# A barricade across the path.
			draw_rect(Rect2(center + Vector2(-13, -5), Vector2(26, 9)), INK)
			for x in [-8, 0, 8]:
				draw_line(center + Vector2(x - 3, 3), center + Vector2(x + 2, -4),
						backdrop.bg_color, 2.5, true)
			lines(center, [Vector2(-9, 4), Vector2(-9, 10)])
			lines(center, [Vector2(9, 4), Vector2(9, 10)])
		"disinterest":
			# A small open palm declining the offer.
			draw_colored_polygon([
				center + Vector2(-4, 10), center + Vector2(-10, 2), center + Vector2(-12, -2),
				center + Vector2(-9, -4), center + Vector2(-5, 0), center + Vector2(-6, -8),
				center + Vector2(-3, -9), center + Vector2(-1, -3), center + Vector2(-1, -11),
				center + Vector2(2, -11), center + Vector2(3, -4), center + Vector2(5, -9),
				center + Vector2(8, -8), center + Vector2(7, -2), center + Vector2(10, -5),
				center + Vector2(12, -3), center + Vector2(8, 7), center + Vector2(5, 10),
			], INK)

func lines(center: Vector2, points: PackedVector2Array) -> void:
	for i in range(1, points.size()):
		draw_line(center + points[i - 1], center + points[i], INK, 3.0, true)
