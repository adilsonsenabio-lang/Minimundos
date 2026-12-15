extends Node3D
## Versão P1: superfícies de folhas comprovadas em garden_bank.glb.
## Não instala em malhas não reconhecidas. Desligar repõe o material importado.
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
var bindings:Array[Dictionary]=[]
var tempo:float=0.0
var rejeitados:int=0
var _ligado:bool=false

func _ready() -> void:
 var cache:Dictionary={}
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
  for i in TOPOS:
   var base=m.get_active_material(i) as StandardMaterial3D
   var key=[i,base.albedo_color,base.roughness]
   if not cache.has(key):
    var sm=ShaderMaterial.new()
    sm.shader=SHADER
    sm.set_shader_parameter("cor_original",base.albedo_color)
    sm.set_shader_parameter("rugosidade",base.roughness)
    sm.set_shader_parameter("topo",TOPOS[i])
    cache[key]=sm
   bindings.append({"m":m,"i":i,"old":m.get_surface_override_material(i),"wind":cache[key]})
 aplicar(0.0)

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
 var atualizados={}
 for b in bindings:
  if liga!=_ligado:
   b.m.set_surface_override_material(b.i,b.wind if liga else b.old)
  if liga and not atualizados.has(b.wind):
   b.wind.set_shader_parameter("intensidade",clampf(intensidade,0.0,1.0))
   b.wind.set_shader_parameter("direcao",direcao)
   b.wind.set_shader_parameter("frequencia",clampf(frequencia,0.05,2.0))
   b.wind.set_shader_parameter("rajada",clampf(rajadas,0.0,1.0))
   b.wind.set_shader_parameter("relogio",t)
   atualizados[b.wind]=true
 _ligado=liga

func _process(dt:float)->void:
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
