extends Camera3D

@export var initial_yaw: float = 0.55
@export_range(20.0, 78.0, 1.0) var initial_pitch_degrees: float = 47.0
@export var initial_view_ratio: float = 2.35

var focus := Vector3.ZERO
var yaw: float
var pitch: float
var island_radius: float


func _ready() -> void:
	island_radius = $"../Terrain".radius
	reset_view()


func reset_view() -> void:
	focus = Vector3.ZERO
	yaw = initial_yaw
	pitch = deg_to_rad(initial_pitch_degrees)
	size = island_radius * initial_view_ratio * _portrait_scale()
	_update_pose()


func orbit(relative: Vector2) -> void:
	yaw = wrapf(yaw - relative.x * 0.007, -PI, PI)
	pitch = clampf(pitch + relative.y * 0.006, deg_to_rad(20.0), deg_to_rad(78.0))
	_update_pose()


func pan(relative: Vector2) -> void:
	pan_from(relative, focus, size)


func pan_from(relative: Vector2, origin: Vector3, reference_size: float) -> void:
	var world_per_pixel: float = reference_size / maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var offset := (-relative.x * right + relative.y * forward / sin(pitch)) * world_per_pixel
	focus = (origin + offset).limit_length(island_radius * 0.62)
	_update_pose()


func zoom(factor: float) -> void:
	set_zoom_size(size * factor)


func set_zoom_size(target_size: float) -> void:
	size = clampf(target_size, island_radius * 0.72, island_radius * 3.4 * _portrait_scale())


func _portrait_scale() -> float:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	return maxf(1.0, viewport_size.y / maxf(viewport_size.x, 1.0))


func _update_pose() -> void:
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	position = focus + offset * island_radius * 3.2
	look_at(focus)
