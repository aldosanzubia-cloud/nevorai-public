extends CharacterBody3D
## One local medical support vehicle, following Nara's accepted request.
## The paramedic remains the only dispatch/treatment authority. The narrow
## road section allows two stops with a short reversing maneuver back home.
const SIZE:=Vector3(1.22,1.60,2.64)
const BOX_OFFSET:=Vector3(0,.88,0)
const HOME:=Vector2(-1.8,37.4)
const CLINIC:=Vector2(-1.8,31.5)
const SOUTH:=Vector2(-1.8,41.0)
const SPEED:=2.6
const RETURN_SPEED:=1.8
const TURN_SPEED:=PI
const BLOCKED_LIMIT:=12.0
var responder:Node3D
var ground:Node3D
var art:Node3D
var box:=BoxShape3D.new()
var turn_disk:=CylinderShape3D.new()
var phase:="idle"
var site:=-1
var last_dispatch:=0
var aborted_dispatch:=-1
var dispatch_count:=0
var arrival_count:=0
var traveled:=0.0
var blocked_time:=0.0
var turning:=false
var model_triangles:=0
var model_surfaces:=0
var enabled:=false
var shown_active:=false

func setup(medic:Node3D,expansion:Node3D)->void:
 responder=medic;ground=expansion
 position=point_pose(HOME)
 name="AuroraAmbulance"
func _ready()->void:
 # Same player-facing NPC layer. Movement queries additionally include all
 # other walking characters; we never push or slide through the player.
 collision_layer=4;collision_mask=7
 box.size=SIZE
 turn_disk.radius=Vector2(SIZE.x,SIZE.z).length()*.5+.01
 turn_disk.height=SIZE.y
 var c:=CollisionShape3D.new()
 c.shape=box;c.position=BOX_OFFSET
 add_child(c)
 art=preload("res://scripts/aurora_ambulance_art.gd").new()
 add_child(art)
 var meshes=art.find_children("*","MeshInstance3D",true,false)
 for node:MeshInstance3D in meshes:
  if node.mesh==null:continue
  model_surfaces+=node.mesh.get_surface_count()
  for i in range(node.mesh.get_surface_count()):
   var arrays=node.mesh.surface_get_arrays(i)
   model_triangles+=int((arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX]!=null and arrays[Mesh.ARRAY_INDEX].size()>0 else arrays[Mesh.ARRAY_VERTEX].size())/3)
 enabled=is_instance_valid(ground) and ground.matched_context
 if not enabled:
  visible=false;collision_layer=0;collision_mask=0
  set_physics_process(false)
func point_for(i:int)->Vector2:return CLINIC if i==0 else SOUTH
func point_pose(p:Vector2)->Vector3:
 # Support all four corners on the verified lane. The terrain is a simple
 # shallow slope here; no body sinks into the ground or floats over a cliff.
 var h:float=ground.ground_height(p.x,p.y)
 for dx:float in [-SIZE.x*.5,0.0,SIZE.x*.5]:
  for dz:float in [-SIZE.z*.5,0.0,SIZE.z*.5]:
   h=maxf(h,ground.ground_height(p.x+dx,p.y+dz))
 return Vector3(p.x,h+.012,p.y)
func horizontal()->Vector2:return Vector2(position.x,position.z)
func query(shape:Shape3D,at:Transform3D)->PhysicsShapeQueryParameters3D:
 var p:=PhysicsShapeQueryParameters3D.new();p.shape=shape
 p.transform=Transform3D(at.basis,at.origin+BOX_OFFSET)
 p.collision_mask=7;p.exclude=[get_rid()]
 p.margin=.012
 return p
func can_turn()->bool:
 # The cylinder contains the entire rotating rectangle, not only the
 # initial/final orientation. Never turn when a walking body occupies it.
 var space:=get_world_3d().direct_space_state
 var at:=global_transform
 return space.intersect_shape(query(turn_disk,at),1).is_empty()
func clear_move(delta:Vector3)->bool:
 var space:=get_world_3d().direct_space_state
 var at:=global_transform
 var p:=query(box,at)
 if not space.intersect_shape(p,1).is_empty():return false
 p.motion=delta
 var fraction:=space.cast_motion(p)
 if fraction.size()!=2 or fraction[0]<.999:return false
 at.origin+=delta
 return space.intersect_shape(query(box,at),1).is_empty()
func start_return()->void:
 phase="returning";turning=false;blocked_time=0.0
func status_text()->String:
 if not enabled:return "Ambulancia no disponible"
 if phase=="responding":return "Ambulancia en apoyo" if blocked_time<.5 else "Ambulancia detenida"
 if phase=="waiting":return "Ambulancia en punto"
 if phase=="returning":return "Ambulancia de regreso" if blocked_time<.5 else "Ambulancia detenida"
 if is_instance_valid(responder) and responder.phase in ["responding","waiting"] and aborted_dispatch==responder.dispatch_count:return "Ambulancia: vía obstruida"
 if is_instance_valid(responder) and responder.phase in ["responding","waiting"] and responder.dispatch_count>last_dispatch:return "Apoyo pendiente"
 return "Ambulancia en base"
func _physics_process(dt:float)->void:
 if not enabled or not is_instance_valid(responder):return
 var active:bool=responder.phase in ["responding","waiting"]
 if phase=="idle" and active and responder.dispatch_count>last_dispatch:
  last_dispatch=responder.dispatch_count
  site=responder.site;dispatch_count+=1;phase="responding";blocked_time=0.0;turning=true
 if phase in ["responding","waiting"] and (not active or responder.dispatch_count!=last_dispatch):
  start_return()
 if phase in ["responding","returning"]:
  var target:=point_for(site) if phase=="responding" else HOME
  var speed:=SPEED if phase=="responding" else RETURN_SPEED
  var old:=position
  if turning:
   var yaw:=0.0 if target.y<HOME.y else PI
   if absf(angle_difference(rotation.y,yaw))<=.001:
    turning=false
   elif can_turn():
    # At home there is room for one bounded sweep. Keep position while
    # turning, then optionally reverse the same short lane on return.
    rotation.y=rotate_toward(rotation.y,yaw,TURN_SPEED*dt)
    blocked_time=0.0
   else:blocked_time+=dt
  else:
   var next:=horizontal().move_toward(target,speed*dt)
   var destination:=point_pose(next)
   var delta:=destination-position
   if delta.length_squared()<1e-9 or clear_move(delta):
    position=destination;blocked_time=0.0
    traveled+=Vector2(position.x-old.x,position.z-old.z).length()
    if horizontal().distance_to(target)<.001:
     if phase=="responding":
      phase="waiting";arrival_count+=1
     else:
      phase="idle";site=-1
   else:blocked_time+=dt
  if phase=="responding" and blocked_time>=BLOCKED_LIMIT:
   aborted_dispatch=last_dispatch
   start_return()
  var forward:Vector3=-global_transform.basis.z
  var horizontal_motion:=Vector3(position.x-old.x,0.0,position.z-old.z)
  var actual:=horizontal_motion.dot(forward)/maxf(dt,.001)
  art.set_motion(actual,dt)
 else:art.set_motion(0.0,dt)
 if shown_active!=(phase!="idle"):
  shown_active=phase!="idle";art.set_emergency_active(shown_active)
