extends SceneTree
## V53 touch-driven weather observer, real native scene.
var m
var hz:=60
var checks:=0
var walked:=0.0
var previous_observer:=Vector3.INF
var observer_samples:=0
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
 if is_instance_valid(m.weather_observer):
  var w:CharacterBody3D=m.weather_observer.observer
  var q:Vector3=m.observatory.to_local(w.global_position)
  check(q.x>=14.07 and q.x<=15.36 and absf(q.z-17.38)<.07 and absf(q.y-.53)<.07,"actual observer constrained route "+str(q))
  if previous_observer.is_finite():check(previous_observer.distance_to(w.global_position)<.05,"observer walks without teleport")
  previous_observer=w.global_position
  observer_samples+=1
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

func local_walk(x:float,z:float):
 var target:Vector3=m.observatory.to_global(Vector3(x,.53,z))
 await walk(Vector2(target.x,target.z))
func click_talk():
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(p,true);await physics_frame;touch(p,false);await frames(4)
func run():
 var path:="user://v53_observer_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var o=m.observatory
 var c=m.weather_observer
 check(is_instance_valid(c) and c.observer_art.loaded and c.observer_art.role=="observer","Cira exists and uses new outfit")
 check(not c.talk_ready() and c.dialogue()=="","no distant speech")
 check(c.observer_art.surfaces==2 and c.observer_art.triangle_levels==[10554,5670,2834,1360],"bounded exact role art meshes/LODs")
 check(is_equal_approx(c.observer.get_node("ObserverCapsule").shape.height,1.65) and c.observer.collision_layer==4 and c.observer.collision_mask==3,"real physical capsule")
 m.weather.set_process(false);m.weather.apply_phase(0)
 await frames(hz*13)
 check(c.travelled>2.1 and c.reached>=3,"autonomous observation route "+str(c.travelled))
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,4.0))
 await walk(Vector2(11.2,4.0))
 await local_walk(15.95,18.8)
 await local_walk(14.8,18.8)
 check(o.interaction_ready(m.avatar) and m.offer_btn.visible and m.offer_btn.text=="Consultar clima","old console unobstructed")
 await local_walk(14.8,18.24)
 await frames(hz)
 check(c.talk_ready() and m.talk_btn.visible and m.talk_btn.text=="Hablar con Cira","native HUD talk")
 var snap:Dictionary=m.pilot_state.state.duplicate(true);var bytes:=FileAccess.get_file_as_bytes(path)
 await click_talk()
 check(m.dialogue_label.text.begins_with("Cira · Despejado") and c.greetings==1,"live clear dialogue")
 m.weather.apply_phase(34)
 await frames(hz/4)
 await click_talk()
 check(m.dialogue_label.text.contains("Tormenta eléctrica") and c.greetings==2,"live storm dialogue")
 var original:int=m.quality.current_mode
 for mode in [0,1,2]:
  m.quality.set_mode(mode,false);await frames(hz/4)
  check(c.observer_art.selected_triangles==[2834,5670,10554][mode],"profile art budget")
 m.quality.set_mode(original,false)
 check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==bytes,"no dialog/quality save side effects")
 # No sustained walking while visitor is very close; cannot push through the player.
 var old:Vector3=c.observer.global_position
 await frames(hz*2)
 check(old.distance_to(c.observer.global_position)<.06,"visitor pause")
 m.weather.apply_phase(0)
 await local_walk(14.8,18.8)
 await local_walk(15.95,18.8)
 await walk(Vector2(11.2,4.0))
 check(not c.talk_ready() and not c.observer_label.visible,"no outside ghost talk")
 print("PASS V53 observer ",hz," Hz ",checks," checks, ",observer_samples," observer physics samples, ",walked," m native touch, ",c.travelled," m Cira")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
