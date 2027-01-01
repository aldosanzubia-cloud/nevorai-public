extends SceneTree
## Independent V45 NPC integration and real touch evaluation.
var m
var hz:=60
var travelled:=0.0
var count:=0
var samples:=0
var covered_samples:=0
var actor:CharacterBody3D
var ctrl:Node3D
var actor_distance:=0.0
var actor_samples:=0
var last_actor:=Vector3.ZERO
var duty_min:=INF
var duty_max:=-INF
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 count+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var p:Vector3=m.avatar.position
 await physics_frame
 var q:Vector3=m.avatar.position
 var distance:=Vector2(q.x-p.x,q.z-p.z).length()
 check(distance<.25 and q.y>-1.2 and m.recovery_count==0,"continuous physics; no recovery or teleport")
 travelled+=distance;samples+=1
 if is_instance_valid(actor):
  var p_actor:Vector3=actor.global_position
  var local:Vector3=m.police_station.to_local(p_actor)
  check(actor.is_on_floor() and absf(local.y-.16)<.04,"officer feet supported")
  check(local.x>=-4.85 and local.x<=-3.45 and absf(local.z+2.55)<.16,"officer confined to clear staff patrol "+str(local))
  var delta:=p_actor.distance_to(last_actor)
  check(delta<.10,"officer continuous motion; no teleport")
  actor_distance+=delta;actor_samples+=1;last_actor=p_actor
  duty_min=minf(duty_min,local.x);duty_max=maxf(duty_max,local.x)
 if m.covered_civic_space(q):covered_samples+=1
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=16;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=16;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*30):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var magnitude:=clampf(delta.length()*1.75,.40,1.0)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*magnitude
  drag(p+d,d-previous);previous=d
  check(m.move_id==16 and m.touch_move.length()>.12,"screen joystick captured")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"milestone "+str(target)+" actual "+str(m.avatar.position))
func local_walk(x:float,z:float):
 var target:Vector3=m.police_station.to_global(Vector3(x,.16,z))
 await walk(Vector2(target.x,target.z))

func count_triangles(n:MeshInstance3D)->int:
 var result:=0
 for i in range(n.mesh.get_surface_count()):
  var arrays:Array=n.mesh.surface_get_arrays(i)
  var ix:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  result+=(v.size() if ix.is_empty() else ix.size())/3
  for p in v:check(p.is_finite(),"finite officer vertices")
 return result
func assert_actor_geometry():
 var colliders:=actor.find_children("*","CollisionShape3D",true,false)
 check(colliders.size()==1 and colliders[0].shape is CapsuleShape3D and not colliders[0].disabled,"one live capsule")
 var sh:CapsuleShape3D=colliders[0].shape
 check(sh.radius>=.15 and sh.radius<=.35 and sh.height>=1.35 and sh.height<=1.95,"adult capsule proportions")
 check(actor.collision_layer & 4 != 0 and actor.collision_mask&1!=0 and actor.collision_mask&2!=0,"actor solid against world and avatar; existing avatar sees actor")
 check(m.avatar.collision_mask&actor.collision_layer!=0,"player capsule cannot pass through officer")
 check(ctrl.officer_art.find_children("*","Light3D",true,false).is_empty(),"no new lights")
 var total:=0;var surfaces:=0
 for mesh:MeshInstance3D in ctrl.officer_art.find_children("*","MeshInstance3D",true,false):
  check(mesh.mesh!=null and mesh.visible,"actual visible geometry")
  total+=count_triangles(mesh);surfaces+=mesh.mesh.get_surface_count()
 check(total>100 and total==ctrl.officer_triangles,"actual triangle counter accurate: "+str(total))
 print("ACTOR visual count ",total," triangles / ",surfaces," surfaces")
func state_hash()->String:return var_to_bytes(m.pilot_state.state).hex_encode().sha256_text()
func click_talk():
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(p,true);touch(p,false)
 await frames(3)
func run():
 var path:="user://v45_qa_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(hz)
 ctrl=m.police_officer
 check(is_instance_valid(ctrl) and is_instance_valid(ctrl.officer),"actual main station NPC")
 actor=ctrl.officer;last_actor=actor.global_position
 check(ctrl.citizen_name=="Iria Ríos","original named officer")
 check(not ctrl.talk_ready() and ctrl.dialogue().is_empty(),"spawn out-of-range dialogue not callable")
 check(not m.talk_btn.visible or m.talk_btn.text!="Hablar con "+ctrl.citizen_name,"no ghost HUD at spawn")
 assert_actor_geometry()
 m.weather.set_process(false);m.weather.apply_phase(0)
 await frames(hz*12)
 check(duty_max-duty_min>.70 and actor_distance>1.3,"actual autonomous patrol away from player")
 print("PATROL from spawn observed ",actor_distance," m; extrema ",duty_min,", ",duty_max)
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 await walk(Vector2(25.5,49))
 await walk(Vector2(25.5,37.7))
 await local_walk(-.8,7.6)
 check(not ctrl.talk_ready(),"cannot talk from exterior approach")
 await local_walk(-.8,4.8)
 await local_walk(-.8,1.1)
 await local_walk(-3.65,1.2)
 await local_walk(-3.65,-.78)
 await frames(hz*4)
 check(ctrl.talk_ready() and m.talk_btn.visible and m.talk_btn.text=="Hablar con Iria Ríos","native HUD offered through real speaking gap")
 check(m.inside_police_station(),"player physically within station")
 var snapshot:=state_hash();var pre_bytes:=FileAccess.get_file_as_bytes(path)
 var before_dialogue:String=m.dialogue_label.text
 var pre_greetings:int=ctrl.greetings
 await click_talk()
 check(ctrl.greetings==pre_greetings+1,"one touch invokes one greeting")
 check(m.dialogue_label.text!=before_dialogue and not m.dialogue_label.text.is_empty(),"actual screen touch changes civic dialogue")
 check(m.dialogue_label.text==ctrl.dialogue(),"HUD exactly actor informational dialogue")
 check(state_hash()==snapshot and FileAccess.get_file_as_bytes(path)==pre_bytes,"talk no persistent city state, rewards, quest or balance change")
 print("DIALOGUE ",m.dialogue_label.text)
 await click_talk()
 check(state_hash()==snapshot and FileAccess.get_file_as_bytes(path)==pre_bytes,"repeat dialogue remains read-only")
 m.weather.apply_phase(38.)
 check(m.weather.rain_strength>.8,"actual storm weather phase")
 await click_talk()
 check(m.dialogue_label.text.contains("lluvia") and m.dialogue_label.text.contains("Nara"),"storm contextual dialogue from native touch")
 check(state_hash()==snapshot and FileAccess.get_file_as_bytes(path)==pre_bytes,"weather guidance remains read-only")
 m.weather.apply_phase(0.)
 for mode in [2,1,0]:
  m.quality.set_mode(mode,false)
  await frames(ceili(hz*.2))
  assert_actor_geometry()
  check(ctrl.officer_art.selected_level==2-mode,"near selected quality budget")
  check(ctrl.officer_label.visible and ctrl.officer_label.text.contains("Guardia cívica"),"actual role/name label present")
 m.quality.set_mode(1,false)
 # Shift to the physically solid glass pane while remaining within
 # typical dialogue range. Verify station collision genuinely blocks.
 await local_walk(-4.55,-.78)
 await local_walk(-4.55,-1.05)
 var ray:=PhysicsRayQueryParameters3D.create(m.avatar.global_position+Vector3.UP*1.35,actor.global_position+Vector3.UP*1.35,1)
 var h:Dictionary=m.avatar.get_world_3d().direct_space_state.intersect_ray(ray)
 check(not h.is_empty() and m.police_station.is_ancestor_of(h.collider),"actual security glass blocks LOS")
 check(not ctrl.talk_ready() and ctrl.dialogue().is_empty(),"no information through physical security glass")
 await local_walk(-4.55,-.78)
 await local_walk(-.8,-.78)
 await local_walk(-.8,.7)
 await local_walk(3.2,.7)
 check(not ctrl.talk_ready() and ctrl.dialogue().is_empty(),"office cannot talk to reception through walls or distance")
 await local_walk(-.8,.7)
 await local_walk(-.8,4.8)
 await local_walk(-.8,7.6)
 await walk(Vector2(25.5,37.7))
 await walk(Vector2(25.5,49))
 await walk(Vector2(0,49))
 check(not ctrl.talk_ready() and not m.talk_btn.text=="Hablar con Iria Ríos","exit cleans interaction context")
 check(m.recovery_count==0,"no recoveries")
 print("PASS independent V45 ",hz," Hz ",count," assertions; native touch ",travelled," meters; NPC route ",actor_distance," meters / ",actor_samples," samples; no handset FPS")
 quit(0)
