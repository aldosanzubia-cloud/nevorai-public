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
 var q:=PhysicsRayQueryParameters3D.create(Vector3(-1.9,1.5,z),Vector3(-2.89,1.5,z),1)
 return m.get_world_3d().direct_space_state.intersect_ray(q)
func place_blocker(p:Vector3)->void:
 blocking_actor.position=p
 blocking_actor.velocity=Vector3.ZERO
func run()->void:
 m=load("res://main.tscn").instantiate();root.add_child(m)
 await seconds(2.0)
 door=m.city_hall.municipal_hall.automatic_door
 check(is_instance_valid(door) and door.leaves.size()==4,"actual door installed")
 check(door.opening==0.0,"closed at idle despite Elena patrol")
 for z:float in Door.CLOSED_Z:
  var hit:=ray(z)
  check(not hit.is_empty() and hit.collider in door.leaves,"closed physical leaf at z "+str(z))
 # Full-speed actual route, outside avenue then portal.
 await walk_x(-1.8)
 await walk_z(12.24)
 check(door.opening==1.0,"anticipatory detection opens full portal")
 for z:float in [11.08,11.28,11.9,12.3,12.9,13.4,13.55]:
  check(ray(z).is_empty(),"open actual clear portal "+str(z))
 for leaf:StaticBody3D in door.leaves:
  check(leaf.position.z<Door.ENTRY_N or leaf.position.z>Door.ENTRY_S,"parked physical leaf")
 await walk_x(-2.90)
 check(m.inside_city_hall() and door.opening==1.0,"full-speed native entry")
 await seconds(2.1)
 check(door.opening==1.0,"player holding threshold stays open")
 await walk_x(-1.60)
 check(not m.inside_city_hall() and door.opening==1.0,"native exit")
 await walk_z(18.5)
 await seconds(3.0)
 check(door.opening==0.0,"closes after departure, officer patrol alone ignored")
 # Synthetic layer-4 character isolates detection/obstruction without touching
 # existing NPC logic. Approach from outside; leave then return during close.
 blocking_actor=CharacterBody3D.new();blocking_actor.collision_layer=4;blocking_actor.collision_mask=3
 var col:=CollisionShape3D.new();var shape:=CapsuleShape3D.new();shape.radius=.22;shape.height=1.60
 col.position.y=.8;col.shape=shape;blocking_actor.add_child(col);root.add_child(blocking_actor)
 place_blocker(Vector3(-1.68,.12,12.30));blocking_actor.velocity.x=-1.0
 await seconds(.9)
 check(door.opening==1.0,"approaching NPC opens before threshold")
 place_blocker(Vector3(-2.60,.12,12.30))
 await seconds(2.8)
 check(door.opening==1.0,"generic actor in threshold prevents closing")
 var held:Vector3=blocking_actor.position
 place_blocker(Vector3(-1.00,.12,12.30))
 await seconds(1.65)
 check(door.opening>0.0 and door.opening<1.0,"automatic smooth closing underway")
 place_blocker(Vector3(-2.60,.12,12.30))
 await seconds(1.1)
 check(door.opening==1.0 and blocking_actor.position.distance_to(held)<.001,"reopens without pushing obstruction")
 place_blocker(Vector3(-1.00,.12,12.30))
 await seconds(3.0)
 check(door.opening==0.0,"recloses once clear")
 # Initial setup with centrally placed player proxy does not spawn leaf on it.
 var staged:=Door.new()
 root.add_child(staged)
 place_blocker(Vector3(-2.60,.12,12.30))
 staged.setup(blocking_actor)
 check(staged.opening==1.0,"central threshold initialization opens safely")
 staged.free()
 blocking_actor.free()
 print("PASS physical telescoping doors (",ticks,"Hz): ",checks," checks; ",walked,"m real touch; closed rays/open clearance, NPC approach, occupied hold, re-open, re-close and synthetic central setup; headless only")
 root.remove_child(m);m.free();quit(0)
