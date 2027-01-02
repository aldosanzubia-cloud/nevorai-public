extends RefCounted
## Presentation-only: original Nara scene, skin, clips and actual imported LOD
## thresholds stay unchanged. All three resources are switched atomically.
const SOURCE_PREFIX:="res://assets/nara-medic.glb::"
const PATHS:=["res://assets/nara/body-medical.res","res://assets/nara/head-medical.res","res://assets/nara/pack-medical.res"]
const NAMES:=["Mesh_0","Original_V138_head","Original_V138_pack"]
static func compatible(node:MeshInstance3D,candidate:ArrayMesh)->bool:
 if not is_instance_valid(node) or candidate==null or not node.mesh is ArrayMesh:return false
 var original:=node.mesh as ArrayMesh
 if not original.resource_path.begins_with(SOURCE_PREFIX) or original.get_surface_count()!=1 or candidate.get_surface_count()!=1:return false
 if original.surface_get_array_index_len(0)!=candidate.surface_get_array_index_len(0):return false
 var a:=original.get_aabb();var b:=candidate.get_aabb()
 if a.position.distance_to(b.position)>.0002 or a.size.distance_to(b.size)>.0002:return false
 var old_lods=original.get("_surfaces")[0].get("lods",[]);var new_lods=candidate.get("_surfaces")[0].get("lods",[])
 if not old_lods is Array or not new_lods is Array or old_lods.size()!=new_lods.size():return false
 for i in range(0,old_lods.size(),2):
  if not is_equal_approx(float(old_lods[i]),float(new_lods[i])):return false
  # Existing 16-bit importer index width remains unchanged.
  if old_lods[i+1].size()!=new_lods[i+1].size():return false
 var material:=candidate.surface_get_material(0) as StandardMaterial3D
 if material==null or not material.normal_enabled or material.albedo_texture==null or material.normal_texture==null or material.roughness_texture==null:return false
 return true
static func apply(rig:Node3D)->bool:
 if not is_instance_valid(rig):return false
 var nodes:Array[MeshInstance3D]=[];var meshes:Array[ArrayMesh]=[]
 for i in range(3):
  var node:=rig.find_child(NAMES[i],true,false) as MeshInstance3D
  if not ResourceLoader.exists(PATHS[i]):return false
  var candidate:=ResourceLoader.load(PATHS[i]) as ArrayMesh
  if not compatible(node,candidate):return false
  nodes.append(node);meshes.append(candidate)
 for i in range(3):nodes[i].mesh=meshes[i]
 return true
