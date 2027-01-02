extends RefCounted
## V72 hero-only authored materials. Load native imported ArrayMesh
## resources through ResourceLoader (including in Android PCK). Shared
## explorer GLB, skin, animation and NPC resources remain unchanged.
const BODY:="res://assets/hero/body-v72.res"
const PACK:="res://assets/hero/pack-v72.res"
const SOURCE_PREFIX:="res://assets/explorer-lod.glb::"
static func compatible(node:MeshInstance3D,candidate:ArrayMesh,vertices:int,indices:int,lods:int)->bool:
 if not is_instance_valid(node) or candidate==null or not node.mesh is ArrayMesh:return false
 var original:=node.mesh as ArrayMesh
 if not original.resource_path.begins_with(SOURCE_PREFIX) or original.get_surface_count()!=1 or candidate.get_surface_count()!=1:return false
 if original.surface_get_array_len(0)!=vertices or original.surface_get_array_index_len(0)!=indices or candidate.surface_get_array_index_len(0)!=indices:return false
 var a:AABB=original.get_aabb();var b:AABB=candidate.get_aabb()
 if a.position.distance_to(b.position)>.0002 or a.size.distance_to(b.size)>.0002:return false
 var old_surfaces:Variant=original.get("_surfaces");var new_surfaces:Variant=candidate.get("_surfaces")
 if not old_surfaces is Array or not new_surfaces is Array or old_surfaces.size()!=1 or new_surfaces.size()!=1:return false
 var l0:Variant=old_surfaces[0].get("lods",[]);var l1:Variant=new_surfaces[0].get("lods",[])
 if not l0 is Array or not l1 is Array or l0.size()!=lods*2 or l1.size()!=lods*2:return false
 var mat:=candidate.surface_get_material(0) as StandardMaterial3D
 if mat==null or not mat.normal_enabled or mat.albedo_texture==null or mat.normal_texture==null or mat.roughness_texture==null:return false
 return true
static func apply(hero:Node3D)->bool:
 if not is_instance_valid(hero):return false
 # Never mutate or duplicate the 53-joint scene/animations; only substitute
 # the mesh handles inside this protagonist instance when both are valid.
 var body:=hero.find_child("Mesh_0",true,false) as MeshInstance3D
 var pack:=hero.find_child("Original_V138_pack",true,false) as MeshInstance3D
 if not ResourceLoader.exists(BODY) or not ResourceLoader.exists(PACK):return false
 var suit:=ResourceLoader.load(BODY) as ArrayMesh
 var bag:=ResourceLoader.load(PACK) as ArrayMesh
 if not compatible(body,suit,4885,29298,10) or not compatible(pack,bag,432,432,4):return false
 body.mesh=suit;pack.mesh=bag
 return true
