extends RefCounted
## Render-only swap of the original authored near/mid mesh resources. No extra
## scene instances, no change to colliders, foliage materials, world state or saves.
## Horizontal distance to the nearer of the player and actual camera protects
## door approaches and the third-person camera against mid-LOD close-ups.
var assets:Array[Dictionary]=[]

static func thresholds(kind:String,mode:int)->Vector2:
 # x: enter mid, y: return near (meters from authored origin).
 # A building reaches up to ~4.17m in x and 3.04m in z. Even Saving
 # restores the original mesh before the camera/player approaches its walls.
 if kind=="planter":
  return [Vector2(9,7),Vector2(13,10),Vector2(17,14)][clampi(mode,0,2)]
 return [Vector2(12,9.5),Vector2(16,13),Vector2(21,17)][clampi(mode,0,2)]

func register_asset(node:MeshInstance3D,source:MeshInstance3D,mid_source:MeshInstance3D,kind:String)->bool:
 if not is_instance_valid(node) or not is_instance_valid(source) or not is_instance_valid(mid_source):return false
 var near:Mesh=node.mesh
 var mid:Mesh=mid_source.mesh
 if near==null or mid==null or near==mid or mid.get_surface_count()==0 or mid.get_surface_count()>near.get_surface_count():return false
 # Only the matching author-provided pair is eligible; fallback remains the
 # unmodified near instance if import structure, transforms or materials differ.
 if not source.transform.is_equal_approx(mid_source.transform):return false
 if node.material_override!=null or mid_source.material_override!=null:return false
 var a:AABB=near.get_aabb()
 var b:AABB=mid.get_aabb()
 # The authored building mids omit a 1.2cm ridge bevel; their horizontal
 # silhouette and ground origin remain exact. Reject any larger envelope gap.
 if a.position.distance_to(b.position)>.001:return false
 if Vector2(a.size.x,a.size.z).distance_to(Vector2(b.size.x,b.size.z))>.001 or absf(a.size.y-b.size.y)>.02:return false
 var near_materials:Array[Material]=[]
 for i in range(near.get_surface_count()):
  if node.get_surface_override_material(i)!=null:return false
  near_materials.append(near.surface_get_material(i))
 for i in range(mid.get_surface_count()):
  if mid_source.get_surface_override_material(i)!=null or not near_materials.has(mid.surface_get_material(i)):return false
 assets.append({"node":node,"near":near,"mid":mid,"kind":kind})
 return true

func update(player:Vector3,camera:Vector3,mode:int)->void:
 for row in assets:
  var node:MeshInstance3D=row.node
  if not is_instance_valid(node):continue
  var p:Vector3=node.global_position
  var distance_squared:=minf(Vector2(player.x-p.x,player.z-p.z).length_squared(),Vector2(camera.x-p.x,camera.z-p.z).length_squared())
  var range_:Vector2=thresholds(row.kind,mode)
  if node.mesh==row.near:
   if distance_squared>=range_.x*range_.x:node.mesh=row.mid
  elif node.mesh==row.mid:
   if distance_squared<=range_.y*range_.y:node.mesh=row.near
