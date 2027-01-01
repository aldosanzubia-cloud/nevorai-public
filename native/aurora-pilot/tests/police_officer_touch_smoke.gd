extends SceneTree
## Actual native main scene, not the independent station demo.
var m
var hz:=60
var travelled:=0.0
var count:=0
var samples:=0
var covered_samples:=0
var guard_samples:=0
var last_guard:=Vector3.INF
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
 if m.covered_civic_space(q):covered_samples+=1
 if is_instance_valid(m.police_officer):
  var guard:CharacterBody3D=m.police_officer.officer
  var g:Vector3=m.police_station.to_local(guard.global_position)
  if last_guard.is_finite():check(guard.global_position.distance_to(last_guard)<.13,"continuous real guard capsule movement")
  last_guard=guard.global_position
  check(g.x>=-4.73 and g.x<=-3.57 and absf(g.z+2.55)<.07 and absf(g.y-.16)<.08,"staff corridor confinement "+str(g))
  guard_samples+=1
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
func run():
 var path:="user://v45_police_officer_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(36)
 check(m.expansion.east_pocket_enabled and is_instance_valid(m.police_station),"actual validated terrain and installed station")
 check(not m.police_station.enable_parking_bay and m.police_station.parking_points_root.get_child_count()==0,"reduced station without parking bays")
 check(is_instance_valid(m.police_officer) and m.police_officer.officer_art.loaded,"officer exists in actual world")
 check(not m.police_officer.talk_ready() and m.police_officer.dialogue()=="","cannot talk remotely")
 m.weather.set_process(false);m.weather.apply_phase(0)
 # Change the actual main quality preference in memory, not persisted.
 var prior_quality:int=m.quality.current_mode
 check(m.quality.set_mode(0,false),"Ahorro selectable")
 await frames(ceili(hz*.3))
 check(m.police_station.quality_mode==0 and m.police_station.selected_triangles==2498,"Ahorro actual far mesh at spawn")
 check(m.quality.set_mode(2,false),"Alto selectable")
 await frames(ceili(hz*.3))
 check(m.police_station.quality_mode==2 and m.police_station.selected_triangles==3158,"Alto exact near mesh even from spawn")
 m.quality.set_mode(prior_quality,false)
 var credits:int=m.credits
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 await walk(Vector2(25.5,49))
 await walk(Vector2(25.5,37.7))
 await local_walk(-.8,7.6)
 check(not m.inside_police_station(),"approach outside")
 await local_walk(-.8,4.8)
 check(m.covered_civic_space(m.avatar.position) and m.region_name().begins_with("Comisaría"),"portico actual shelter")
 check(m.audio.classify_surface(m.avatar.position)=="interior" and m.weather.civic_shelter.call(m.avatar.position),"shared audio and weather shelter")
 await local_walk(-.8,1.1)
 check(m.inside_police_station() and m.inside_interior() and m.region_name().contains("Pasillo"),"lobby, context and camera")
 # A transient health-dose test, using actual main physics (no saved state).
 m.health.player_dose=1.0
 m.weather.elapsed=0.0
 m.weather.set_process(true)
 await frames(hz)
 m.weather.set_process(false)
 check(m.weather._inside_market and m.health.player_dose<.75,"real weather update recognizes police roof and health dose dissipates")
 check(m.health.interact()=="" and m.pilot_state.health_condition()=="well","station is shelter, not clinic")
 check(absf(m.camera_rig.smoothed_spring_length-2.85)<.10,"indoor spring")
 await local_walk(-4.1,1.2)
 check(m.region_name().contains("Sala de espera"),"waiting area physical route")
 check(not m.police_officer.talk_ready(),"waiting area not speaking window")
 await local_walk(-3.65,-.78)
 check(m.inside_police_station() and m.covered_civic_space(m.avatar.position),"reception citizen marker physically reachable")
 await frames(hz*3)
 check(m.police_officer.travelled>2.0 and m.police_officer.reached>=2,"NPC autonomously moved along actual staff aisle")
 check(m.police_officer.talk_ready() and m.talk_btn.visible and m.talk_btn.text=="Hablar con Iria Ríos","talk prompt only at actual public speaking window")
 var snapshot:Dictionary=m.pilot_state.state.duplicate(true)
 var bytes:=FileAccess.get_file_as_bytes(path)
 var button:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(button,true);await frames(2);touch(button,false);await frames(2)
 check(m.dialogue_label.text.begins_with("Iria Ríos: Bienvenido") and m.police_officer.greetings==1,"physical touch invokes read-only officer dialogue")
 check(m.pilot_state.state==snapshot and FileAccess.get_file_as_bytes(path)==bytes,"dialogue leaves save and ledger exact")
 check(m.police_officer.officer_art.selected_triangles==5670,"balanced close guard LOD")
 m.quality.set_mode(0,false);await frames(3)
 check(m.police_officer.officer_art.selected_triangles==2834,"saving close guard LOD")
 m.quality.set_mode(2,false);await frames(3)
 check(m.police_officer.officer_art.selected_triangles==10554,"high close guard LOD")
 m.quality.set_mode(prior_quality,false)
 m.weather.rain_strength=.8
 touch(button,true);await frames(2);touch(button,false);await frames(2)
 check(m.dialogue_label.text.contains("Hay lluvia") and m.police_officer.greetings==2,"live fictional weather guidance")
 m.weather.apply_phase(0)
 check(m.pilot_state.state==snapshot and FileAccess.get_file_as_bytes(path)==bytes,"weather dialogue leaves persisted state intact")
 await local_walk(-.8,-.78)
 await local_walk(-.8,.7)
 await local_walk(3.2,.7)
 check(m.police_compact_room() and m.region_name().contains("Oficina"),"office physically reached through arch")
 check(not m.police_officer.talk_ready() and m.police_officer.dialogue()=="","office not a talk shortcut")
 await frames(hz)
 check(absf(m.camera_rig.smoothed_spring_length-1.55)<.1,"compact office spring")
 check(m.audio.classify_surface(m.avatar.position)=="interior","office audio classification")
 await local_walk(-.8,.7)
 await local_walk(-.8,4.8)
 await local_walk(-.8,7.6)
 await walk(Vector2(25.5,37.7))
 await walk(Vector2(25.5,49))
 await walk(Vector2(0,49))
 check(not m.inside_police_station() and not m.covered_civic_space(m.avatar.position),"returned outdoors; no stale shelter")
 m.weather.set_process(true)
 await frames(hz)
 check(not m.weather._inside_market,"real weather update clears shelter outside")
 m.weather.set_process(false)
 check(m.camera_rig.smoothed_spring_length>3.9,"outdoor spring restored")
 check(m.credits==credits and m.recovery_count==0 and covered_samples>hz*4 and travelled>75,"no purchases, substantial real touch route and shelter")
 print("PASS V45 officer native touch ",hz," Hz, ",count," checks, ",samples," samples, ",covered_samples," shelter samples, ",travelled," m actual touch; NPC ",m.police_officer.travelled," m, ",guard_samples," guard samples; no handset FPS")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
