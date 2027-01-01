extends SceneTree
## Independent integration regression: physical touch movement and real time.
## Only the prior health exposure is seeded, and inaccessible meteor phase combinations
## are explicitly injected for cross-priority checks; no claim of physical Android FPS.
var m
var i
var hz:=60
var checks:=0
var walked:=0.0
var last:=Vector2.ZERO
var path:=""
var mode:="health"
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if args.size()>0:hz=clampi(int(args[0]),30,60)
 if args.size()>1:mode=args[1]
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
func horizontal(n:Node3D)->Vector2:return Vector2(n.global_position.x,n.global_position.z)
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
func tap_btn(b:Button,cancelled:=false):
 check(b.visible and not b.disabled,"visible enabled button "+b.text)
 var p:=b.get_global_rect().get_center()
 touch(22,p,true);await frames(1);touch(22,p,false,cancelled);await frames(2)
func tap(title:String,cancelled:=false):
 check(m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title,"correct contextual button "+title+" got "+m.offer_btn.text)
 await tap_btn(m.offer_btn,cancelled)
func wait_state(c:Callable,max_time:float,reason:String):
 for k in range(ceili(max_time*hz)):
  if c.call():return
  await frames(1)
 check(c.call(),reason)
func no_countdown(reason:String,require_notice:=true):
 var remaining:float=i.remaining
 var elapsed:float=i.phase_elapsed
 var ally:CharacterBody3D=i.volunteer
 check(is_instance_valid(ally),"first volunteer still exists")
 var helper:CharacterBody3D=i.support
 var helper_origin:Vector2=horizontal(helper) if is_instance_valid(helper) else Vector2.ZERO
 var origin:=horizontal(ally)
 var timeout:=hz*2
 for k in range(timeout):
  check(i.phase=="active" and is_equal_approx(i.remaining,remaining) and is_equal_approx(i.phase_elapsed,elapsed),reason+": accepted timer frozen")
  check(is_instance_valid(ally) and horizontal(ally).distance_to(origin)<.12,reason+": volunteer does not advance")
  if is_instance_valid(helper):check(horizontal(helper).distance_to(helper_origin)<.12,reason+": second volunteer does not advance")
  await frames(1)
 check(i.phase=="active" and is_equal_approx(i.remaining,remaining) and is_equal_approx(i.phase_elapsed,elapsed),reason+": timer unchanged after pause")
 check(not require_notice or m.hud.text.to_lower().contains("defensa en pausa"),reason+": clear pause notice, HUD="+m.hud.text)
func resumes(reason:String):
 var remaining:float=i.remaining
 await frames(hz)
 check(i.phase=="active" and absf(remaining-i.remaining-1.)<.06,reason+": timer resumes exactly one second, remaining="+str(i.remaining))
 check(m.hud.text.contains("Defensa") and not m.hud.text.to_lower().contains("en pausa"),reason+": active defense timer restored")
func layouts(reason:String):
 var h:Control=m.touch_hud
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,5,980,590)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1]);m.sync_quality_layout();m.refresh_hud();await frames(2)
  check(h.status.is_visible_in_tree() and pair[1].encloses(h.status.get_global_rect()),reason+": safe-area status visible")
  var line_count:int=h.status.get_line_count()
  var visible:int=h.status.get_visible_line_count()
  var line_height:int=h.status.get_line_height()
  print("LAYOUT ",reason," ",pair[0]," lines ",line_count," visible ",visible," line_height ",line_height," label ",h.status.size," panel ",h.status_panel.size," text ",h.status.text.replace("\n"," | "))
  check(line_count==visible,reason+": all label lines visible")
  check(h.status_panel.encloses(h.status.get_global_rect()),reason+": status label inside its background")
  check(not h.status.get_global_rect().intersects(m.quality.panel.get_global_rect()),reason+": no status/settings overlap")
  check(not h.status.get_global_rect().intersects(m.phone.open_button.get_global_rect()),reason+": no status/phone overlap")
  if m.offer_btn.visible:check(pair[1].encloses(m.offer_btn.get_global_rect()) and h.button_at(m.offer_btn.get_global_rect().get_center())==m.offer_btn,reason+": actual primary action reachable")
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();m.refresh_hud();await frames(2)
func initial_approach(dispatch:=false):
 await walk(Vector2(0,25.96))
 await walk(Vector2(0,40))
 if dispatch:
  await tap_btn(m.phone.open_button)
  await tap_btn(m.phone.medical_button)
  check(m.emergency.phase=="responding" and m.emergency.dispatch_count==1,"real fictional emergency request at supported medical rendezvous")
  await tap_btn(m.phone.close_button)
 await walk(Vector2(0,45))
 await walk(Vector2(-10,45))
 await walk(i.RALLY+Vector2(0,-.65))
 await wait_state(func():return i.phase=="alert" and i.ready_action()=="join",70.0,"optional approach")
 await tap("Unirse a la defensa")
 check(i.phase=="active" and i.completed==0 and i.attempts==1,"voluntary real touch join")
func no_change(s:Dictionary,b:PackedByteArray,bak:PackedByteArray,reason:String):
 check(m.pilot_state.state==s and FileAccess.get_file_as_bytes(path)==b and FileAccess.get_file_as_bytes(path+".bak")==bak,reason)
func snapshot_save()->Array:
 var s:Dictionary=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(s,m.pilot_state.validate_snapshot),"isolated synthetic fixture saved")
 return [s,FileAccess.get_file_as_bytes(path),FileAccess.get_file_as_bytes(path+".bak")]
func support_wall()->StaticBody3D:
 var a:Vector2=i.SUPPORT_START
 var b:Vector2=i.SUPPORT_BEACON
 var mid:Vector2=(a+b)*.5
 var wall:=StaticBody3D.new();wall.name="QAOnlyBeaconBarrier"
 var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new()
 shape.size=Vector3(.26,2.8,2.4);collision.shape=shape;wall.add_child(collision)
 wall.collision_layer=1;wall.collision_mask=0;m.world.add_child(wall)
 wall.global_position=Vector3(mid.x,m.expansion.ground_height(mid.x,mid.y)+1.0,mid.y)
 var d:=b-a;wall.rotation.y=atan2(-d.y,d.x)
 await frames(3)
 return wall
func support_checks(b:Array):
 check(not i.support_recruited and i.support==null and not i.support_ready,"no automatic or required second volunteer")
 await walk(i.SUPPORT_INVITE+Vector2(.8,0))
 await tap("Convocar a Lior",true)
 check(i.support==null and not i.support_recruited,"canceled touch never recruits")
 var wall:StaticBody3D=await support_wall()
 await tap("Convocar a Lior")
 var helper:CharacterBody3D=i.support
 check(is_instance_valid(helper) and helper.citizen_name=="Lior" and helper.support_role and i.support_recruited and not i.support_ready,"specific physical volunteer joins with user consent")
 check(helper!=i.volunteer and helper.art.role!="visitor" and helper.target==i.SUPPORT_BEACON,"distinct model and civilian role")
 check(not i.ready_action()=="recruit" and i.interact().is_empty(),"duplicate recruitment refused")
 var previous:=horizontal(helper)
 var metres:=0.0
 for k in range(3*hz):
  await frames(1)
  metres+=previous.distance_to(horizontal(helper))
  check(previous.distance_to(horizontal(helper))<.18,"continuous Lior horizontal motion")
  previous=horizontal(helper)
  check(not i.support_ready and absf(i.remaining-(i.DEFENSE_LIMIT-i.phase_elapsed))<.05,"physical barrier prevents bonus")
 check(helper.is_on_floor() and previous.distance_to(i.SUPPORT_BEACON)>.6,"Lior remains grounded and not at beacon behind barrier")
 # Paused by actual phone modal, both actor positions and remaining must remain fixed.
 await tap_btn(m.phone.open_button);await frames(3)
 await no_countdown("phone pause with both volunteers",false)
 await tap_btn(m.phone.close_button);await frames(3)
 # Remove precisely the temporary obstruction; verify arrival causes precisely one bonus.
 wall.queue_free();await frames(3)
 await wait_state(func():return i.support_ready,10.0,"Lior reaches real beacon once obstacle removed")
 check(helper.arrived() and helper.is_on_floor() and horizontal(helper).distance_to(i.SUPPORT_BEACON)<=helper.ARRIVE,"support requires grounded goal")
 check(helper.travelled>1.5 and i.support_travelled>=helper.travelled-.1,"actual support route length")
 check(absf(i.remaining-(i.DEFENSE_LIMIT+i.SUPPORT_BONUS-i.phase_elapsed))<.05 and i.SUPPORT_BONUS==8.0,"exact once-only +8 seconds at physical beacon")
 var remaining:float=i.remaining
 await frames(hz)
 check(absf(remaining-i.remaining-1.)<.06,"bonus not repeated")
 check(i.support_beacon_marker.is_visible_in_tree() and i.labels[5].text.contains("+8 s"),"physical feedback")
 await layouts("active with support")
 await walk(i.RUNES[0]+Vector2(.8,0));await tap("Sellar eco 1")
 await walk(i.RUNES[1]+Vector2(.75,0));await tap("Sellar eco 2")
 await wait_state(func():return i.phase!="active",10.0,"defense resolved")
 check(i.phase=="success" and i.completed==1 and i.ally_ready and i.support_ready,"success preserves both original physical seals + first ally")
 check(i.volunteer==null and i.support==null and not is_instance_valid(helper),"both volunteers removed")
 no_change(b[0],b[1],b[2],"support does not mutate state/save/backup")
 await wait_state(func():return i.phase=="alert",15.0,"normal retry")
 await walk(i.RALLY+Vector2(0,-.65));await tap("Unirse a la defensa")
 check(i.support==null and not i.support_ready and not i.support_recruited and absf(i.remaining+i.phase_elapsed-24)<.05,"fresh attempt does not persist +8 seconds")
 await tap("Abandonar defensa")
 check(i.phase=="aborted" and i.attempts==2 and i.completed==1,"fresh attempt cancel")
 no_change(b[0],b[1],b[2],"retry/cancel unchanged saved bytes")
 print("LIOR physical route sampled first segment ",metres,"m")
func run():
 path="user://v60-overlap-"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 last=pos();await frames(hz)
 i=m.incursion
 var b:=snapshot_save()
 await initial_approach(mode=="emergency")
 if mode=="emergency":
  await no_countdown("ongoing actual Nara emergency")
  check(m.hud.text.contains("Nara") or m.hud.text.contains("Médic") or m.hud.text.contains("Ambulancia"),"ongoing emergency remains advertised")
  await layouts("emergency pause")
  # Cancel must remain possible at rally even if mission clock is paused.
  await tap("Abandonar defensa")
  check(i.phase=="aborted" and i.volunteer==null,"can explicitly abandon while higher priority prevents other actions")
  no_change(b[0],b[1],b[2],"emergency/abandon do not write ledger")
 elif mode=="support":
  await support_checks(b)
 elif mode=="health":
  check(m.pilot_state.health_exposure("player",150.0,1.0,true,false),"seed valid prior exposure through ledger API")
  await frames(3)
  await no_countdown("health fatigue")
  check(m.hud.text.contains("Salud 72%"),"health warning remains visible")
  await layouts("health pause")
  var before_hidden_move:float=i.remaining
  await walk(i.RUNES[0]+Vector2(.8,0))
  check(i.ready_action().is_empty() and i.interact().is_empty() and not i.sealed[0] and not m.offer_btn.text.begins_with("Sellar eco") and is_equal_approx(i.remaining,before_hidden_move),"paused state prevents new hidden objective action while walking")
  # Actual travel to clinic while paused. A synthetic ledger treatment is not used.
  await walk(Vector2(-10,45));await walk(Vector2(0,45));await walk(Vector2(0,33.3));await walk(Vector2(8.65,33.3))
  await tap("Recibir atención")
  check(m.pilot_state.health_condition()=="well","physical clinic treatment")
  await no_countdown("healthy but distant")
  check(m.hud.text.contains("Umbral") or m.hud.text.contains("Regresa"),"distance pause gives destination")
  await walk(Vector2(0,33.3));await walk(Vector2(0,45));await walk(Vector2(-10,45));await walk(i.RALLY+Vector2(0,-.65))
  check(i.phase=="active","still accepted after health trip")
  await resumes("near return after real medical care")
  # Synthetic distant meteor phase: physically both venues cannot normally overlap.
  var meteor=m.meteorite
  check(meteor.phase=="idle","meteorite baseline untouched")
  meteor.set_physics_process(false)
  for phase in ["warning","falling","waiting_clear","impact"]:
   meteor.phase=phase
   await frames(3)
   await no_countdown("synthetic meteor phase "+phase)
   check(m.hud.text.to_lower().contains("meteorito") or m.hud.text.contains("Impacto"),"meteor priority remains visible")
  meteor.phase="idle";meteor.set_physics_process(true)
  await frames(3)
  await resumes("meteor priority cleared")
  m.quality.set_menu_open(true);m.refresh_hud();await frames(3)
  await no_countdown("quality modal",false)
  m.quality.set_menu_open(false);await frames(3)
  await resumes("quality modal closed")
  await tap_btn(m.phone.open_button);await frames(3)
  await no_countdown("phone modal",false)
  await tap_btn(m.phone.close_button);await frames(3)
  await resumes("phone modal closed")
  m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT);await frames(3)
  await no_countdown("background focus",false)
  m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames(3)
  await resumes("foreground returned")
  check(i.completed==0 and m.pilot_state.state.credits==180 and m.pilot_state.state.xp==0,"no fabricated success/rewards while paused")
 print("PASS V60 overlap ",mode," ",hz," Hz ",checks," checks, ",walked,"m actual touch; headless not handset FPS")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
