extends SceneTree
## V48 actual main scene, real touch input for walking, boarding, driving,
## braking, collision/boundary and dismount. Never teleport the actor.
var m
var hz:=60
var checks:=0
var walked:=0.0
var driven:=0.0
var max_speed:=0.0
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
 var rover_previous:Vector3=m.rover.position
 var mounted:bool=m.rover.riding
 await physics_frame
 var d:=Vector2(m.avatar.position.x-previous.x,m.avatar.position.z-previous.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2,"no recovery")
 if mounted and m.rover.riding:
  driven+=Vector2(m.rover.position.x-rover_previous.x,m.rover.position.z-rover_previous.z).length()
  max_speed=maxf(max_speed,m.rover.speed)
  check(d<.24 and m.avatar.position.distance_to(m.rover.rider_position())<.0001,"continuous passenger and vehicle motion")
  check(m.rover.speed<5.62,"bounded speed "+str(m.rover.speed))
 elif not mounted and not m.rover.riding:
  walked+=d
  check(d<.24,"continuous foot travel")
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=21;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func button_click():
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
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
func drive(direction:Vector2,seconds:float):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var local:=Vector3(direction.x,0,direction.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
 var d:=Vector2(local.x,local.z).normalized()*70.0*float(h.scale_ui)
 touch(p,true);drag(p+d,d)
 check(m.move_id==21 and m.touch_move.length()>.8,"actual driving joystick")
 await frames(roundi(hz*seconds))
 touch(p+d,false);await frames(ceili(hz*1.0))
 check(m.rover.speed<.25,"vehicle brakes on released joystick")
func run():
 var path:="user://v48_rover_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await physics_frame
 check(is_instance_valid(m.rover),"civil rover exists in actual main")
 await frames(hz)
 check(m.rover.is_on_floor() and not m.rover.riding and not m.rover.can_board(m.avatar),"parked and out-of-range")
 var ray:=PhysicsRayQueryParameters3D.create(m.rover.position+Vector3(-2,.74,0),m.rover.position+Vector3(2,.74,0),4)
 var hit:Dictionary=m.world.get_world_3d().direct_space_state.intersect_ray(ray)
 check(not hit.is_empty() and hit.collider==m.rover,"actual solid rover collision body on player collision mask")
 m.weather.set_process(false);m.weather.apply_phase(0)
 var credits:int=m.credits
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 await walk(Vector2(35,49))
 await walk(Vector2(35,48.05))
 check(m.rover.can_board(m.avatar) and m.offer_btn.visible and m.offer_btn.text=="Subir al rover","physical boarding prompt")
 var snap:Dictionary=m.pilot_state.state.duplicate(true)
 var saved:=FileAccess.get_file_as_bytes(path)
 await button_click()
 check(m.rover.riding and not m.body_visual.visible and m.avatar.collision_layer==0 and m.avatar.collision_mask==0 and not m.jump_btn.visible and m.audio.player_driving,"board with actual button")
 await frames(hz)
 check(m.offer_btn.text=="Bajar del rover" and m.arm.spring_length>=5.0,"driving HUD and camera")
 m._notification(NOTIFICATION_APPLICATION_PAUSED)
 var pause_pos:Vector3=m.rover.position
 Input.action_press("forward")
 await frames(hz)
 Input.action_release("forward")
 check(m.rover.riding and m.rover.position.distance_to(pause_pos)<.02 and m.rover_input_suspended,"focus pause suppresses driving even with held input")
 m._notification(NOTIFICATION_APPLICATION_RESUMED)
 check(not m.rover_input_suspended,"focus resume restores controls")
 var initial:Vector3=m.rover.global_position
 await drive(Vector2(1,0),1.65)
 check(m.rover.position.x>initial.x+3.0,"actual acceleration and east movement")
 var after_east:Vector3=m.rover.position
 await drive(Vector2(0,1),2.0)
 check(m.rover.position.z>after_east.z+2.0,"actual steering and south movement")
 check(driven>5.0 and max_speed>3.0,"meaningful driving")
 # Push toward the southern practice boundary; no teleport or boundary crossing.
 await drive(Vector2(0,1),3.0)
 check(m.rover.position.z<=m.rover.DRIVE_MAX.y+.10,"bounded east area")
 # Reverse safely away from the limit.
 var south:float=m.rover.position.z
 await drive(Vector2(0,-1),1.6)
 check(m.rover.position.z<south-1.0 and m.rover.can_exit(m.avatar),"reverse and safe exit")
 var parked:Vector3=m.rover.position
 check(m.offer_btn.text=="Bajar del rover" and not m.offer_btn.disabled,"exit button when stopped")
 await button_click();await frames(hz)
 check(not m.rover.riding and m.body_visual.visible and m.avatar.collision_layer==2 and m.avatar.collision_mask==5 and m.avatar.is_on_floor() and not m.audio.player_driving and m.jump_btn.visible,"restored actor and controls")
 check(m.avatar.position.distance_to(parked)<2.0 and m.rover.position.distance_to(parked)<.03,"exit adjacent to parked rover")
 check(m.credits==credits and m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==saved,"session-local driving leaves save bytes unchanged")
 print("PASS V48 native rover ",hz," Hz ",checks," checks, ",walked," m foot, ",driven," m driven, peak ",max_speed," m/s, no handset FPS")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
