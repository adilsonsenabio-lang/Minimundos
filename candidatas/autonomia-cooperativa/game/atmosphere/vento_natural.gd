extends Node3D
## Reutiliza apenas as superfícies de folhas reconhecidas de garden_bank.glb.
const SHADER=preload("res://atmosphere/vento_natural.gdshader")
const TOPOS={4:0.610,5:0.527}
const CONTAGENS=[180,180,180,540,216,144]
const RAIZ=0.073
@export var ativo: bool = true
@export_range(0.0,1.0,0.05) var intensidade:float=0.55
@export var direcao:=Vector2(1.0,0.35)
@export_range(0.05,2.0,0.05) var frequencia:float=0.71
@export_range(0.0,1.0,0.05) var rajadas:float=0.35
@export var alvos:Array[NodePath]=[]
var materials: Array[ShaderMaterial] = []
var bodies: Array[CharacterBody3D] = []
var trail := PackedVector4Array()
var sample_age := 0.0
const STEP := 0.24
const HISTORY := 5
var tempo:float=0.0
var rejeitados:int=0
var stream_direction := Vector2.ZERO
var stream_strength := 0.0

func _ready() -> void:
 var foliage: MeshInstance3D
 var core: ArrayMesh
 for caminho in alvos:
  var container=get_node_or_null(caminho)
  if not container:
   rejeitados+=1
   continue
  if not String(container.scene_file_path).ends_with("/garden_bank.glb"):
   rejeitados+=1
   continue
  var candidatos=container.find_children("*","MeshInstance3D",true,false)
  if container is MeshInstance3D: candidatos.push_front(container)
  if candidatos.size()!=1 or not aceita(candidatos[0]):
   rejeitados+=1
   continue
  var m=candidatos[0] as MeshInstance3D
  if not core:
   core = ArrayMesh.new()
   for i in 4:
    core.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,m.mesh.surface_get_arrays(i))
    core.surface_set_material(i,m.get_active_material(i))
   foliage = MeshInstance3D.new()
   foliage.mesh = leaf_mesh(m)
   foliage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
   foliage.extra_cull_margin = 0.5
  m.mesh = core
  m.add_child(foliage.duplicate())
 if not foliage: return
 add_meadow(foliage.mesh)
 foliage.free()
 trail.resize(2 * HISTORY)
 for path in ["../../MiniLife/Acacia","../../MiniLife/Favo"]:
  var actor := get_node_or_null(path) as CharacterBody3D
  if actor: bodies.append(actor)
 aplicar(0.0)

# As duas superfícies de garden_bank têm 24 vértices por folha de dupla face.
# Cada folha ganha uma âncora e sua altura própria, inclusive as menores.
func leaf_mesh(source: MeshInstance3D) -> ArrayMesh:
 var mesh := ArrayMesh.new()
 for i in TOPOS:
  var arrays := source.mesh.surface_get_arrays(i)
  var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
  var roots := PackedVector2Array()
  var heights := PackedVector2Array()
  for start in range(0,points.size(),24):
   var anchor := points[start]
   var tip := anchor.y
   for j in range(start,start+24):
    tip = maxf(tip,points[j].y)
   for j in 24:
    roots.append(Vector2(anchor.x,anchor.z))
    heights.append(Vector2(tip,0))
  arrays[Mesh.ARRAY_TEX_UV] = roots
  arrays[Mesh.ARRAY_TEX_UV2] = heights
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  var base := source.get_active_material(i) as StandardMaterial3D
  var sm := ShaderMaterial.new()
  sm.shader = SHADER
  sm.set_shader_parameter("cor_original",Color("#b5d45c") if i==4 else Color("#89b450"))
  sm.set_shader_parameter("rugosidade",base.roughness)
  sm.set_shader_parameter("topo",TOPOS[i])
  mesh.surface_set_material(materials.size(),sm)
  materials.append(sm)
 return mesh

func add_meadow(mesh: ArrayMesh) -> void:
 # Pequenas ilhas de folhas no trecho plano. Manter o centro e as marcas livres.
 var patches := [
  Vector3(1.14,-2.16,0.87), Vector3(1.84,-2.36,0.65), Vector3(0.55,-2.04,0.65),
  Vector3(0.06,-2.37,0.48), Vector3(2.2,-2.01,0.46), Vector3(1.05,-1.80,0.54), Vector3(1.49,-2.14,0.82), Vector3(0.88,-2.12,0.70),
  Vector3(4.63,-1.32,0.93), Vector3(5.26,-1.13,0.64), Vector3(5.72,-0.93,0.46),
  Vector3(4.28,2.94,0.65), Vector3(4.76,3.35,0.86), Vector3(4.48,3.69,0.49),
  Vector3(-3.27,-4.19,0.86), Vector3(-2.59,-4.65,0.58), Vector3(-3.41,-3.95,0.52),
  Vector3(-4.91,1.07,0.76), Vector3(-5.20,1.42,0.57), Vector3(-4.56,1.21,0.49),
  Vector3(-2.18,4.25,0.65), Vector3(-2.48,4.69,0.52), Vector3(-1.64,4.11,0.42),
  Vector3(2.68,-4.77,0.79), Vector3(3.2,-4.56,0.61), Vector3(-0.6,-5.74,0.81),
  Vector3(-1.18,-5.41,0.55), Vector3(1.96,5.47,0.68), Vector3(2.5,5.11,0.48)]
 var batch := MultiMesh.new()
 batch.transform_format = MultiMesh.TRANSFORM_3D
 batch.mesh = mesh
 batch.instance_count = patches.size()
 for i in patches.size():
  var p: Vector3 = patches[i]
  var basis := Basis(Vector3.UP,i*2.4).scaled(Vector3(p.z*0.84,p.z*0.96,p.z*0.84))
  batch.set_instance_transform(i,Transform3D(basis,Vector3(p.x,0,p.y)-basis*Vector3(0,0,0.34)))
 var grass := MultiMeshInstance3D.new()
 grass.multimesh = batch
 grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
 grass.extra_cull_margin = 0.5
 add_child(grass)

func contacts(dt: float) -> void:
 sample_age += dt
 var record := sample_age >= STEP
 if record: sample_age = fmod(sample_age,STEP)
 for i in bodies.size():
  var actor := bodies[i]
  var shape := actor.get_node("CollisionShape3D") as CollisionShape3D
  var p := actor.global_position
  var index := i * HISTORY
  if record:
   for j in range(HISTORY-1,0,-1):
    trail[index+j] = trail[index+j-1]
  trail[index] = Vector4(p.x,p.y,p.z,shape.shape.radius if actor.is_visible_in_tree() and not shape.disabled else 0.0)

func aceita(n:Node)->bool:
 if not n is MeshInstance3D or not n.mesh is ArrayMesh or n.material_override:
  return false
 if n.mesh.get_surface_count()!=CONTAGENS.size():
  return false
 for i in range(CONTAGENS.size()):
  if n.mesh.surface_get_array_len(i)!=CONTAGENS[i]: return false
 for i in TOPOS:
  var mat=n.get_active_material(i)
  if not mat is StandardMaterial3D or mat.albedo_texture or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
   return false
 return true

func aplicar(t:float)->void:
 var liga=ativo and intensidade>0.0 and direcao.length()>0.0001
 for material in materials:
  if not liga:
   material.set_shader_parameter("intensidade",0.0)
  else:
   material.set_shader_parameter("trail",trail)
   material.set_shader_parameter("age",sample_age/STEP)
   material.set_shader_parameter("intensidade",lerpf(clampf(intensidade,0.0,1.0),1.0,stream_strength))
   material.set_shader_parameter("direcao",direcao.lerp(stream_direction,stream_strength))
   material.set_shader_parameter("frequencia",clampf(frequencia,0.05,2.0))
   material.set_shader_parameter("rajada",lerpf(clampf(rajadas,0.0,1.0),1.0,stream_strength))
   material.set_shader_parameter("relogio",t)


func _process(dt:float)->void:
 contacts(dt)
 tempo+=dt
 aplicar(tempo)

## Equação de referência para prévia externa/testes. O jogo só roda o shader.
func amostra(p:Vector3,tr:Transform3D,s:int,t:float) -> Vector3:
 var wp=tr*p
 if not ativo or intensidade<=0.0 or direcao.length()<=0.0001 or not TOPOS.has(s):
  return wp
 var a=tr.origin
 var fase=Vector2(wp.x,wp.z).dot(Vector2(.67,.93))
 var onda=t*TAU*clampf(frequencia,.05,2.)+fase
 var pulso=smoothstep(.12,.96,sin(t*1.23+Vector2(a.x,a.z).dot(Vector2(.39,-.31))))
 var u=direcao.normalized()
 var v=Vector2(-u.y,u.x)
 var d=u*(.108*(.18+.50*sin(onda)+.21*sin(.59*onda-.70)+clampf(rajadas,0.,1.)*pulso))+v*(.028*sin(.83*onda+fase*.42))
 var h=clampf((p.y-RAIZ)/(float(TOPOS[s])-RAIZ),0.,1.)
 return wp+Vector3(d.x,0.,d.y)*(h*h*clampf(intensidade,0.,1.))
