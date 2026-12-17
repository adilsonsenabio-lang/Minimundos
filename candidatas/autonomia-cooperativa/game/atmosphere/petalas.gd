@tool
extends MultiMeshInstance3D
## Attach to an identity-transform Node3D at the base of the blossom tree.
## Only visuals: one MultiMesh, no bodies, signals, or gameplay dependencies.
const LIMITE: int = 24
const PALETA = [Color("#e69db3"), Color("#ffd2dd"), Color("#f3adc0"), Color("#f7bacd")]
@export var ativo: bool = true
@export_range(0.0, 1.0, 0.05) var intensidade: float = 0.68
@export_range(0.1, 1.4, 0.05) var velocidade: float = 0.52
@export_range(1.0, 8.0, 0.1) var duracao: float = 4.8
@export var vento := Vector2(0.21, 0.03)
@export_range(0, 24) var quantidade_maxima: int = 20
@export var semente: int = 7089
@export var copa_centro := Vector3(0.0, 3.16, 0.12)
@export_range(0.1, 3.0, 0.05) var copa_raio: float = 1.5
@export var altura_minima: float = 0.35
## Avoid moving particles in Edit mode; run the scene to preview.
var _tempo: float = 0.0
var _ticks: Array[Vector4] = []
var _misc: Array[Vector4] = []
const GROUP := 16
const FLIGHT := 8.0
const STAY := 65.0
const FADE := 2.0
var elapsed := -1.0
var source: Vector3
var landing: Vector3
var gust: Node3D
var settled := false
const Trail := preload("res://atmosphere/petal_trail.gd")
var trail := Trail.new()

func marks_open() -> bool:
 return landed() and trail.accepts(FLIGHT + STAY - elapsed)

func active() -> bool:
 return elapsed >= 0.0

func landed() -> bool:
 return elapsed >= FLIGHT and elapsed < FLIGHT + STAY

func launch(bed: Vector3, pool: Vector3, wind_node: Node3D) -> bool:
 if active() or not ativo or not wind_node.ativo:
  return false
 source = to_local(bed + Vector3.UP * 0.44)
 # Water in puddle.glb reaches 0.18 m above the model origin.
 landing = to_local(pool + Vector3.UP * 0.206)
 gust = wind_node
 var flow := landing - source
 gust.stream_direction = Vector2(flow.x, flow.z).normalized()
 settled = false
 trail = Trail.new()
 elapsed = 0.0
 return true

func progress(i: int) -> float:
 var delay := 0.32 + 1.85 * float(i) / (GROUP - 1)
 return clampf((elapsed - delay) / (FLIGHT - 2.17), 0.0, 1.0)

func stream_point(i: int) -> Vector3:
 var t := progress(i)
 var seed_angle := i * 2.399963
 var radius := sqrt((i + 0.5) / GROUP)
 var end := landing + Vector3(0.74 * cos(seed_angle), 0.0, 0.49 * sin(seed_angle)) * radius
 if landed() and trail.pending():
  return landing + trail.sample(i, end - landing, elapsed)
 var start := source + Vector3(cos(seed_angle), 0.0, sin(seed_angle)) * radius * 0.32
 var arc := sin(PI * t)
 var ripple := TAU * (1.45 * t + _ticks[i].x)
 var p := start.lerp(end, smoothstep(0.0, 1.0, t))
 p.x += arc * (1.18 * sin(TAU * t) + 0.37 * cos(ripple))
 p.y += arc * (1.85 + 0.42 * sin(ripple) + 0.24 * cos(TAU * t))
 p.z += arc * 0.26 * sin(ripple)
 return p

func stream_sample(i: int) -> Transform3D:
 var t := progress(i)
 var angle := i * 2.399963 + t * TAU * 1.5
 var flutter := sin(PI * t)
 var size := lerpf(0.178, 0.234, _misc[i].z) * smoothstep(0.0, 0.05, t)
 size *= 1.0 - smoothstep(FLIGHT + STAY, FLIGHT + STAY + FADE, elapsed)
 var pitch := -PI * 0.5 + flutter * (1.05 + 0.86 * sin(angle * 3.0))
 var rotation := Basis.from_euler(Vector3(pitch, angle, flutter * cos(angle)))
 return Transform3D(rotation.scaled(Vector3.ONE * maxf(0.0001, size)), stream_point(i))

func _ready() -> void:
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 multimesh=MultiMesh.new()
 multimesh.transform_format=MultiMesh.TRANSFORM_3D
 multimesh.use_colors=true
 multimesh.mesh=modelo()
 multimesh.instance_count=LIMITE
 multimesh.custom_aabb=AABB(Vector3(-11.0,-2.0,-11.0),Vector3(22.0,12.0,22.0))
 var rng=RandomNumberGenerator.new()
 rng.seed=semente
 for i in range(LIMITE):
  _ticks.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
  _misc.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
  multimesh.set_instance_color(i, PALETA[i%PALETA.size()])
 aplicar(0.0)
 set_process(not Engine.is_editor_hint())

func modelo() -> ArrayMesh:
 var s=SurfaceTool.new()
 s.begin(Mesh.PRIMITIVE_TRIANGLES)
 var borda=[Vector3(0.0,-0.63,0),Vector3(-0.49,0.03,-0.06),Vector3(-0.4,0.51,0),Vector3(0.08,0.70,0.035),Vector3(0.46,0.35,-0.04),Vector3(0.42,-0.09,-0.045)]
 for i in range(borda.size()):
  var luz=lerpf(0.80,1.0,float(i%3)/2.0)
  s.set_color(Color(luz,luz,luz))
  s.add_vertex(Vector3(-0.03,0.12,0.16))
  s.add_vertex(borda[i])
  s.add_vertex(borda[(i+1)%borda.size()])
 s.generate_normals()
 var m=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true
 m.vertex_color_is_srgb=true
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 m.roughness=0.88
 var mesh=s.commit()
 mesh.surface_set_material(0,m)
 return mesh

func quantidade() -> int:
 if not ativo: return 0
 return roundi(clampf(intensidade,0.0,1.0)*clampi(quantidade_maxima,0,LIMITE))

func amostra(i: int, tempo: float) -> Transform3D:
 var a=_ticks[i]
 var b=_misc[i]
 var ciclo=(clampf(duracao,1.0,8.0))*(0.76+0.47*a.x)
 var t=fposmod(tempo/ciclo+float(i)*0.61803398875+a.y*0.07,1.0)
 var idade=t*ciclo
 var ang=TAU*(a.z+0.16*b.z)
 var raio=copa_raio*(0.54+0.42*a.w)
 var inicio=copa_centro+Vector3(cos(ang)*raio,lerpf(-0.38,0.31,b.y),sin(ang)*raio)
 var deriva=vento.limit_length(0.9)*idade*(0.50+0.85*b.x)
 var ondulacao=(sin(idade*(1.5+1.0*a.z)+b.w*TAU)-sin(b.w*TAU))*0.21
 var y=inicio.y-(idade*0.68+idade*idade*0.13)*clampf(velocidade,0.1,1.4)*(0.78+0.42*a.z)
 var p=Vector3(inicio.x+deriva.x+ondulacao,maxf(altura_minima,y),inicio.z+deriva.y-0.69*ondulacao)
 var envelope=smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.78,1.0,t))*smoothstep(altura_minima,altura_minima+0.34,y)
 var tam=lerpf(0.068,0.133,b.z)*maxf(0.001,envelope)
 var giro=Vector3(0.9*sin(idade*1.8+a.w*TAU),ang+idade*(0.75+1.4*b.z),0.56*cos(idade*2.1+b.y*TAU))
 return Transform3D(Basis.from_euler(giro).scaled(Vector3.ONE*tam),p)

func aplicar(tempo: float) -> void:
 var n=quantidade()
 if active() and ativo:
  # Keep the same 24 slots, fading borrowed canopy slots out and back in.
  var first := LIMITE - GROUP
  var tree_scale := 1.0 - smoothstep(0.0, 0.30, elapsed) + smoothstep(FLIGHT + STAY + FADE, FLIGHT + STAY + FADE + 0.3, elapsed)
  multimesh.visible_instance_count=LIMITE
  # Update once more after cancellation or completion to restore the pool.
  var still := landed() and not trail.pending()
  for i in (first if settled and still else LIMITE):
   if i < first and i < n:
    multimesh.set_instance_transform(i,amostra(i,tempo))
   elif i >= first and tree_scale <= 0.0:
    multimesh.set_instance_transform(i,stream_sample(i-first))
   else:
    var tr := amostra(i,tempo)
    tr.basis = tr.basis.scaled(Vector3.ONE * (tree_scale if i < n else 0.0001))
    multimesh.set_instance_transform(i,tr)
  settled = still
  return
 multimesh.visible_instance_count=n
 for i in range(n):
  multimesh.set_instance_transform(i,amostra(i,tempo))

func _process(delta: float) -> void:
 _tempo+=delta
 if active():
  elapsed += delta
  trail.advance(elapsed, FLIGHT + STAY - elapsed)
  gust.stream_strength = smoothstep(0.0, 0.5, elapsed) * (1.0 - smoothstep(FLIGHT - 2.0, FLIGHT, elapsed))
  if elapsed >= FLIGHT + STAY + FADE + 0.3 or not ativo:
   gust.stream_strength = 0.0
   elapsed = -1.0
 aplicar(_tempo)
