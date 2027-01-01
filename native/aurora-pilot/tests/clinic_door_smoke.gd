extends SceneTree
## Real scene touch route plus isolated obstruction probes, no user state.
const Door=preload("res://scripts/aurora_municipal_door.gd")
var m
var door
var checks:=0
var walked:=0.0
var blocking_actor:CharacterBody3D
var ticks:=60
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and args[0] in ["30","60"]:ticks=int(args[0])
 Engine.physics_ticks_per_second=ticks
 call_deferred("run")
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func frames(n:int)->void:
 for i:int in range(n):await physics_frame
func seconds(s:float)->void:
 await frames(ceili(s*ticks))
func touch(i:int,p:Vector2,pressed:bool)->void:
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2)->void:
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r;m.get_viewport().push_input(e,true)
func walk(dir:Vector2,stop:Callable)->void:
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.0*h.scale_ui
 var last:Vector3=m.avatar.position
 var got:=false
 touch(16,p,true);drag(16,p+r,r)
 check(m.move_id==16,"native touch movement")
 for i:int in range(900):
  await physics_frame
  var d:float=last.distance_to(m.avatar.position)
  check(d<.31 and m.recovery_count==0,"continuous locomotion")
  walked+=d;last=m.avatar.position
  if stop.call():got=true;break
 touch(16,p+r,false)
 await frames(18)
 check(got and m.avatar.is_on_floor(),"native touch milestone "+str(m.avatar.position))
func walk_x(x:float)->void:
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x)
func walk_z(z:float)->void:
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z)
func ray(z:float)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(Vector3(4.60,1.45,z),Vector3(6.32,1.45,z),1)
 return m.get_world_3d().direct_space_state.intersect_ray(q)
func place_blocker(p:Vector3)->void:
 blocking_actor.position=p
 blocking_actor.velocity=Vector3.ZERO
func verify_visual_clearance()->void:
 # Conservative triangle bounding boxes detect intersections between the actual
 # imported building and the entire door panel travel envelope.
 var envelope:=AABB(Vector3(5.665,.188,30.847),Vector3(.04,2.527,4.906))
 for path:String in ["AuroraClinic","OriginalWorldContext","AuroraEntryIdentity","AuroraClinicArt"]:
  var host:Node=m.world.get_node(path)
  var meshes:=host.find_children("*","MeshInstance3D",true,false)
  if host is MeshInstance3D:meshes.append(host)
  for raw:Node in meshes:
   var mesh_node:=raw as MeshInstance3D
   for i:int in range(mesh_node.mesh.get_surface_count()):
    var a:Array=mesh_node.mesh.surface_get_arrays(i)
    var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var ix:Variant=a[Mesh.ARRAY_INDEX]
    var indexed:bool=ix!=null and ix.size()>0
    var length:int=ix.size() if indexed else v.size()
    for j:int in range(0,length,3):
     var p0:=mesh_node.to_global(v[ix[j] if indexed else j])
     var p1:=mesh_node.to_global(v[ix[j+1] if indexed else j+1])
     var p2:=mesh_node.to_global(v[ix[j+2] if indexed else j+2])
     var box:=AABB(p0,Vector3.ZERO).expand(p1).expand(p2)
     if box.intersects(envelope):
      # Original ramp triangles span the whole 1.45m incline. Their whole-face
      # bound is taller than the height at the entrance's actual track.
      check(str(mesh_node.name).begins_with("Context_paving") and box.position.x<=4.4+.001 and box.end.x>=5.85-.001,"only original ramp can intersect broad sweep bounds")
      var height:float=box.position.y+(box.end.y-box.position.y)*(envelope.end.x-box.position.x)/box.size.x
      check(height<envelope.position.y,"interpolate ramp surface at exterior leaf edge, visual clearance")
func run()->void:
 m=load("res://main.tscn").instantiate();root.add_child(m)
 await seconds(2.0)
 door=m.clinic_door
 check(is_instance_valid(door) and door.name=="ClinicAutomaticDoor" and door.leaves.size()==2,"two medical doors installed")
 check(door.opening==0.0 and m.city_hall.municipal_hall.automatic_door.leaves.size()==4,"closed in idle; municipal door retained")
 verify_visual_clearance()
 for z:float in [32.25,32.69,33.29,33.31,33.91,34.35]:
  var hit:=ray(z)
  check(not hit.is_empty() and hit.collider in door.leaves,"closed physical leaf at z "+str(z))
 await walk_x(0.0)
 await walk_z(33.3)
 check(door.opening==0.0,"avenue outside activation")
 await walk_x(4.10)
 check(door.opening==1.0,"opening anticipated before ramp")
 for z:float in [32.29,32.69,33.30,33.91,34.31]:
  check(ray(z).is_empty(),"2.44m doorway clear while open")
 await walk_x(6.35)
 check(m.inside_clinic() and door.opening==1.0,"native full-speed entrance")
 await seconds(3.0)
 check(door.opening==1.0,"player stays within sensor")
 var st=m.pilot_state
 check(st.health_exposure("player",150.0,1.0,true,false),"synthetic eligible fatigue")
 await walk_x(8.65)
 check(m.health.clinic_ready() and m.offer_btn.text=="Recibir atención","original treatment physically reachable")
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(99,p,true);touch(99,p,false);await frames(10)
 check(st.health_condition()=="well" and st.health_snapshot().vitality==100 and st.health_snapshot().treatments==1,"real native treatment once")
 check(not m.health.clinic_ready(),"duplicate treatment denied")
 var exact:Dictionary=st.state.duplicate(true)
 await walk_x(4.5)
 check(not m.inside_clinic() and door.opening==1.0,"actual native exit")
 await walk_x(0.0)
 await seconds(3.0)
 check(door.opening==0.0,"closes after retreat to avenue")
 blocking_actor=CharacterBody3D.new();blocking_actor.collision_layer=4;blocking_actor.collision_mask=3
 var col:=CollisionShape3D.new();var shape:=CapsuleShape3D.new();shape.radius=.22;shape.height=1.6
 col.position.y=.8;col.shape=shape;blocking_actor.add_child(col);root.add_child(blocking_actor)
 place_blocker(Vector3(4.7,.17,33.30));blocking_actor.velocity.x=1.0
 await seconds(.9)
 check(door.opening==1.0,"NPC directional approach detected")
 place_blocker(Vector3(5.685,.17,33.30))
 await seconds(2.8)
 check(door.opening==1.0,"NPC in threshold prevents close")
 var held:Vector3=blocking_actor.position
 place_blocker(Vector3(4.3,.17,33.30))
 await seconds(1.65)
 check(door.opening>0.0 and door.opening<1.0,"smooth closing underway")
 place_blocker(held)
 await seconds(1.1)
 check(door.opening==1.0 and blocking_actor.position.distance_to(held)<.001,"reopens without pushing NPC")
 place_blocker(Vector3(4.3,.17,33.30))
 await seconds(3.0)
 check(door.opening==0.0,"recloses after NPC departs")
 check(st.state==exact,"door cycles do not mutate state")
 blocking_actor.free()
 print("PASS physical clinic access (",ticks,"Hz): ",checks," checks; ",walked,"m real touch; imported geometry, clear physical ramp, treatment once, NPC obstruction, re-close, state retained; headless only")
 root.remove_child(m);m.free();quit(0)
