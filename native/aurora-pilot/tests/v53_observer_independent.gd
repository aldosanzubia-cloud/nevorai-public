extends SceneTree
## Independent V53 observatory NPC integration and real touch evaluation.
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
  var local:Vector3=m.observatory.to_local(p_actor)
  check(actor.is_on_floor() and absf(local.y-.53)<.045,"observer feet supported")
  check(local.x>=14.04 and local.x<=15.39 and absf(local.z-17.38)<.16,"observer confined to clear staff patrol "+str(local))
  var delta:=p_actor.distance_to(last_actor)
  check(delta<.08,"observer continuous motion; no teleport")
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
 var target:Vector3=m.observatory.to_global(Vector3(x,.53,z))
 await walk(Vector2(target.x,target.z))

func count_triangles(n:MeshInstance3D)->int:
 var result:=0
 for i in range(n.mesh.get_surface_count()):
  var arrays:Array=n.mesh.surface_get_arrays(i)
  var ix:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  result+=(v.size() if ix.is_empty() else ix.size())/3
  var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
  var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
  check(v.size()==normals.size() and weights.size()==v.size()*4,"valid skin and normal streams")
  for j in range(v.size()):
   check(v[j].is_finite() and normals[j].is_finite() and absf(normals[j].length()-1.)<.02,"finite normalized geometry")
   var sum:=0.
   for k in range(4):
    var w:=weights[j*4+k]
    check(is_finite(w) and w>=0. and w<=1.001,"valid bone weight")
    sum+=w
   check(absf(sum-1)<.02,"normalized skin weights")
 return result

func assert_actor_geometry():
 var colliders:=actor.find_children("*","CollisionShape3D",true,false)
 check(colliders.size()==1 and colliders[0].shape is CapsuleShape3D and not colliders[0].disabled,"one live capsule")
 var sh:CapsuleShape3D=colliders[0].shape
 check(absf(sh.radius-.22)<.001 and absf(sh.height-1.65)<.001,"adult capsule proportions")
 check(actor.collision_layer & 4 != 0 and actor.collision_mask&1!=0 and actor.collision_mask&2!=0,"actor solid against world and avatar")
 check(m.avatar.collision_mask&actor.collision_layer!=0,"player capsule sees actor")
 check(ctrl.observer_art.find_children("*","Light3D",true,false).is_empty(),"no new lights")
 var total:=0;var surfaces:=0
 for mesh:MeshInstance3D in ctrl.observer_art.find_children("*","MeshInstance3D",true,false):
  check(mesh.mesh!=null and mesh.visible,"actual visible geometry")
  total+=count_triangles(mesh);surfaces+=mesh.mesh.get_surface_count()
 check(total>100 and total==ctrl.observer_art.selected_triangles and total<=10554 and surfaces==2,"actual budget: "+str(total)+"/"+str(surfaces))
 print("ACTOR visual count ",total," triangles / ",surfaces," surfaces")

func state_hash()->String:return var_to_bytes(m.pilot_state.state).hex_encode().sha256_text()
func click_talk():
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(p,true);touch(p,false)
 await frames(3)
func click_offer():
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(p,true);touch(p,false)
 await frames(3)
func enter_observatory():
 await walk(Vector2(0,4.0))
 await walk(Vector2(11.2,4.0))
 await local_walk(m.observatory.RAMP.end.x+.5,18.8)
 check(not ctrl.talk_ready() and ctrl.dialogue().is_empty(),"no outdoor ghost talk")
 await local_walk(15.95,18.8)
 check(m.observatory.inside(m.avatar.position),"physical entry")
 await local_walk(14.8,18.8)
 check(m.offer_btn.visible and m.offer_btn.text=="Consultar clima","legacy console still accessible")
 await local_walk(14.8,18.24)
 await frames(hz*3)
 check(ctrl.talk_ready() and m.talk_btn.visible and m.talk_btn.text=="Hablar con Cira","native touch Cira dialogue offered")
func exit_observatory():
 await local_walk(14.8,18.8)
 await local_walk(m.observatory.RAMP.end.x+.5,18.8)
 check(not ctrl.talk_ready() and ctrl.dialogue().is_empty(),"no outside interaction")
 await walk(Vector2(11.2,4.0))
 await walk(Vector2(0,4.0))
func run():
 var path:="user://v53_qa_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 ctrl=m.weather_observer
 check(is_instance_valid(ctrl) and is_instance_valid(ctrl.observer),"actual main observatory NPC")
 actor=ctrl.observer;last_actor=actor.global_position
 check(ctrl.citizen_name=="Cira","original named observer")
 check(not ctrl.talk_ready() and ctrl.dialogue().is_empty(),"spawn out-of-range dialogue not callable")
 check(not m.talk_btn.visible or m.talk_btn.text!="Hablar con Cira","no ghost HUD at spawn")
 assert_actor_geometry()
 m.weather.set_process(false);m.weather.apply_phase(0)
 await frames(hz*14)
 check(duty_max-duty_min>.80 and actor_distance>1.5,"actual autonomous patrol away from player")
 print("PATROL observed ",actor_distance," m; extrema ",duty_min,", ",duty_max)
 await walk(Vector2(0,m.avatar.position.z))
 await enter_observatory()
 var snapshot:=state_hash();var pre_bytes:=FileAccess.get_file_as_bytes(path)
 # Existing console unchanged, and an actual tap on the separate talk button.
 var pre_greetings:int=ctrl.greetings
 await click_talk()
 check(ctrl.greetings==pre_greetings+1,"one touch invokes one greeting")
 check(m.dialogue_label.text.contains("Cira") and m.dialogue_label.text.contains(m.weather.weather_name),"actual clear climate, not invented state")
 print("CLEAR ",m.dialogue_label.text)
 check(state_hash()==snapshot and FileAccess.get_file_as_bytes(path)==pre_bytes,"talk no persistent city state, rewards, quest or balance change")
 await click_talk()
 check(ctrl.greetings==pre_greetings+2 and state_hash()==snapshot and FileAccess.get_file_as_bytes(path)==pre_bytes,"repeat talk read-only")
 m.weather.apply_phase(38.)
 check(m.weather.rain_strength>.8,"actual storm weather phase")
 await frames(hz)
 await click_talk()
 check(m.dialogue_label.text.contains(m.weather.weather_name),"actual electrical storm contextual dialogue")
 print("STORM ",m.dialogue_label.text)
 check(state_hash()==snapshot and FileAccess.get_file_as_bytes(path)==pre_bytes,"storm guidance read-only")
 m.weather.apply_phase(0.)
 for mode in [2,1,0]:
  m.quality.set_mode(mode,false)
  await frames(ceili(hz*.3))
  assert_actor_geometry()
  check(ctrl.observer_art.selected_level==2-mode,"near selected quality budget")
  check(ctrl.observer_label.visible and ctrl.observer_label.text.contains("Observadora"),"actual role/name label present")
 m.quality.set_mode(1,false)
 # A real wall occludes the speaking ray: no remote/through-wall dialogue.
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
 var box:=BoxShape3D.new();box.size=Vector3(.8,2.0,.08)
 var col:=CollisionShape3D.new();col.shape=box;wall.add_child(col)
 m.world.add_child(wall)
 var p:Vector3=(actor.global_position+m.avatar.global_position)*.5
 wall.global_position=p+Vector3.UP
 var direction:Vector3=actor.global_position-m.avatar.global_position
 wall.rotation.y=atan2(direction.x,direction.z)
 await frames(4)
 check(not ctrl.talk_ready() and ctrl.dialogue().is_empty(),"real wall blocks dialogue")
 wall.free();await frames(4)
 check(ctrl.talk_ready(),"LOS restored without relocation")
 check(m.offer_btn.visible and m.offer_btn.text=="Consultar clima","legacy console remains")
 await click_offer()
 check(m.dialogue_label.text=="Observatorio · Despejado · Sin impacto registrado","legacy console touch remains")
 await exit_observatory()
 # Existing authentic meteorite event and crater state, not forced string assignment.
 await walk(Vector2(0,-12));await walk(Vector2(14.2,-12))
 check(m.meteorite.observation_ready() and m.offer_btn.text=="Observar meteorito","old physical meteorite trigger reachable")
 await click_offer()
 check(m.meteorite.phase=="warning","authentic meteorite warning")
 await frames(ceili(hz*4.8))
 check(m.meteorite.phase=="falling","authentic meteorite fall")
 await frames(hz*6)
 check(m.meteorite.phase=="complete","authentic completed impact")
 await walk(Vector2(0,-12))
 await enter_observatory()
 snapshot=state_hash();pre_bytes=FileAccess.get_file_as_bytes(path)
 await click_talk()
 print("CRATER ",m.dialogue_label.text)
 check(m.dialogue_label.text.to_lower().contains("cráter"),"Cira reports actual persisted crater")
 check(state_hash()==snapshot and FileAccess.get_file_as_bytes(path)==pre_bytes,"crater observation read-only")
 await exit_observatory()
 check(m.recovery_count==0,"no recoveries")
 print("PASS independent V53 ",hz," Hz ",count," assertions; native touch ",travelled," meters; NPC route ",actor_distance," meters / ",actor_samples," samples; no handset FPS")
 quit(0)
