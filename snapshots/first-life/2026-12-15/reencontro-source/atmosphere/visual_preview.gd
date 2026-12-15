extends Node
## Glue for one isolated P2.4 scene. Do not use with unrecognized lake meshes.
const VEIL := preload("res://water_trial/veil.gd")
const LAKE := preload("res://aguas/lago.gdshader")
const UPPER := preload("res://aguas/queda.gdshader")
const AUTHORED_COUNTS := [180,180,180,258,129,90,129,96,96,96,96,96,1080,540,432,900,540]

@export var aguas := true:
	set(v):
		aguas = v
		apply_water()
@export var veu := true:
	set(v):
		veu = v
		apply_water()
@export var petalas := true:
	set(v):
		petalas = v
		if is_node_ready(): petals.ativo = v
@export var vento := true:
	set(v):
		vento = v
		if is_node_ready(): wind.ativo = v
@export var luz := true:
	set(v):
		luz = v
		if is_node_ready(): daylight.enabled = v

@onready var petals = $"../FirstLife/BlossomTree/PetalasP0"
@onready var wind = $"../FirstLife/VentoNaturalP1"
@onready var daylight = $"../FirstLifeDaylight"
var lake_mesh: MeshInstance3D
var curtain: Node3D
var mesh_base: ArrayMesh
var mesh_veil: ArrayMesh
var mesh_water: ArrayMesh
var mesh_both: ArrayMesh
var upper_triangles := 0

func _ready() -> void:
	petals.ativo = petalas
	wind.ativo = vento
	daylight.enabled = luz
	var lake := $"../FirstLife/LakeAndFalls"
	var matches := lake.find_children("*","MeshInstance3D",true,false)
	if matches.size() != 1 or not matches[0].mesh is ArrayMesh:
		push_error("First Life V1: malha do lago não reconhecida.")
		return
	lake_mesh = matches[0] as MeshInstance3D
	mesh_base = lake_mesh.mesh
	if mesh_base.get_surface_count() != AUTHORED_COUNTS.size():
		push_error("First Life V1: superfície do lago não reconhecida.")
		return
	for i in AUTHORED_COUNTS.size():
		if mesh_base.surface_get_array_len(i) != AUTHORED_COUNTS[i]:
			push_error("First Life V1: topologia do lago não reconhecida.")
			return
	curtain = VEIL.new()
	curtain.name = "VeuDeBruma"
	lake.add_child(curtain)
	mesh_veil = lake_mesh.mesh
	mesh_water = water_variant(mesh_base)
	mesh_both = water_variant(mesh_veil)
	apply_water()

func apply_water() -> void:
	if mesh_both == null: return
	lake_mesh.mesh = (mesh_both if veu else mesh_water) if aguas else (mesh_veil if veu else mesh_base)
	curtain.visible = veu
	curtain.set_process(veu)

func water_variant(src: ArrayMesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	var lake_material := ShaderMaterial.new()
	lake_material.shader = LAKE
	var upper_material := ShaderMaterial.new()
	upper_material.shader = UPPER
	var upper_faces := 0
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		var mat := src.surface_get_material(i)
		if i >= 7 and i <= 11:
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pts.size()))
			var upper := PackedInt32Array()
			var outer := PackedInt32Array()
			for j in range(0,ids.size(),3):
				var face := PackedInt32Array([ids[j],ids[j+1],ids[j+2]])
				if pts[face[0]].x < 0.5 and pts[face[1]].x < 0.5 and pts[face[2]].x < 0.5:
					upper.append_array(face)
				else:
					outer.append_array(face)
			if not outer.is_empty():
				a[Mesh.ARRAY_INDEX] = outer
				add_surface(result,a,mat)
			if not upper.is_empty():
				var uv := PackedVector2Array()
				var col := PackedColorArray()
				var tint := (mat as StandardMaterial3D).albedo_color if mat is StandardMaterial3D else Color.WHITE
				for p in pts:
					uv.append(Vector2(clampf((p.x+0.99)/1.27,0.,1.),clampf((2.59-p.y)/1.85,0.,1.)))
					col.append(tint)
				a[Mesh.ARRAY_INDEX] = upper
				a[Mesh.ARRAY_TEX_UV] = uv
				a[Mesh.ARRAY_COLOR] = col
				add_surface(result,a,upper_material)
				upper_faces += upper.size()/3
		else:
			add_surface(result,a,lake_material if i>=4 and i<=6 else mat)
	upper_triangles = upper_faces
	return result

func add_surface(dest: ArrayMesh, arrays: Array, material: Material) -> void:
	dest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	dest.surface_set_material(dest.get_surface_count()-1,material)
