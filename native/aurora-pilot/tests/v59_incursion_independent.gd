extends SceneTree
## Independent QA through the actual main viewport. Desktop headless physics, not handset FPS.
var m
var event
var mm
var ally
var hz:=60
var checks:=0
var player_meters:=0.0
var ally_meters:=0.0
var ally_samples:=0
var max_ally_step:=0.0
var monitor_ally:=false
var last_ally_pos:=Vector2.ZERO
var last_ally_grounded:=false
var path:String
var snapshot:Dictionary
var save_bytes:PackedByteArray
var backup_bytes:PackedByteArray
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,message:String):
 checks+=1
 if not ok:
  push_error(message);quit(1);assert(ok,message)
func xy(n:Node3D)->Vector2:
 return Vector2(n.global_position.x,n.global_position.z)
func touch(i:int,p:Vector2,pressed:bool,canceled:=false):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d
 m.get_viewport().push_input(e,true)
func tap_button(b:Button):
 var p:Vector2=b.get_global_rect().get_center()
 touch(22,p,true);await step();touch(22,p,false);await frames(2)
func step():
 var before:=xy(m.avatar)
 var a0:=Vector2.ZERO
 if monitor_ally and is_instance_valid(ally):
  a0=xy(ally)
  last_ally_pos=a0;last_ally_grounded=ally.is_on_floor()
 await physics_frame
 var d:=before.distance_to(xy(m.avatar));player_meters+=d
 check(d<.24 and m.recovery_count==0 and m.avatar.position.y>-1.2,"continuous actual player travel")
 if monitor_ally and is_instance_valid(ally):
  var da:=a0.distance_to(xy(ally))
  ally_meters+=da;ally_samples+=1;max_ally_step=maxf(max_ally_step,da)
  check(da<.18 and is_finite(ally.position.y) and ally.position.y>-1.2,"continuous finite ally position")
func frames(n:int):
 for i in range(n):await step()
func wait_condition(c:Callable,max_seconds:float,msg:String):
 for i in range(ceili(max_seconds*hz)):
  if c.call():return
  await step()
 check(c.call(),msg)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,anchor,true)
 var found:=false
 print("Touch walk ",target)
 for i in range(hz*40):
  var delta:=target-xy(m.avatar)
  if delta.length()<.12:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*clampf(delta.length()*1.75,.40,1.0)
  drag(21,anchor+d,d-previous);previous=d
  check(m.move_id==21 and m.touch_move.length()>.12,"actual joystick acquired")
  await step()
 touch(21,anchor+previous,false);await frames(ceili(hz*.35))
 check(found and m.move_id<0 and m.avatar.is_on_floor() and xy(m.avatar).distance_to(target)<.30,"touch reached "+str(target)+" actual "+str(m.avatar.global_position))
func unchanged(reason:String):
 check(m.pilot_state.state==snapshot and FileAccess.get_file_as_bytes(path)==save_bytes and FileAccess.get_file_as_bytes(path+".bak")==backup_bytes,reason)
func map_check():
 if not mm.visible:return
 var r:Rect2=mm.get_global_rect()
 var t:Rect2=mm.toggle.get_global_rect()
 var h:Control=m.touch_hud
 check(h.safe_rect.encloses(r) and h.safe_rect.encloses(t) and not r.intersects(t),"minimap stays in safe rectangle")
 var occupied=[h.status_panel,h.dialogue.get_global_rect(),h.look_hint.get_global_rect(),h.move_hint.get_global_rect(),m.phone.open_button.get_global_rect(),m.quality.panel.get_global_rect()]
 for b:Button in h.tracked_buttons:
  if b!=mm.toggle and b.visible:occupied.append(b.get_global_rect())
 for a in occupied:check(not t.intersects(a) and not r.intersects(a),"no minimap overlap")
 mm.sample_now()
 check(mm.player_point.distance_to(xy(m.avatar))<.03,"minimap marker live")
func layouts():
 var h:Control=m.touch_hud
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,5,980,590)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1]);m.sync_quality_layout();m.refresh_hud();await frames(2)
  check(m.offer_btn.visible and pair[1].encloses(m.offer_btn.get_global_rect()),"visible mission action inside safe rectangle")
  check(h.button_at(m.offer_btn.get_global_rect().get_center())==m.offer_btn,"actual primary hit target")
  for b:Button in h.tracked_buttons:
   if b!=m.offer_btn and b.visible:check(not b.get_global_rect().intersects(m.offer_btn.get_global_rect()),"action does not obscure other button")
  map_check()
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();m.refresh_hud();await frames(2)
func ray_block_between(point:Vector2):
 var p:Vector3=m.avatar.global_position
 var y:float=m.expansion.ground_height(point.x,point.y)
 var q:=Vector3(point.x,y,point.y)
 var wall:=StaticBody3D.new();wall.name="TemporaryQAOpaqueFixture"
 var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new()
 shape.size=Vector3(.28,2.8,1.6);collision.shape=shape;wall.add_child(collision)
 wall.collision_layer=1;wall.collision_mask=0
 m.world.add_child(wall)
 wall.global_position=(p+q)*.5+Vector3.UP*1.0
 var direction:Vector3=q-p
 wall.rotation.y=atan2(-direction.z,direction.x)
 await frames(3)
 return wall
func block_ally_route():
 var a:Vector2=event.ALLY_START
 var b:Vector2=event.ALLY_RUNE
 var mid:Vector2=(a+b)*.5
 var wall:=StaticBody3D.new();wall.name="TemporaryQAAllyFixture"
 var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new()
 shape.size=Vector3(.30,2.8,2.4);collision.shape=shape;wall.add_child(collision)
 wall.collision_layer=1;wall.collision_mask=0;m.world.add_child(wall)
 wall.global_position=Vector3(mid.x,m.expansion.ground_height(mid.x,mid.y)+1.0,mid.y)
 var d:=b-a;wall.rotation.y=atan2(-d.y,d.x)
 await frames(3)
 return wall
func available(expected:String):
 return m.offer_btn.visible and m.offer_btn.text==expected and not m.offer_btn.disabled
func wait_join():
 await wait_condition(func():return event.phase=="alert" and event.ready_action()=="join" and available("Unirse a la defensa"),82,"active warning and actual join affordance")
func old_key_state():
 unchanged("incursion leaves exact current and backup save bytes intact")
func join():
 await wait_join()
 await tap_button(m.offer_btn)
 check(event.phase=="active" and event.remaining>0 and event.attempts>0,"actual contextual touch starts optional defense")
 check(event.sealed==[false,false] and not event.ally_ready,"no rune pre-sealed on start")
 ally=event.volunteer
 check(is_instance_valid(ally) and ally is CharacterBody3D,"actual volunteer physical character exists")
 monitor_ally=true
func run():
 path="user://v59_incursion_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 await frames(hz)
 event=m.get("incursion");mm=m.minimap
 check(is_instance_valid(event),"incursion integrated into main scene")
 check(event.phase=="idle" and event.completed==0 and event.attempts==0 and not event.display_root.visible,"new save begins outside optional event")
 snapshot=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(snapshot,m.pilot_state.validate_snapshot),"create synthetic save fixture")
 save_bytes=FileAccess.get_file_as_bytes(path);backup_bytes=FileAccess.get_file_as_bytes(path+".bak")
 check(not save_bytes.is_empty(),"valid persisted baseline")
 check(event.ready_action().is_empty() and not available("Unirse a la defensa"),"remote idle player not forced to join")
 # Observe automatic launch from idle. Ignoring must never start a challenge, mutate save,
 # or make player travel impossible; old traversal still available.
 await wait_condition(func():return event.phase=="alert",12,"automatic world alert without player opt-in")
 check(event.completed==0 and event.attempts==0 and event.ready_action().is_empty() and not event.display_root.visible,"distant alert has no forced challenge or additional rendered art")
 check(not is_instance_valid(event.volunteer),"no active responder before consent")
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 check(event.attempts==0 and m.recovery_count==0,"free exploration during unattended warning")
 await wait_condition(func():return event.phase=="ignored",60,"unattended event expires normally")
 check(event.completed==0 and event.attempts==0 and event.ignored==1 and not is_instance_valid(event.volunteer) and not event.display_root.visible,"ignore has no mission reward or actor and dismisses visual alert")
 old_key_state()
 # Approach independently using real continuous touch on old corridor.
 await walk(Vector2(-11.7,49))
 await walk(event.RALLY+Vector2(0,1.13))
 await wait_join()
 check(event.remaining>0 and event.attempts==0 and event.completed==0,"join remains optional")
 check(event.display_root.visible and event.projection.is_visible_in_tree() and event.rally_marker.is_visible_in_tree(),"nearby optional warning represented by physical UI")
 for n in event.rune_markers:check(not n.is_visible_in_tree(),"inactive seal markers not advertised")
 # Introduce a temporary opaque QA fixture to deny line of sight without touching gameplay source.
 var blocked_wall=await ray_block_between(event.RALLY)
 check(event.ready_action().is_empty(),"nearby rally obstructed by opaque body; no through-wall interaction")
 check(not available("Unirse a la defensa"),"blocked action hidden")
 blocked_wall.queue_free();await frames(3)
 check(event.ready_action()=="join","removing obstacle restores valid action")
 # All normal handset layout breakpoints and cancellation paths.
 await layouts()
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(24,p,true);touch(24,p,false,true);await frames(2)
 check(event.phase=="alert" and event.attempts==0,"cancel touch never auto-joins")
 touch(24,p,true);m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT);m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);touch(24,p,false);await frames(2)
 check(event.phase=="alert" and event.attempts==0,"stale release after focus cannot join")
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var look:Vector2=mm.get_global_rect().get_center()
 touch(0,anchor,true);touch(1,look,true);drag(1,look+Vector2(10,0),Vector2(10,0))
 check(m.move_id==0 and m.look_id==1,"movement and look independently held before join")
 p=m.offer_btn.get_global_rect().get_center();touch(2,p,true);touch(2,p,false);await frames(2)
 check(event.phase=="active" and event.attempts==1 and event.completed==0 and m.move_id==0 and m.look_id==1,"third-finger action accepted once, other touches preserved")
 touch(0,anchor,false);touch(1,look+Vector2(10,0),false)
 var mouse:=InputEventMouseButton.new();mouse.device=InputEvent.DEVICE_ID_EMULATION;mouse.button_index=MOUSE_BUTTON_LEFT;mouse.position=p;mouse.pressed=true;m.get_viewport().push_input(mouse,true);mouse.pressed=false;m.get_viewport().push_input(mouse,true);await frames(2)
 check(event.phase=="active" and event.attempts==1,"emulated mouse never double-activates or cancels")
 ally=event.volunteer
 check(is_instance_valid(ally) and ally is CharacterBody3D,"one actual volunteer joined")
 monitor_ally=true
 check(event.sealed==[false,false] and not event.ally_ready,"no player or ally automatic initial seal")
 var active_time:float=event.remaining
 var ally_position:=xy(ally)
 m.quality.set_menu_open(true);m.refresh_hud();await frames(hz)
 check(event.phase=="active" and is_equal_approx(event.remaining,active_time) and xy(ally).distance_to(ally_position)<.13 and not mm.visible,"quality menu freezes local timer and ally")
 check(event.ready_action().is_empty(),"quality menu blocks actions")
 m.quality.set_menu_open(false);m.refresh_hud();await frames(2)
 check(mm.visible,"minimap preference resumes")
 active_time=event.remaining;ally_position=xy(ally)
 m.phone.open();await frames(hz)
 check(event.phase=="active" and is_equal_approx(event.remaining,active_time) and xy(ally).distance_to(ally_position)<.13 and not mm.visible,"phone modal freezes event")
 check(event.ready_action().is_empty(),"phone blocks actions")
 m.phone.close();await frames(2)
 active_time=event.remaining;ally_position=xy(ally)
 m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT);await frames(hz)
 check(event.phase=="active" and is_equal_approx(event.remaining,active_time) and xy(ally).distance_to(ally_position)<.13,"focus loss freezes timer and ally")
 check(event.ready_action().is_empty(),"background focus blocks actions")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames(3)
 check(event.remaining<active_time and mm.visible,"foreground resumes event")
 # Failure while at rally despite autonomous ally readiness; no elapsed fake success.
 monitor_ally=false
 await wait_condition(func():return event.phase=="failed",26,"timeout occurs when player does not seal nodes")
 check(event.completed==0 and event.attempts==1 and not is_instance_valid(event.volunteer),"timeout does not count success or leave temporary ally")
 old_key_state()
 await join()
 check(event.attempts==2 and available("Abandonar defensa"),"can retry and abandon voluntarily at rally")
 monitor_ally=false
 await tap_button(m.offer_btn)
 check(event.phase=="aborted" and event.completed==0 and event.attempts==2 and not is_instance_valid(event.volunteer),"explicit cancel removes event actor")
 old_key_state()
 await join()
 check(event.attempts==3,"second retry starts independently")
 for n in event.rune_markers:check(n.is_visible_in_tree(),"active seal markers visible in world")
 var original_scale:float=0.0
 var ally_wall=await block_ally_route()
 # Real action at physical nodes, not direct method calls.
 var a:Vector2=event.RUNES[0]
 var b:Vector2=event.RUNES[1]
 await walk(a+Vector2(0,1.10))
 check(event.sealed==[false,false] and event.ready_action()=="seal0" and available("Sellar eco 1"),"grounded approach alone does not seal rune 1")
 blocked_wall=await ray_block_between(a)
 check(event.ready_action().is_empty() and not available("Sellar eco 1") and event.sealed==[false,false],"blocked rune cannot be sealed through wall")
 blocked_wall.queue_free();await frames(3)
 check(event.ready_action()=="seal0" and available("Sellar eco 1"),"clear ray restores rune action")
 p=m.offer_btn.get_global_rect().get_center();touch(24,p,true);touch(24,p,false,true);await frames(2)
 check(event.sealed==[false,false],"cancelled rune touch has no effect")
 original_scale=event.projection.scale.x
 check(original_scale>.95,"unsealed physical projection reaches full scale before contact")
 await tap_button(m.offer_btn)
 check(event.phase=="active" and event.sealed==[true,false] and event.completed==0,"first genuine touch marks only rune 1")
 check(event.labels[1].text.contains("ACTIVO") and not event.labels[2].text.contains("ACTIVO"),"physical marker communicates exact rune status")
 check(event.ready_action()!="seal0","cannot double count specific rune")
 await walk(b+Vector2(0,1.10))
 check(event.phase=="active" and event.ready_action()=="seal1" and available("Sellar eco 2"),"physical touch route reaches other rune")
 print("Projection scale initial ",original_scale," first seal ",event.projection.scale.x)
 check(event.projection.scale.x<original_scale-.10 and event.projection.scale.x>.81,"fantasy projection visibly changes after first genuine seal")
 # A real blocker prevents Izel from reaching her station. Both player actions alone are insufficient.
 check(is_instance_valid(ally) and not event.ally_ready and xy(ally).distance_to(event.ALLY_RUNE)>.50,"temporary solid obstacle genuinely blocks volunteer")
 await tap_button(m.offer_btn);await frames(hz)
 check(event.phase=="active" and event.sealed==[true,true] and event.completed==0 and not event.ally_ready,"two real seals cannot count success while ally blocked")
 check(event.remaining>3.0,"time left to finish after physical blocker removal")
 check(event.labels[2].text.contains("ACTIVO") and not event.labels[3].text.contains("ACTIVO"),"physical cues show ally pending and both other seals active")
 print("Projection scale after second seal ",event.projection.scale.x)
 check(event.projection.scale.x<.75 and event.projection.scale.x>.69,"second genuine seal further shrinks projection smoothly")
 ally_wall.queue_free();await frames(3)
 await wait_condition(func():return event.phase=="success",7,"unblocked volunteer physically arrives and finishes mission")
 monitor_ally=false
 check(event.phase=="success" and event.completed==1 and event.attempts==3 and event.ally_ready and not is_instance_valid(event.volunteer),"actual two seals + ally cooperation complete once")
 check(not event.display_root.visible and not event.projection.is_visible_in_tree(),"completion hides physical incursion art")
 check(last_ally_grounded and last_ally_pos.distance_to(event.ALLY_RUNE)<.25 and event.ally_travelled>=event.ALLY_START.distance_to(event.ALLY_RUNE)-.3 and ally_meters>1.5 and max_ally_step<.18,"true grounded volunteer position and travelled distance before final event")
 old_key_state()
 await walk(Vector2(-11.7,49))
 await walk(Vector2(0,49))
 await walk(Vector2(15.5,49))
 check(m.recovery_count==0 and event.completed==1,"freely resume old corridor after success")
 old_key_state()
 print("PASS independent V59 incursion ",hz," Hz ",checks," checks; player ",player_meters," m; ally ",ally_meters," m, ",ally_samples," samples max step ",max_ally_step,"; one ignored warning, timeout, cancel, blocked-ally success only after physical arrival; no handset FPS")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
