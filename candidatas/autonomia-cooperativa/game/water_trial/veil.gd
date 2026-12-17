extends Node3D
const FLOW=preload("res://water_trial/veil.gdshader")
const COLORS=[Color("#62ddd0"),Color("#53c6d8"),Color("#91e8d4"),Color("#34cbd6"),Color("#97f6eb")]
var drops: MultiMeshInstance3D
var clock := 0.0
var removed=0
var source_surfaces=0
var film: MeshInstance3D
var haze: Array[MeshInstance3D]=[]
const FOG=preload("res://water_trial/mist.gdshader")

func _ready():
 var part = get_parent().find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
 var src=part.mesh
 source_surfaces=src.get_surface_count()
 assert(source_surfaces==17)
 var retained=ArrayMesh.new()
 for s in range(source_surfaces):
  var a=src.surface_get_arrays(s)
  var points: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  if s==16:
   removed+=a[Mesh.ARRAY_INDEX].size()/3 if a[Mesh.ARRAY_INDEX]!=null else points.size()/3
   continue
  if s>=7 and s<=11:
   var ids: PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(points.size()))
   var keep=PackedInt32Array()
   for k in range(0,ids.size(),3):
    var cut=false
    for h in range(3):
     if points[ids[k+h]].y < 0.60 and points[ids[k+h]].x > 2.35: cut=true
    if cut: removed+=1
    else:
     for h in range(3): keep.append(ids[k+h])
   a[Mesh.ARRAY_INDEX]=keep
  retained.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
  retained.surface_set_material(retained.get_surface_count()-1,src.surface_get_material(s))
 assert(removed>0 and retained.get_surface_count()==16)
 part.mesh=retained
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # A borda de cascade_lake tem cinco faixas de 18 cm em x=2.36.
 # O jato vira ao sair da borda e abre em cinco fios de comprimentos distintos.
 for s in range(5):
  for i in range(24):
   for q in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
    var t := float(i+q.x)/24.0
    var spread := smoothstep(0.0,0.54,t)
    var u := (s + lerpf(float(q.y),0.5,smoothstep(0.58,1.0,t)))/5.0
    var edge := 0.9*(u-0.5)
    var point := Vector3(2.36 + 0.41*(1.0-exp(-14.0*t)) + 0.42*t - edge*spread,
      0.61 - 8.4*t*t + t*t*t*t*[0.49,-0.52,0.14,-0.32,0.96][s],
      0.33 + edge + t*0.38)
    point.x += 0.25*sin(9.0*t+float(s))*t*t
    st.set_uv(Vector2(u,t))
    st.set_color(COLORS[s].darkened(.035*((i+s)%3)))
    st.add_vertex(point)
 st.generate_normals()
 film=MeshInstance3D.new()
 film.name="TresFios"
 film.mesh=st.commit()
 var sm=ShaderMaterial.new()
 sm.shader=FLOW
 film.material_override=sm
 film.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(film)
 drops=MultiMeshInstance3D.new()
 var mm=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 var d=SphereMesh.new()
 d.radial_segments=4
 d.rings=2
 var m=StandardMaterial3D.new()
 m.albedo_color=Color("#a7eee6")
 m.roughness=.72
 d.material=m
 mm.mesh=d
 mm.instance_count=25
 drops.multimesh=mm
 drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(drops)
 for i in range(7):
  var h=MeshInstance3D.new()
  h.mesh=QuadMesh.new()
  var material=ShaderMaterial.new()
  material.shader=FOG
  h.material_override=material
  h.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(h)
  haze.append(h)
 pose(0.0)

func drop_pose(i:int,t:float)->Transform3D:
 var k=fposmod(t*(.63+float(i%5)*.035)+float(i)*.6180339,1.0)
 var radius=(.045+.008*(i%4))*pow(sin(PI*k),.60)
 var p=Vector3(2.56+.42*k+.25*(i%5), -2.4-6.2*k*k, .36+(float(i%9)-4.)*(.021+k*.075)+.33*k*k)
 return Transform3D(Basis.from_scale(Vector3(radius,radius*(1.6+1.5*k),radius)),p)

func mist_pose(i:int,t:float)->Vector4:
 var k=fposmod(t*.39+float(i)*.381966,1.0)
 return Vector4(2.61+k*1.02,-4.25-k*3.6,.24+float(i%4)*.23+k*.63,float(sin(PI*k))*.69)

func pose(t:float):
 for i in range(drops.multimesh.instance_count):
  drops.multimesh.set_instance_transform(i,drop_pose(i,t))
 for i in range(haze.size()):
  var p=mist_pose(i,t)
  haze[i].position=Vector3(p.x,p.y,p.z)
  haze[i].scale=Vector3.ONE*(2.3+.26*i)
  haze[i].material_override.set_shader_parameter("opacity",p.w)

func _process(delta:float):
 clock+=delta
 pose(clock)
