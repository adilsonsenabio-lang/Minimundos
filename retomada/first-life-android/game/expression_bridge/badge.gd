extends "res://world/request_feedback.gd"
## Reusa painel, posicionamento de referência e símbolo original da mão.
func _ready() -> void:
	super()
	z_index = 6

func show_reaction(kind: String, anchor: Node3D, offset: float) -> void:
	target = anchor
	height = offset
	form = "disinterest"
	backdrop.bg_color = BADGES[form]
	match kind:
		"interest":
			form = "spark_interest"
			backdrop.bg_color = Color("#285a63")
		"completed":
			form = "heart_complete"
			backdrop.bg_color = Color("#82464f")
	hide()
	queue_redraw()

func place_badge() -> void:
	super()
	if not visible: return
	var camera := get_viewport().get_camera_3d()
	var point := target.global_position + Vector3.UP * height
	var screen := camera.unproject_position(point)
	if screen.y < 94.0 or screen.y > get_viewport_rect().size.y - 108.0:
		hide()
		return
	# Um único raio por atualização ativa; nunca altera a cena/atores.
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point)
	if target is CollisionObject3D:
		query.exclude = [target.get_rid()]
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		hide()

func _draw() -> void:
	if form == "disinterest":
		super()
		return
	if form not in ["spark_interest", "heart_complete"]: return
	draw_style_box(backdrop, Rect2(Vector2.ZERO, SIZE))
	var c := SIZE / 2.0
	if form == "spark_interest":
		draw_colored_polygon(PackedVector2Array([c+Vector2(0,-12),c+Vector2(3,-4),c+Vector2(12,0),c+Vector2(3,4),c+Vector2(0,12),c+Vector2(-3,4),c+Vector2(-12,0),c+Vector2(-3,-4)]), INK)
		draw_circle(c+Vector2(13,-9), 2.0, INK, true, -1.0, true)
	else:
		draw_colored_polygon(PackedVector2Array([c+Vector2(-13,-4),c+Vector2(-10,-9),c+Vector2(-5,-11),c+Vector2(0,-7),c+Vector2(5,-11),c+Vector2(10,-9),c+Vector2(13,-4),c+Vector2(10,2),c+Vector2(0,11),c+Vector2(-10,2)]), INK)
