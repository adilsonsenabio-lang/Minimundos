extends Node
## Relógio apenas visual. A visita solo ao Mirante conserva seu ajuste de exposição.
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready():
			_apply()
@export var environment_path: NodePath = ^"../WorldEnvironment"
@export var sun_path: NodePath = ^"../Sun"
@export_range(60, 7200) var cycle_seconds := 1440.0
var hour := 9.0
var running := true
var _world: WorldEnvironment
var _sun: DirectionalLight3D
var _original_environment: Environment
var _environment: Environment
var _original_sun := {}
var _sky := ShaderMaterial.new()
var _backdrop := MeshInstance3D.new()
@onready var _mirante = get_node_or_null("../MiranteVivo")

const SETTINGS := {
	"shadow_enabled": true, "shadow_bias": 0.075, "shadow_normal_bias": 1.45,
	"shadow_blur": 1.6, "directional_shadow_max_distance": 46.0,
	"directional_shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL
}
const HOURS := [6.75, 9.0, 12.0, 17.0, 22.0]

func _ready() -> void:
	_world = get_node_or_null(environment_path)
	_sun = get_node_or_null(sun_path)
	if not _world or not _world.environment or not _sun:
		set_process(false)
		return
	_original_environment = _world.environment
	for key in SETTINGS.keys() + ["rotation", "light_color", "light_energy", "shadow_opacity"]:
		_original_sun[key] = _sun.get(key)
	_environment = _original_environment.duplicate()
	_sky.shader = preload("res://atmosphere/ceu.gdshader")
	_sky.render_priority = -127
	_backdrop.name = "CeuOrto"
	_backdrop.mesh = QuadMesh.new()
	_backdrop.mesh.size = Vector2(2,2)
	_backdrop.material_override = _sky
	_backdrop.extra_cull_margin = 120.0
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backdrop)
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_apply()

func _apply() -> void:
	if not _environment:
		return
	_backdrop.visible = enabled
	_world.environment = _environment if enabled else _original_environment
	var settings := SETTINGS if enabled else _original_sun
	for key in settings:
		_sun.set(key, settings[key])
	if enabled:
		_update_light()

func preview(at_hour: float) -> void:
	hour = fposmod(at_hour, 24.0)
	running = false
	if enabled:
		_update_light()

func _unhandled_key_input(event: InputEvent) -> void:
	if not enabled or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F6:
			preview(HOURS[HOURS.bsearch(hour + 0.001) % HOURS.size()])
		KEY_F7:
			running = not running
		_:
			return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not enabled:
		return
	if running:
		hour = fposmod(hour + delta * 24.0 / cycle_seconds, 24.0)
	_update_light()

func _update_light() -> void:
	var arc := (hour - 6.0) * TAU / 24.0
	var height := sin(arc)
	var daylight := smoothstep(-0.14, 0.25, height)
	var high := smoothstep(0.12, 0.96, height)
	var source := Vector3(-cos(arc), 0.24 + 1.10 * smoothstep(-0.24, 1.1, height), 0.44).normalized()
	_sun.look_at(_sun.global_position - source, Vector3.UP)
	_sun.light_color = Color("#b5ceff").lerp(Color("#ffbb88").lerp(Color("#fff4df"), high), daylight)
	if not _mirante or not _mirante.watching:
		_sun.light_energy = lerpf(0.095, 0.46 - 0.028 * high, daylight)
	_sun.shadow_opacity = lerpf(1.45, 0.84, daylight)
	_environment.ambient_light_color = Color("#afc8fa").lerp(Color("#f1e5ff").lerp(Color("#dfedff"), high), daylight)
	_environment.ambient_light_energy = lerpf(0.36, 0.37, daylight)
	_sky.set_shader_parameter("zenith", Color("#344578").lerp(Color("#aba7e1").lerp(Color("#63adf6"), high), daylight))
	_sky.set_shader_parameter("horizon", Color("#788aba").lerp(Color("#ffcc9c").lerp(Color("#d2f4ff"), high), daylight))
	var camera := get_viewport().get_camera_3d()
	if camera:
		var frame := get_viewport().get_visible_rect().size
		# A câmera ortogonal aponta para baixo. Comprimir o arco no céu do diorama.
		var lateral := source.dot(camera.global_basis.x)
		_sky.set_shader_parameter("disc", Vector4(0.5 + 0.425 * tanh(3.1 * lateral), 0.055 + 0.27 * pow(1.0 - source.y, 2.0), frame.aspect(), daylight))
