extends Node
## First Life · P2. Toggle off to restore the exact original environment and sun.
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready():
			_apply()
@export var environment_path: NodePath = ^"../WorldEnvironment"
@export var sun_path: NodePath = ^"../Sun"

const SKY := Color(0.75, 0.86, 0.91)
const FILL := Color(0.93, 0.95, 1.0)
const FILL_ENERGY := 0.42
const SUN_COLOR := Color(1.0, 0.96, 0.89)
const SUN_ENERGY := 0.65
const SUN_ANGLES := Vector3(-34.0, -58.0, 0.0)
const SHADOW_OPACITY := 0.80

var _world: WorldEnvironment
var _sun: DirectionalLight3D
var _original_environment: Environment
var _experimental_environment: Environment
var _original_sun: Array

func _ready() -> void:
	_world = get_node_or_null(environment_path) as WorldEnvironment
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	if _world == null or _sun == null or _world.environment == null:
		push_warning("First Life daylight needs a WorldEnvironment and a DirectionalLight3D.")
		return
	_original_environment = _world.environment
	_original_sun = [_sun.rotation_degrees, _sun.light_color, _sun.light_energy, _sun.shadow_opacity]
	_experimental_environment = _original_environment.duplicate() as Environment
	_experimental_environment.background_color = SKY
	_experimental_environment.ambient_light_color = FILL
	_experimental_environment.ambient_light_energy = FILL_ENERGY
	_apply()

func _apply() -> void:
	if _experimental_environment == null:
		return
	_world.environment = _experimental_environment if enabled else _original_environment
	_sun.rotation_degrees = SUN_ANGLES if enabled else _original_sun[0]
	_sun.light_color = SUN_COLOR if enabled else _original_sun[1]
	_sun.light_energy = SUN_ENERGY if enabled else _original_sun[2]
	_sun.shadow_opacity = SHADOW_OPACITY if enabled else _original_sun[3]
