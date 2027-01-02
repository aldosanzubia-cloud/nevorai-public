extends SceneTree
## V69 actual touch travel, dialogue and physical shelter.
var m
var hz:=60
var checks:=0
var walked:=0.0
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var previous:Vector3=m.avatar.position
 await physics_frame
 var d:=Vector2(m.avatar.position.x-previous.x,m.avatar.position.z-previous.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2 and d<.24,"continuous touch travel, no recovery")
 walked+=d
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=21;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func button_click():
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(p,true);await physics_frame;touch(p,false)
 await physics_frame
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*35):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var magnitude:=clampf(delta.length()*1.75,.40,1.0)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*magnitude
  drag(p+d,d-previous);previous=d
  check(m.move_id==21 and m.touch_move.length()>.12,"screen joystick captured")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"walk milestone "+str(target)+" actual "+str(m.avatar.position))
func hall_target(local:Vector2)->Vector2:
 var p:Vector3=m.travel_hall.to_global(Vector3(local.x,0,local.y));return Vector2(p.x,p.z)
func run():
 var path:="user://v69_hall_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var h=m.travel_hall
 check(is_instance_valid(h) and h.enabled and m.travel_staff.size()==2,"valid hall and inhabitants")
 print("Hall ",h.triangles," triangles ",h.surfaces," surfaces ",h.collider_count," shapes; ramp max ",h.ramp_max_grade)
 check(h.triangles<1200 and h.surfaces==2 and h.collider_count<=30 and h.ramp_max_grade<=.24,"bounded building")
 check(m.travel_staff[0].citizen_name!=m.travel_staff[1].citizen_name and m.travel_staff[0].occupation!=m.travel_staff[1].occupation,"distinct people")
 m.weather.set_process(false);m.weather.apply_phase(0)
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,8))
 await walk(Vector2(-10,8))
 await walk(Vector2(-12,2.8))
 await walk(hall_target(Vector2(-11.5,5.3)))
 check(not h.covered(m.avatar.position),"outside not sheltered")
 await walk(hall_target(Vector2(-17,5.3)))
 check(h.covered(m.avatar.position) and m.covered_civic_space(m.avatar.position) and m.weather.inside_shelter_at(m.avatar.position),"physical shelter")
 check(absf(h.to_local(m.avatar.position).y-h.FLOOR)<.08 and m.region_name()=="Interior · Estación de viajeros","floor region")
 for worker in m.travel_staff:
  check(worker.travelled>.5 and worker.reached>0 and worker.person.is_on_floor(),"actual scheduled walking "+worker.citizen_name)
  var p:Vector3=h.to_local(worker.person.global_position)
  var z:=4.7 if worker.role_id==0 else 5.9
  await walk(hall_target(Vector2(p.x,z)))
  # They may finish movement before the player arrives. Re-approach current position.
  if not worker.talk_ready():await walk(hall_target(Vector2(h.to_local(worker.person.global_position).x,z)))
  check(worker.talk_ready() and m.talk_btn.visible and m.talk_btn.text=="Hablar con "+worker.citizen_name,"contextual dialogue "+worker.citizen_name)
  var state:Dictionary=m.pilot_state.state.duplicate(true)
  var save:=FileAccess.get_file_as_bytes(path)
  var before:int=worker.greetings
  await button_click()
  check(worker.greetings==before+1 and worker.citizen_name in m.dialogue_label.text,"actual touch dialogue")
  check(state==m.pilot_state.state and save==FileAccess.get_file_as_bytes(path),"no saved/economy changes")
  await walk(hall_target(Vector2(-17,5.3)))
 m.weather.apply_phase(34);await frames(hz)
 check(m.weather.inside_shelter_at(m.avatar.position),"shelter in storm")
 for worker in m.travel_staff:check(worker.duty in ["Atiende visitante","Atención bajo techo"],"weather reaction")
 for x in [-21.,-19.,-17.]:
  var result:Dictionary=m.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(h.to_global(Vector3(x,5,5.3)),h.to_global(Vector3(x,1,5.3)),1))
  check(not result.is_empty() and result.collider==h.solid and h.to_local(result.position).y>h.ROOF_BOTTOM,"physical matching roof")
 m.weather.apply_phase(0)
 await walk(hall_target(Vector2(-11.5,5.3)))
 check(not h.covered(m.avatar.position) and m.nearby_travel_staff()==null,"actual exit")
 print("PASS V69 hall ",hz," Hz ",checks," checks ",walked," m actual touch")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
