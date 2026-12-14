extends Node3D
const FLOW=preload("res://water_trial/veil.gdshader")
const COLORS=[Color("#62ddd0"),Color("#53c6d8"),Color("#91e8d4")]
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
     if points[ids[k+h]].y < -2.60 and points[ids[k+h]].x > 2.35: cut=true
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
 for s in range(3):
  for i in range(13):
   for q in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
    var t=float(i+q.x)/13.0
    var z0=[0.04,0.26,0.49][s]
    var z1=[0.26,0.49,0.72][s]
    var mid=(z0+z1)*.5 + (float(s)-.8)*.22*t*t+.27*t*t
    var taper=pow(1.-t,1.35)
    var width=(z1-z0)*.5*taper
    var point=Vector3(2.49+.58*t*t+.08*sin(9.*t+s)*t,lerpf(-2.54,[-5.50,-5.95,-5.19][s],t),mid+width if q.y==1 else mid-width)
    st.set_uv(Vector2(float(q.y),t))
    st.set_color(COLORS[s].darkened(.13*((i+s)%3)))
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
 var p=Vector3(2.62+.87*k*k+.09*(i%5), -3.78-3.42*k*k, .36+(float(i%9)-4.)*(.021+k*.075)+.33*k*k)
 return Transform3D(Basis.from_scale(Vector3(radius,radius*(1.6+1.5*k),radius)),p)

func mist_pose(i:int,t:float)->Vector4:
 var k=fposmod(t*.39+float(i)*.381966,1.0)
 return Vector4(2.90+k*.92,-4.68-k*2.38,.26+float(i%4)*.17+k*.40,float(sin(PI*k))*.15)

func pose(t:float):
 for i in range(drops.multimesh.instance_count):
  drops.multimesh.set_instance_transform(i,drop_pose(i,t))
 for i in range(haze.size()):
  var p=mist_pose(i,t)
  haze[i].position=Vector3(p.x,p.y,p.z)
  haze[i].scale=Vector3.ONE*(.8+.12*i)
  haze[i].material_override.set_shader_parameter("opacity",p.w)

func _process(delta:float):
 clock+=delta
 pose(clock)
