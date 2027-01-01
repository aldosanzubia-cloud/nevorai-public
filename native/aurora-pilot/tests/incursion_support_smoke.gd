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
 m.local_save_test_path="user://v60-support-"+str(Time.get_ticks_usec())+".save"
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
 await tap("Unirse a la defensa")
 check(i.phase=="active" and i.attempts==1 and i.support==null and not i.support_recruited,"optional support does not spawn automatically")
 check(i.support_invite_marker.is_visible_in_tree() and not i.support_beacon_marker.is_visible_in_tree(),"only invitation marker before recruitment")
 await walk(i.SUPPORT_INVITE+Vector2(.8,0))
 await tap("Convocar a Lior",true)
 check(i.support==null and not i.support_recruited,"cancelled tap never spawns support")
 await tap("Convocar a Lior")
 var support:CharacterBody3D=i.support
 check(is_instance_valid(support) and support.citizen_name=="Lior" and support.support_role and i.support_recruited and not i.support_ready,"distinct voluntary civilian added")
 check(support.art.role=="artisan" and i.volunteer.art.role=="visitor","different original civic costumes")
 check(i.support_beacon_marker.is_visible_in_tree() and not i.support_invite_marker.is_visible_in_tree(),"beacon appears only when requested")
 check(i.ready_action()!="recruit","no repeated recruitment")
 var previous:=Vector2(support.position.x,support.position.z)
 var metres:=0.0
 for k in range(300):
  if i.support_ready:break
  await frames(1)
  var pos2:=Vector2(support.position.x,support.position.z)
  metres+=previous.distance_to(pos2)
  check(previous.distance_to(pos2)<.15,"support traverses continuously")
  previous=pos2
  if not i.support_ready:check(absf(i.remaining-(i.DEFENSE_LIMIT-i.phase_elapsed))<.04,"no bonus before physical activation")
 check(i.support_ready and i.phase=="active" and support.is_on_floor(),"support physically arrives")
 check(previous.distance_to(i.SUPPORT_BEACON)<.24 and metres>1.5 and i.support_travelled>1.5,"real support path at beacon")
 check(absf(i.remaining-(i.DEFENSE_LIMIT+i.SUPPORT_BONUS-i.phase_elapsed))<.04 and i.labels[5].text.contains("+8 s"),"exact one-time bonus and visual beacon")
 var old:float=i.remaining
 await frames(60)
 check(absf(i.remaining-old+1.0)<.04,"bonus not repeated every tick")
 # Complete the unchanged original route with both seals and Izel.
 await walk(i.RUNES[0]+Vector2(.8,0))
 await tap("Sellar eco 1")
 await walk(i.RUNES[1]+Vector2(.75,0))
 await tap("Sellar eco 2")
 for k in range(600):
  if i.phase!="active":break
  await frames(1)
 check(i.phase=="success" and i.completed==1 and i.ally_ready and i.support_ready,"original mission finishes with optional support")
 check(i.support==null and i.volunteer==null and not is_instance_valid(support),"both session-only actors removed")
 check(m.pilot_state.state==snapshot,"no resource/economy or save changes")
 await frames(60*13)
 check(i.phase=="alert" and not i.support_ready and not i.support_recruited and i.support==null,"new warning resets support state")
 await walk(i.RALLY+Vector2(0,-.65))
 await tap("Unirse a la defensa")
 check(is_equal_approx(i.remaining+i.phase_elapsed,i.DEFENSE_LIMIT),"next attempt starts at original 24 seconds")
 await tap("Abandonar defensa")
 check(i.phase=="aborted" and i.completed==1 and i.volunteer==null and i.support==null,"optional cancel no forced consequence")
 check(m.pilot_state.state==snapshot,"unchanged save after cancel")
 print("PASS V60 civilian support ",checks," checks, ",walked," m actual touchscreen player movement, ",metres," m actual support travel; +8 seconds once, no handset FPS")
 quit(0)
