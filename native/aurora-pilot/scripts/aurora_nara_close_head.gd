extends RefCounted
## Original close-face study. A single head surface may be substituted only in
## Alto and near the real camera/player; all standard/mid resources unchanged.
const PATH:="res://assets/nara/head-close-study.res"
const PRIOR:="res://assets/nara/head-medical.res"
const ENTER_CAMERA:=5.0
const EXIT_CAMERA:=6.15
const ENTER_PLAYER:=3.75
const EXIT_PLAYER:=4.75
const EXTRA_TRIANGLES:=1700
var node:MeshInstance3D
var original:ArrayMesh
var detailed:ArrayMesh
var active:=false
func setup(mesh:MeshInstance3D)->bool:
 if not is_instance_valid(mesh) or not mesh.mesh is ArrayMesh or mesh.mesh.resource_path!=PRIOR or not ResourceLoader.exists(PATH):return false
 var candidate:=ResourceLoader.load(PATH) as ArrayMesh
 var old:=mesh.mesh as ArrayMesh
 if candidate==null or old.get_surface_count()!=1 or candidate.get_surface_count()!=1:return false
 if old.surface_get_array_index_len(0)!=2364 or candidate.surface_get_array_index_len(0)!=7464:return false
 if not old.get_aabb().grow(.00002).encloses(candidate.get_aabb()):return false
 var oa:Array=old.surface_get_arrays(0);var ca:Array=candidate.surface_get_arrays(0)
 if oa[Mesh.ARRAY_BONES].size()<4 or ca[Mesh.ARRAY_BONES].size()!=ca[Mesh.ARRAY_VERTEX].size()*4 or ca[Mesh.ARRAY_WEIGHTS].size()!=ca[Mesh.ARRAY_BONES].size():return false
 var bind_bones:PackedInt32Array=oa[Mesh.ARRAY_BONES].slice(0,4)
 var bind_weights:PackedFloat32Array=oa[Mesh.ARRAY_WEIGHTS].slice(0,4)
 for i in range(ca[Mesh.ARRAY_VERTEX].size()):
  for j in range(4):
   if absf(ca[Mesh.ARRAY_WEIGHTS][4*i+j]-bind_weights[j])>.00001:return false
   if bind_weights[j]>.0 and ca[Mesh.ARRAY_BONES][4*i+j]!=bind_bones[j]:return false
 var om:=old.surface_get_material(0) as StandardMaterial3D
 var cm:=candidate.surface_get_material(0) as StandardMaterial3D
 if om==null or cm==null or cm.albedo_texture!=om.albedo_texture or cm.normal_texture!=om.normal_texture or cm.roughness_texture!=om.roughness_texture:return false
 if cm.transparency!=om.transparency or cm.normal_enabled!=om.normal_enabled:return false
 # Share the exact live established material; no extra texture or pass.
 candidate.surface_set_material(0,om)
 node=mesh;original=old;detailed=candidate
 return true
func update(mode:int,valid:bool,player_distance:float,camera_distance:float,mid:bool)->bool:
 if not is_instance_valid(node) or detailed==null:return false
 var want:=mode==2 and valid and not mid and player_distance<=(EXIT_PLAYER if active else ENTER_PLAYER) and camera_distance<=(EXIT_CAMERA if active else ENTER_CAMERA)
 if not want:
  if active and node.mesh==detailed:node.mesh=original
  active=false
  return false
 if node.mesh!=detailed:
  if node.mesh!=original:return false
  node.mesh=detailed
 active=true
 return true
