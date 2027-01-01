extends SceneTree
var m
var i
var checks:=0
var walked:=0.0
var last:=Vector2.ZERO
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func touch(index:int,p:Vector2,down:bool,cancelled:=false):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=down;e.canceled=cancelled
 m.get_viewport().push_input(e,true)
func drag(index:int,p:Vector2,delta:Vector2):
 var e:=InputEventScreenDrag.new();e.index=index;e.position=p;e.relative=delta
 m.get_viewport().push_input(e,true)
func pos()->Vector2:return Vector2(m.avatar.position.x,m.avatar.position.z)
func frames(n:int):
 for k in range(n):
  await physics_frame
  var distance:=pos().distance_to(last)
  walked+=distance
  check(distance<.25 and m.recovery_count==0,"physical actual player step")
  last=pos()
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,anchor,true)
 var reached:=false
 for k in range(1200):
  var d:=target-pos()
  if d.length()<.15:reached=true;break
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var j:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.8,.4,1.0)
  drag(21,anchor+j,j-previous);previous=j
  check(m.move_id==21,"real joystick capture")
  await frames(1)
 touch(21,anchor+previous,false);await frames(15)
 check(reached and m.avatar.is_on_floor() and pos().distance_to(target)<.35,"physical target "+str(target)+" got "+str(pos()))
func tap(title:String,cancelled:=false):
 check(m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title,"correct contextual button "+title+" got "+m.offer_btn.text)
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(22,p,true);await frames(1);touch(22,p,false,cancelled);await frames(2)
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v59-incursion-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 last=pos();await frames(60)
 i=m.incursion
 check(is_instance_valid(i) and i.phase=="idle" and i.volunteer==null,"initial autonomous idle state")
 var snapshot:Dictionary=m.pilot_state.state.duplicate(true)
 check(i.interact().is_empty(),"no remote or unavailable interaction")
 await frames(60*8)
 check(i.phase=="alert" and i.attempts==0 and not i.display_root.visible,"warning occurs without player and remains distant")
 await walk(Vector2(0,25.96))
 await walk(Vector2(0,40))
 await walk(Vector2(0,45))
 await walk(Vector2(-10,45))
 await walk(i.RALLY+Vector2(0,-.65))
 await tap("Unirse a la defensa",true)
 check(i.attempts==0 and i.phase=="alert","cancelled touch cannot join")
 await tap("Unirse a la defensa")
 check(i.phase=="active" and i.attempts==1 and is_instance_valid(i.volunteer),"voluntary join exactly once")
 var volunteer:CharacterBody3D=i.volunteer
 check(volunteer.citizen_name=="Izel" and volunteer.collision_layer==4 and volunteer.collision_mask==7,"actual volunteer")
 await walk(i.RUNES[0]+Vector2(.8,0))
 await tap("Sellar eco 1")
 check(i.sealed[0] and not i.sealed[1] and i.completed==0,"one actual seal insufficient")
 await walk(i.RUNES[1]+Vector2(.75,0))
 await tap("Sellar eco 2")
 for k in range(600):
  if i.phase!="active":break
  await frames(1)
 check(i.phase=="success" and i.completed==1 and i.sealed==[true,true] and i.ally_ready and i.ally_travelled>3.0,"joint success from physical rune seals and volunteer arrival")
 check(i.volunteer==null and not is_instance_valid(volunteer),"volunteer cleanly removed on resolution")
 check(m.pilot_state.state==snapshot,"no ledger changes")
 await frames(60*13)
 check(i.phase=="alert" and i.completed==1 and i.sealed==[false,false],"optional retry resets progress")
 await walk(i.RALLY+Vector2(0,-.65))
 await tap("Unirse a la defensa")
 await tap("Abandonar defensa")
 check(i.phase=="aborted" and i.completed==1 and i.volunteer==null,"optional cancellation no forced consequence")
 check(m.pilot_state.state==snapshot,"abandon save unchanged")
 print("PASS V59 incursion ",checks," checks, ",walked," m actual touchscreen movement; physical ally and both seals, no handset FPS")
 quit(0)
