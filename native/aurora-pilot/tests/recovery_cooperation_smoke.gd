extends SceneTree
var m
var i
var hz:=60
var checks:=0
var walked:=0.0
var last:=Vector2.ZERO
func _initialize():
 var a:=OS.get_cmdline_user_args()
 if a.size()>0:hz=clampi(int(a[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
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
 for k in range(hz*40):
  var d:=target-pos()
  if d.length()<.15:reached=true;break
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var j:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.8,.4,1.0)
  drag(21,anchor+j,j-previous);previous=j
  check(m.move_id==21,"real joystick capture")
  await frames(1)
 touch(21,anchor+previous,false);await frames(ceili(hz*.25))
 check(reached and m.avatar.is_on_floor() and pos().distance_to(target)<.35,"physical target "+str(target)+" got "+str(pos()))
func tap(title:String,cancelled:=false):
 check(m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title,"correct contextual button "+title+" got "+m.offer_btn.text)
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(22,p,true);await frames(1);touch(22,p,false,cancelled);await frames(2)
func wait_phase(phase:String,seconds:float):
 for k in range(ceili(seconds*hz)):
  if i.phase==phase:return
  await frames(1)
 check(i.phase==phase,"phase "+phase)
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v64-cooperation-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m);m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 last=pos();await frames(hz)
 i=m.incursion
 var r=i.recovery
 var c=i.recovery_coop
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 check(c.phase=="idle" and not is_instance_valid(c.technician),"no forced technician before repair")
 await wait_phase("ignored",60)
 check(r.stage=="damaged" and c.phase=="idle","damaged relay awaits actual repair")
 await walk(Vector2(0,25.96));await walk(Vector2(0,40));await walk(Vector2(0,49))
 await walk(Vector2(-11.7,49));await walk(Vector2(-17.7,52.65));await tap("Recoger repuestos")
 check(c.phase=="idle" and r.stage=="carrying","no technician before real handoff")
 await walk(Vector2(-20.4,53.0));await tap("Restaurar baliza")
 check(r.stage=="restored" and r.repaired==1 and c.phase=="en_route" and is_instance_valid(c.technician),"first phase completes and actual technician begins")
 check(c.ready_action().is_empty() and c.interact().is_empty(),"cannot calibrate remotely or before arrival")
 var first:=Vector2(c.technician.position.x,c.technician.position.z)
 var npc_id:int=c.technician.get_instance_id()
 var distance:=0.0
 var previous:=first
 for k in range(hz*10):
  if c.phase=="ready":break
  await frames(1)
  var current:=Vector2(c.technician.position.x,c.technician.position.z)
  var movement:=current.distance_to(previous)
  check(movement<.10,"continuous physical technician movement")
  distance+=movement;previous=current
 check(c.phase=="ready" and c.technician.arrived() and c.technician.is_on_floor(),"technician physically arrived at station")
 check(distance>3.3 and c.travelled>3.3 and c.technician.get_instance_id()==npc_id,"same actual actor walked to station")
 var before:Color=c.indicator.albedo_color
 await walk(c.SERVICE_POINT+Vector2(.65,0))
 check(c.ready_action()=="recovery_calibrate" and c.service_root.visible,"actual action at nearby pedestal")
 # Live focus/pause guard: do not wait a frame for the cached step state.
 m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(c.ready_action().is_empty() and c.interact().is_empty(),"stale action cannot calibrate after focus loss")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames(3)
 check(c.ready_action()=="recovery_calibrate","actual calibration returns after focus")
 var screen:Vector2=m.phone.open_button.get_global_rect().get_center()
 touch(22,screen,true);await frames(1);touch(22,screen,false);await frames(2)
 check(m.phone.opened and c.ready_action().is_empty() and c.interact().is_empty(),"real phone modal blocks calibration")
 screen=m.phone.close_button.get_global_rect().get_center()
 touch(22,screen,true);await frames(1);touch(22,screen,false);await frames(2)
 check(not m.phone.opened and c.ready_action()=="recovery_calibrate","close modal restores action")
 await tap("Calibrar con Sena",true)
 check(not c.calibrated and c.calibrations==0,"cancelled touch never activates station")
 await tap("Calibrar con Sena")
 check(c.phase=="calibrated" and c.calibrated and c.calibrations==1 and c.indicator.albedo_color!=before,"explicit cooperative calibration changes visible console")
 check(c.ready_action().is_empty() and c.interact().is_empty() and r.repaired==1,"no duplicate repair or calibration")
 check(c.technician.calibrated and c.technician.get_instance_id()==npc_id and m.pilot_state.state==saved,"same citizen and exact unchanged ledger")
 print("PASS V64 civic cooperation ",checks," checks, ",walked," m real touch, technician ",c.travelled," m, no handset FPS")
 quit(0)
