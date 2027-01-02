extends RefCounted
## Only the actual protagonist may use this original close-study mesh.
## Standard/low/far head, outfit, rig and all NPC resources remain unchanged.
const PATH:="res://assets/hero/head-close-study.res"
const ENTER_CAMERA:=4.8
const EXIT_CAMERA:=5.8
const EXTRA_TRIANGLES:=982
var node:MeshInstance3D
var original:ArrayMesh
var detailed:ArrayMesh
var active:=false
func setup(hero:Node3D)->bool:
 if not is_instance_valid(hero):return false
 var mesh:=hero.find_child("Original_V138_head",true,false) as MeshInstance3D
 if not is_instance_valid(mesh) or not mesh.mesh is ArrayMesh or not mesh.mesh.resource_path.begins_with("res://assets/explorer-lod.glb::") or not ResourceLoader.exists(PATH):return false
 var source:=mesh.mesh as ArrayMesh
 var cand:=ResourceLoader.load(PATH) as ArrayMesh
 if cand==null or source.get_surface_count()!=1 or cand.get_surface_count()!=1:return false
 if source.surface_get_array_index_len(0)!=2364 or cand.surface_get_array_index_len(0)!=5310:return false
 if not source.get_aabb().grow(.00002).encloses(cand.get_aabb()) or not source.get_aabb().is_equal_approx(cand.custom_aabb):return false
 var sa:Array=source.surface_get_arrays(0);var ca:Array=cand.surface_get_arrays(0)
 if sa[Mesh.ARRAY_BONES].size()<4 or ca[Mesh.ARRAY_BONES].size()!=ca[Mesh.ARRAY_VERTEX].size()*4 or ca[Mesh.ARRAY_WEIGHTS].size()!=ca[Mesh.ARRAY_BONES].size():return false
 var b:PackedInt32Array=sa[Mesh.ARRAY_BONES].slice(0,4);var w:PackedFloat32Array=sa[Mesh.ARRAY_WEIGHTS].slice(0,4)
 for i in range(ca[Mesh.ARRAY_VERTEX].size()):
  for j in range(4):
   if absf(ca[Mesh.ARRAY_WEIGHTS][i*4+j]-w[j])>1e-6:return false
   if w[j]>0.0 and ca[Mesh.ARRAY_BONES][i*4+j]!=b[j]:return false
 var old_mat:=source.surface_get_material(0) as StandardMaterial3D
 var new_mat:=cand.surface_get_material(0) as StandardMaterial3D
 if old_mat==null or new_mat==null or not old_mat.vertex_color_use_as_albedo or not new_mat.vertex_color_use_as_albedo:return false
 if old_mat.albedo_texture!=null or new_mat.albedo_texture!=null or old_mat.transparency!=new_mat.transparency:return false
 if absf(old_mat.roughness-new_mat.roughness)>1e-6 or absf(old_mat.metallic-new_mat.metallic)>1e-6:return false
 cand.surface_set_material(0,old_mat)
 node=mesh;original=source;detailed=cand
 return true
func update(mode:int,valid:bool,distance:float)->bool:
 if not is_instance_valid(node) or detailed==null:return false
 var want:=mode==2 and valid and is_finite(distance) and distance<=(EXIT_CAMERA if active else ENTER_CAMERA)
 if not want:
  if active and node.mesh==detailed:node.mesh=original
  active=false;return false
 if node.mesh!=detailed:
  if node.mesh!=original:return false
  node.mesh=detailed
 active=true;return true
