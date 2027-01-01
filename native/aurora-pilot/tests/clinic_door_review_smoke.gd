extends SceneTree
## Independent adversarial QA of physical clinic portal. Tests use the
## actual running scene/touch joystick and synthetic saves, never handset data.
var m
var door
var n:=0
var failures:=0
var hz:=60
var walked:=0.0
var save_path:String
var space:PhysicsDirectSpaceState3D
const MID_Z:=33.30
const ENTRY_N:=32.08
const ENTRY_S:=34.52
const OUTSIDE_X:=5.15
const INSIDE_X:=6.40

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
  check(d<.26 and m.recovery_count==0,"physical movement without teleport or recovery")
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
 door=m.clinic_door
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


func click_primary():
 check(m.offer_btn.visible and not m.offer_btn.disabled,"contextual active button")
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(99,p,true);touch(99,p,false)
 await frames(.3)

func run():
 save_path="user://clinic_door_review_%d.save"%Time.get_ticks_usec()
 await setup_world()
 check(is_instance_valid(door),"configured physical clinic door")
 if not is_instance_valid(door):quit(1);return
 # Let the existing autonomous market transaction and return finish before
 # capturing a baseline. The clinic door has no authority over that ledger.
 for i in range(ceili(24.*hz)):
  await physics_frame
  if m.resident.phase=="rest":break
 check(m.resident.phase=="rest","Sair original purchase and return finished")
 # Baseline save from prior schema exactly; doors must not migrate it.
 var initial:Dictionary=m.pilot_state.state.duplicate(true)
 check(initial.schema_version==3 and not initial.has("health"),"baseline prior save schema")
 check(m.pilot_state.apply_change(initial.duplicate(true)),"synthetic save fixture")
 var initial_bytes:=FileAccess.get_file_as_bytes(save_path)
 check(not initial_bytes.is_empty(),"save fixture nonempty")
 await wait_shut(true,12.,"clinic initially closed")
 check(m.city_hall.municipal_hall.automatic_door.opening<.01,"V38 hall independently closed")
 for z:float in [32.32,32.59,32.83,33.07,33.30,33.54,33.78,34.02,34.28]:
  for y:float in [.65,1.45,2.05]:
   var result:=hit(z,y)
   check(not result.is_empty(),"physically closed aperture "+str(Vector2(z,y)))
   if not result.is_empty():check(door.is_ancestor_of(result.collider),"closed blocker is clinic door")
 # From normal spawn, approach actual clinic at full speed using touch;
 # no manually opened state, actor teleport, or interaction API.
 await walk_x(0.)
 await walk_z(MID_Z)
 check(shut(),"clinic still physically closed beyond trigger")
 await walk_x(6.75)
 check(m.inside_clinic() and absf(door.opening-1.)<.01,"full-speed physical entry, automatic opening")
 for z:float in [32.43,32.74,33.06,33.3,33.56,33.86,34.16]:
  check(hit(z).is_empty(),"open aperture ray "+str(z))
  check(capsule_clear(5.685,z),"open aperture player capsule "+str(z))
 check(not m.health.clinic_ready() and m.pilot_state.state==initial,"healthy visitor unaffected")
 # Leave sensor range while remaining inside by moving to side aisle.
 await walk_x(8.45)
 await walk_z(35.25)
 await wait_shut(true,12.,"door closes with healthy visitor inside away from approach")
 check(m.inside_clinic(),"closed door does not alter clinic interior detection")
 # Approach from the inside: direct touch return to threshold.
 await walk_z(MID_Z)
 await wait_shut(false,8.,"interior approach opens clinic")
 await walk_x(5.70)
 await frames(7.)
 check(not shut() and absf(door.opening-1.)<.01,"threshold occupancy holds without toggling")
 check(capsule_clear(5.685,m.avatar.position.z),"no panel intersects occupied threshold")
 await walk_x(0.0)
 await wait_shut(true,12.,"door closes after exterior exit")
 check(not m.inside_clinic(),"physical exit")
 check(m.pilot_state.state==initial and FileAccess.get_file_as_bytes(save_path)==initial_bytes,"normal door cycles preserve legacy state and bytes")
 # Touch approach then retreat until genuinely closing; insert NPC only
 # as synthetic adversarial obstacle, not a replacement for path testing.
 await walk_x(3.45)
 await wait_shut(false,8.,"second real approach opens")
 await walk_x(0.)
 var closing_seen:=false
 for i in range(ceili(12.*hz)):
  await physics_frame
  if door.opening<.95 and door.opening>.7:
   closing_seen=true;break
 check(closing_seen,"observed closing stroke")
 var bot:=synthetic_npc(Vector3(5.685,.183,MID_Z))
 await frames(.15)
 var bp:=bot.global_position
 await frames(7.)
 check(absf(door.opening-1.)<.01 and not shut(),"closing reverses and holds open for occupied NPC")
 check(bot.global_position.distance_to(bp)<.001,"NPC not pushed or teleported")
 check(capsule_clear(bp.x,bp.z),"NPC physical corridor remains clear")
 bot.queue_free();await frames(.3)
 await wait_shut(true,12.,"closes normally after obstacle leaves")
 check(m.pilot_state.state==initial and FileAccess.get_file_as_bytes(save_path)==initial_bytes,"obstruction preserves legacy ledger bytes")
 # An NPC standing beside the facade in the right parking pocket must
 # prevent the opening leaf from sweeping through it, even when triggered.
 check(capsule_clear(5.45,35.14),"parking pocket obstacle fits outside the static wall")
 var pocket:=synthetic_npc(Vector3(5.45,.183,35.14))
 await frames(.2)
 var pp:=pocket.global_position
 await frames(3.)
 check(door.opening<.99,"occupied parking pocket prevents unsafe opening")
 check(pocket.global_position.distance_to(pp)<.001,"pocket occupant never displaced")
 pocket.queue_free();await frames(.25)
 await walk_x(3.45)
 await wait_shut(false,8.,"opening succeeds after the pocket clears")
 await walk_x(0.)
 await wait_shut(true,12.,"safety release remains reversible")
 check(m.pilot_state.state==initial and FileAccess.get_file_as_bytes(save_path)==initial_bytes,"pocket obstruction leaves legacy save untouched")
 root.remove_child(m);m.free()
 await setup_world()
 check(shut() and door.opening<.01,"clinic session state not persisted")
 check(m.pilot_state.state==initial and FileAccess.get_file_as_bytes(save_path)==initial_bytes,"legacy exact reload")
 # Genuine health ledger enters fatigue via validated store transition.
 # The treatment itself must occur via actual touch in the physical clinic.
 var st=m.pilot_state
 check(st.health_exposure("player",150.,1.,true,false),"fixture creates valid fatigue")
 check(st.health_snapshot().condition=="fatigued" and st.health_snapshot().vitality==72 and m.health.speed_multiplier()==.82,"fixture real health ledger")
 check(not m.health.clinic_ready(),"no remote treatment")
 check(not st.treat_health("player",Vector2.ZERO,true,true),"remote store treatment rejected")
 await walk_x(0.)
 await walk_z(MID_Z)
 await walk_x(8.65)
 await frames(.3)
 check(m.inside_clinic() and m.health.clinic_ready() and m.offer_btn.text=="Recibir atención","fatigued actor physical reception button")
 check(st.health_snapshot().condition=="fatigued" and st.health_snapshot().treatments==0,"no automatic heal entering clinic")
 await click_primary()
 check(st.health_snapshot().condition=="well" and st.health_snapshot().vitality==100 and m.health.speed_multiplier()==1.0,"one deliberate touch restores health")
 check(st.health_snapshot().treatments==1 and st.health_snapshot().episodes==1 and not m.health.clinic_ready(),"exactly one treatment")
 check(st.state.credits==initial.credits and st.state.xp==initial.xp,"no hidden economy side effects")
 var exact:Dictionary=st.state.duplicate(true)
 var exact_bytes:=FileAccess.get_file_as_bytes(save_path)
 await walk_x(0.)
 await wait_shut(true,12.,"treated visitor exits clinic")
 check(st.state==exact and FileAccess.get_file_as_bytes(save_path)==exact_bytes,"post-treatment door cycles preserve bytes")
 root.remove_child(m);m.free()
 await setup_world()
 check(m.pilot_state.state==exact and FileAccess.get_file_as_bytes(save_path)==exact_bytes,"treated save exact reload")
 print("CLINIC DOOR QA ",hz,"Hz ",n," assertions ",failures," failures ",walked,"m touch route")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(save_path+suffix)
 quit(1 if failures else 0)
