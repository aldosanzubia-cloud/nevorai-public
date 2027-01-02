extends SceneTree
## V66 actual touch route and voluntary moving astral resonance.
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
func chase(r):
 var hud:Control=m.touch_hud
 var pad:Vector2=hud.safe_rect.position+hud.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(pad,true)
 var seen_moves:=0
 var last_target:Vector2=r.target_position()
 var last_progress:int=r.progress
 for i in range(hz*18):
  if r.phase!="active":break
  check(r.progress>=0 and r.progress<3 and r.remaining>0.0,"live challenge state")
  var target:Vector2=r.target_position()
  check(target==Vector2(r.fragment_nodes[r.progress].position.x,r.fragment_nodes[r.progress].position.z),"capture point equals visible shard")
  if r.progress==last_progress and target.distance_to(last_target)>.0001:seen_moves+=1
  last_target=target;last_progress=r.progress
  var d:=target-Vector2(m.avatar.position.x,m.avatar.position.z)
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var intent:Vector2=Vector2(local.x,local.z).normalized()*70.0*hud.scale_ui
  drag(pad+intent,intent-previous);previous=intent
  check(m.move_id==21 and m.touch_move.length()>.12,"real joystick retained")
  await step()
 touch(pad+previous,false);await frames(ceili(hz*.35))
 check(r.phase=="success" and r.progress==3 and r.wins==1 and r.remaining>0.0,"moving three fragments captured by physical traversal")
 check(seen_moves>hz*.5,"targets actually drift across multiple frames")
func run():
 var path:="user://v66_resonance_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var r=m.resonance
 check(is_instance_valid(r) and r.enabled,"resonance on pinned actual terrain")
 check(r.triangles==192 and r.surfaces==8 and r.find_children("*","CollisionObject3D",true,false).is_empty(),"limited spectral art, no collisions")
 check(r.phase=="idle" and not r.start_marker.is_visible_in_tree() and r.ready_action().is_empty(),"no forced task at spawn")
 m.weather.set_process(false);m.weather.apply_phase(0)
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,-8))
 await walk(r.START)
 check(m.offer_btn.text=="Iniciar resonancia" and m.offer_btn.visible and r.start_marker.visible,"actual optional start")
 var snap:Dictionary=m.pilot_state.state.duplicate(true);var save:=FileAccess.get_file_as_bytes(path);var backup:=FileAccess.get_file_as_bytes(path+".bak")
 await frames(hz)
 check(r.phase=="idle" and r.attempts==0,"no auto activation")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(not m.interact_primary() and r.phase=="idle","same-tick focus guard")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames(3)
 await button_click()
 check(r.phase=="active" and r.progress==0 and r.attempts==1 and m.offer_btn.text=="Cancelar resonancia","voluntary launch")
 var paused_time:float=r.remaining
 var paused_at:Vector2=r.target_position()
 m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 await frames(hz)
 check(r.remaining==paused_time and r.target_position()==paused_at and r.progress==0 and not m.interact_primary(),"focus pause exact deadline+target, stale cancel rejected")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames(3)
 await chase(r)
 check(r.start_marker.visible and r.start_label.text.begins_with("CONSTELACIÓN ENCENDIDA") and r.fragment_nodes[2].visible,"visible completion")
 print("V66 successful elapsed ",r.elapsed," s; remaining ",r.remaining)
 await walk(r.START)
 check(m.offer_btn.text=="Iniciar resonancia" and m.offer_btn.visible and r.wins==1,"retry available at start")
 await button_click()
 check(r.phase=="active" and r.attempts==2 and r.progress==0,"restarted without payout")
 await button_click()
 check(r.phase=="aborted" and r.wins==1 and r.attempts==2,"explicit cancel")
 await button_click()
 check(r.phase=="active" and r.attempts==3,"time-out attempt")
 await frames(ceili(hz*(r.LIMIT+.4)))
 check(r.phase=="failed" and r.progress==0 and r.remaining==0.0 and r.wins==1,"actual elapsed deadline, no forced persistence")
 check(m.offer_btn.text=="Iniciar resonancia","time-out offers retry")
 check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==save and FileAccess.get_file_as_bytes(path+".bak")==backup,"unchanged ledger, save and backup")
 await walk(Vector2(0,-8))
 check(r.phase=="failed" and not (m.offer_btn.visible and m.offer_btn.text=="Iniciar resonancia"),"exploration remains free")
 print("PASS V66 resonance ",hz," Hz ",checks," checks ",walked,"m actual touch")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
