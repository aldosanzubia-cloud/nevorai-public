extends SceneTree
const Emergency=preload("res://scripts/aurora_emergency.gd")
var m
var medic
var eligible:=false
var applied:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func can_aid(responder:Node3D)->bool:
 return eligible and responder==medic and medic.is_on_floor() and medic.player_distance()<=1.8
func apply_aid(responder:Node3D)->bool:
 if not can_aid(responder):return false
 eligible=false;applied+=1;return true
func frame():
 var old:Vector3=medic.position
 await physics_frame
 check(medic.position.distance_to(old)<.16,"continuous responder movement; no teleport")
 check(medic.position.y > -1.0 and m.recovery_count==0,"physical ground and no avatar recovery")
func frames(count:int):
 for i in range(count):await frame()
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r;m.get_viewport().push_input(e,true)
func walk(dir:Vector2,stop:Callable,limit:int=1700):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82);var r:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+r,r)
 check(m.move_id==12,"real joystick input")
 var got:=false
 for i in range(limit):
  await frame()
  if stop.call():got=true;break
 touch(12,p+r,false);await frames(10)
 check(got and m.avatar.is_on_floor(),"continuous touch route milestone")
func wait_for_phase(phase:String,count:int=1300):
 for i in range(count):
  await frame()
  if medic.phase==phase:return
 check(false,"expected responder phase "+phase+" got "+medic.phase)
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://emergency-v12-test-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 if "emergency" in m and is_instance_valid(m.emergency):
  medic=m.emergency
  medic.health_can_aid=Callable(self,"can_aid")
  medic.health_aid=Callable(self,"apply_aid")
 else:
  medic=Emergency.new();medic.setup(m.avatar,m.expansion,Callable(self,"can_aid"),Callable(self,"apply_aid"))
  m.world.add_child(medic)
 await frames(30)
 var initial_credits:int=m.pilot_state.state.credits
 check(medic.phase=="idle" and medic.position.distance_to(Vector3(4,medic.position.y,37.4))<.15,"station")
 check(medic.dispatch().contains("Acércate") and medic.dispatch_count==0,"out-of-coverage actionable return")
 # Go to clinic rendezvous with touchscreen joystick only.
 await walk(Vector2(0,1),func():return m.avatar.position.x<=2.7)
 await walk(Vector2(1,0),func():return m.avatar.position.z>=31.5)
 check(medic.dispatch().contains("recibida") and medic.phase=="responding","healthy discovery dispatch")
 check(medic.dispatch().contains("activo") and medic.dispatch_count==1,"duplicate prevented")
 await wait_for_phase("waiting")
 check(medic.rendezvous_ready() and not medic.aid_ready() and applied==0,"healthy arrival without fake treatment")
 check(medic.accept_aid().contains("No hay") and applied==0,"no healthy side effect")
 eligible=true
 check(medic.aid_ready() and medic.accept_aid().contains("completada") and applied==1,"actual responder validates treatment once")
 check(not medic.aid_ready() and not medic.accept_aid().contains("completada") and applied==1,"duplicate treatment prevented")
 await wait_for_phase("idle")
 check(medic.horizontal().distance_to(Emergency.HOME)<.2 and medic.completed_count==1,"real return")
 # Southern rendezvous cancellation while en route then repeat and reach.
 await walk(Vector2(0,1),func():return m.avatar.position.x<=0)
 await walk(Vector2(1,0),func():return m.avatar.position.z>=41)
 check(medic.dispatch().contains("Paseo Sur") and medic.phase=="responding","second supported rendezvous")
 await frames(110)
 check(medic.cancel().contains("cancelado") and medic.phase=="returning","cancel in transit")
 await wait_for_phase("idle")
 check(medic.dispatch_count==2 and medic.completed_count==1,"cancel no grant; back to station")
 check(medic.dispatch().contains("Paseo Sur"),"new call after return")
 await wait_for_phase("waiting")
 check(medic.rendezvous_ready() and not medic.aid_ready(),"second physical arrival")
 check(medic.cancel().contains("cancelado"),"healthy departure")
 await wait_for_phase("idle")
 check(medic.dispatch_count==3 and medic.completed_count==1 and applied==1 and m.pilot_state.state.credits==initial_credits,"no hidden grant/debit")
 print("PASS responder real scene touch route, 2 sites reached, healthy check, eligible once, duplicate/cancel prevention, physical return. Model ",medic.model_triangles," triangles/",medic.model_surfaces," surfaces; markers ",medic.marker_triangles,"/",medic.marker_surfaces,"; traveled ",medic.traveled,"m. Health callbacks simulated, no real phone/FPS claims.")
 quit(0)
