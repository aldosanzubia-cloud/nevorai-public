extends SceneTree
## Independent adversarial QA of physical municipal portal. Tests use the
## actual running scene/touch joystick and synthetic saves, never handset data.
var m
var hall
var door
var n:=0
var failures:=0
var hz:=60
var walked:=0.0
var save_path:String
var space:PhysicsDirectSpaceState3D
const MID_Z:=12.30
const ENTRY_N:=10.85
const ENTRY_S:=13.75
const OUTSIDE_X:=-1.65
const INSIDE_X:=-3.15

func _initialize():
 var args:=OS.get_cmdline_user_args()
 if args.size()>0 and args[0] in ["30","60"]:hz=int(args[0])
 Engine.physics_ticks_per_second=hz
 call_deferred("run")

func check(ok:bool,why:String):
 n+=1
 if not ok:
  failures+=1
  push_error(why)

func frames(seconds:float):
 for i in range(ceili(seconds*hz)):await physics_frame

func hit(z:float,y:float=1.45)->Dictionary:
 return space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(OUTSIDE_X,y,z),Vector3(INSIDE_X,y,z),1))

func shut()->bool:
 # A true blocker between world-side and lobby-side, not HUD state alone.
 return not hit(MID_Z).is_empty()

func wait_shut(want:bool,limit:float,reason:String):
 var ok:=false
 for i in range(ceili(limit*hz)):
  await physics_frame
  if shut()==want:
   ok=true;break
 check(ok,reason)

func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)

func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)

func walk(dir:Vector2,goal:Callable,dist:Callable):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.*h.scale_ui
 touch(16,p,true);drag(16,p+r,r)
 check(m.move_id==16,"actual touch movement active")
 var got:=false;var slowed:=false;var last:Vector3=m.avatar.global_position
 for i in range(ceili(15.*hz)):
  await physics_frame
  var d:float=last.distance_to(m.avatar.global_position)
  walked+=d;last=m.avatar.global_position
  check(d<.31 and m.recovery_count==0,"physical movement without teleport or recovery")
  if goal.call():got=true;break
  if not slowed and dist.call()<.55:
   slowed=true
   var prev:=r;r=dir*24.*h.scale_ui;drag(16,p+r,r-prev)
 touch(16,p+r,false)
 await frames(.35)
 check(got and m.avatar.is_on_floor(),"grounded walk milestone "+str(m.avatar.global_position))
 print("MILESTONE ",m.avatar.global_position," door=",door.opening)

func walk_x(target:float):
 var more:bool=target>m.avatar.global_position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.global_position.x>=target if more else m.avatar.global_position.x<=target,func():return absf(target-m.avatar.global_position.x))

func walk_z(target:float):
 var more:bool=target>m.avatar.global_position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.global_position.z>=target if more else m.avatar.global_position.z<=target,func():return absf(target-m.avatar.global_position.z))

func capsule_clear(x:float,z:float)->bool:
 var s:=CapsuleShape3D.new();s.radius=.23;s.height=1.65
 var q:=PhysicsShapeQueryParameters3D.new()
 q.shape=s;q.collision_mask=1
 q.transform=Transform3D(Basis.IDENTITY,Vector3(x,1.05,z))
 return space.intersect_shape(q,8).is_empty()

func setup_world():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path=save_path
 root.add_child(m)
 await frames(1.)
 hall=m.city_hall.municipal_hall
 door=hall.automatic_door
 space=m.avatar.get_world_3d().direct_space_state

func synthetic_npc(pos:Vector3)->CharacterBody3D:
 var body:=CharacterBody3D.new()
 body.name="SyntheticDoorOccupant";body.collision_layer=4;body.collision_mask=3
 var cs:=CollisionShape3D.new();var cap:=CapsuleShape3D.new()
 cap.radius=.23;cap.height=1.65;cs.shape=cap;cs.position.y=.825
 body.add_child(cs)
 body.position=pos
 m.add_child(body)
 return body

func run():
 save_path="user://door_review_%d.save"%Time.get_ticks_usec()
 await setup_world()
 # Ordinary citizens must remain able to patrol while player is distant.
 await wait_shut(true,12.,"door starts physically shut")
 var first_reached:int=m.city_hall.officer_reached
 await frames(6.)
 check(m.city_hall.officer_reached>first_reached,"Elena still reaches original stations")
 check(shut(),"door does not remain open solely because Elena patrols inside")
 for z:float in [11.13,11.47,11.81,12.15,12.30,12.49,12.83,13.17,13.47]:
  for y:float in [.65,1.45,2.05]:
   var result:=hit(z,y)
   check(not result.is_empty(),"closed collision covers aperture "+str(Vector2(z,y)))
   if not result.is_empty():check(hall.is_ancestor_of(result.collider),"physical panel belongs to hall")
 var before:Dictionary=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.apply_change(before.duplicate(true)),"synthetic save fixture commits")
 var before_bytes:=FileAccess.get_file_as_bytes(save_path)
 check(not before_bytes.is_empty(),"synthetic save is nonempty")
 # Actual joystick path through open portal, no teleport.
 await walk_x(-1.8)
 await walk_z(11.15)
 await wait_shut(false,8.,"automatic approach opens central passage")
 await frames(1.)
 for z:float in [11.18,11.55,11.94,12.3,12.68,13.06,13.37]:
  check(hit(z).is_empty(),"open ray clearance "+str(z))
  check(capsule_clear(-2.76,z),"full-size player capsule clearance "+str(z))
 await walk_x(-3.25)
 check(m.inside_city_hall(),"walk enters real hall")
 await walk_x(-6.30)
 await wait_shut(true,12.,"door closes after interior visitor leaves approach")
 check(m.inside_city_hall(),"closed door doesn't alter indoor detection")
 await walk_x(-3.0)
 await wait_shut(false,8.,"interior approach opens independently")
 await walk_x(-2.72)
 await frames(8.)
 check(not shut(),"standing in threshold prevents closure")
 check(capsule_clear(-2.76,m.avatar.position.z),"occupied threshold has no panel overlaps")
 await walk_x(-.8)
 await walk_z(17.0)
 await wait_shut(true,12.,"exit re-closes")
 check(not m.inside_city_hall(),"walk reaches exterior")
 check(m.pilot_state.state.schema_version==before.schema_version and m.pilot_state.state.credits==before.credits and m.pilot_state.state.xp==before.xp and m.pilot_state.city_hall_snapshot()==m.pilot_state.city_hall_row(false),"routine door interactions do not change municipal ledger or save schema")
 # Inject synthetic NPC in the threshold while opening, then check it is
 # neither displaced nor engulfed after the normal close timeout.
 # First open with actual player touch then move to clear area.
 await walk_z(11.15)
 await walk_x(-1.8)
 await wait_shut(false,8.,"second approaching visitor opens")
 await walk_x(.90)
 # Approach after clearing the doorway. Inject a body only after panels
 # are observed moving toward closed, with central aperture still clear.
 var closing_seen:=false
 for i in range(ceili(12.*hz)):
  await physics_frame
  if door.opening<.95 and door.opening>.6:
   closing_seen=true;break
 check(closing_seen,"observed intermediate closing state")
 var bot:=synthetic_npc(Vector3(-2.60,.22,MID_Z))
 await frames(.15)
 var bp:=bot.global_position
 await frames(8.)
 check(absf(door.opening-1.)<.01,"interrupted close fully reverses")
 check(not shut(),"NPC occupancy holds doors open independent of player")
 check(bot.global_position.distance_to(bp)<.001,"synthetic NPC was not pushed or teleported")
 check(capsule_clear(bp.x,bp.z),"NPC physical aperture unblocked")
 bot.queue_free();await frames(.3)
 await wait_shut(true,12.,"clearance after NPC departure")
 check(m.pilot_state.state.schema_version==before.schema_version and m.pilot_state.state.credits==before.credits and m.pilot_state.state.xp==before.xp and m.pilot_state.city_hall_snapshot()==m.pilot_state.city_hall_row(false),"synthetic obstruction does not affect municipal persistent data")
 # Full speed uninterrupted from closed portal. No artificial open command
 # and no waiting near the entrance. Player gets an ordinary touch input.
 check(shut(),"portal physically closed before high-speed test")
 await walk_x(-3.25)
 check(m.inside_city_hall() and absf(door.opening-1.)<.01,"automatic opening precedes incoming full-speed traversal")
 check(m.pilot_state.state==before and FileAccess.get_file_as_bytes(save_path)==before_bytes,"all door movements preserve save bytes and in-memory state")
 root.remove_child(m);m.free()
 await setup_world()
 check(door.opening<.01 and shut(),"session-only door returns closed after reload with spawn outside")
 check(m.pilot_state.state==before and FileAccess.get_file_as_bytes(save_path)==before_bytes,"exact synthetic state/save restored")
 print("DOOR QA ",hz,"Hz ",n," assertions ",failures," failures ",walked,"m touch route")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(save_path+suffix)
 quit(1 if failures else 0)
