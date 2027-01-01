extends SceneTree
## Independent actual app-startup and touchscreen lifecycle. No direct host entry/exit,
## no game mutation except preparing a valid isolated garden save at startup.
## Fixed simulation clock is not physical phone FPS.
var host
var mode:="host"
var m
var demo
var enc
var hud
var hz:=60
var checks:=0
var walked:=0.0
var arena_walked:=0.0
var path:String
var parked:Dictionary
var original_id:int
var initial_inputs:Dictionary
var main_viewport:Viewport
var initial_resize:Array=[]
func _initialize():
 var a:=OS.get_cmdline_user_args()
 if not a.is_empty():hz=clampi(int(a[0]),30,60)
 if a.size()>1:mode=a[1]
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String)->bool:
 checks+=1
 if not ok:
  push_error(msg)
  quit(1)
  assert(ok,msg)
 return ok
func wait_frames(n:int):
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,pressed:bool,canceled:bool=false):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled;root.push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d;root.push_input(e,true)
func key(code:Key,pressed:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;Input.parse_input_event(e);Input.flush_buffered_events()
func tap(b:Button,i:=9,cancelled:=false):
 check(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"actual visible enabled button "+b.text)
 var p:Vector2=b.get_global_rect().get_center();touch(i,p,true);touch(i,p,false,cancelled)
func pos(n:Node3D)->Vector2:return Vector2(n.position.x,n.position.z)
func walk_main(target:Vector2):
 var h:Control=m.touch_hud
 var a:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,a,true)
 var arrived:=false
 for j in range(hz*15):
  var d:=target-pos(m.avatar)
  if d.length()<.13:arrived=true;break
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.7,.4,1.)
  drag(21,a+joy,joy-previous);previous=joy
  check(m.move_id==21 and m.touch_move.length()>.12,"real Aurora joystick")
  var old:=pos(m.avatar);await physics_frame
  var delta:=old.distance_to(pos(m.avatar));walked+=delta
  check(delta<.25 and m.recovery_count==0,"continuous original main avatar")
 touch(21,a+previous,false);await wait_frames(ceili(hz*.4))
 check(arrived and m.avatar.is_on_floor() and pos(m.avatar).distance_to(target)<.30,"physical main destination "+str(target)+" at "+str(m.avatar.position))
func walk_arena(vec:Vector2,n:int):
 var a:Vector2=hud.idle_center
 touch(22,a,true);drag(22,a+vec,vec)
 for j in range(n):
  var p:=pos(demo.avatar);await physics_frame
  var delta:=p.distance_to(pos(demo.avatar));arena_walked+=delta
  check(delta<.4,"arena avatar remains physical")
 touch(22,a+vec,false);await wait_frames(ceili(hz*.18))
func resize_signature()->Array:
 var result:Array=[]
 for c in root.size_changed.get_connections():
  var cb:Callable=c.callable
  if cb.get_object() in [m,m.touch_hud]:result.append(str(cb.get_method())+":"+str(c.flags))
 result.sort()
 return result
func map_signature()->Dictionary:
 var d:Dictionary={}
 for a in InputMap.get_actions():
  var arr:Array=[]
  for ev in InputMap.action_get_events(a):arr.append(ev.as_text())
  d[a]=arr
 return d
func state_snapshot()->Dictionary:
 var people:Array=[]
 for n in m.plaza_life.members:people.append([n.position,n.velocity,n.phase,n.travelled,n.duty])
 return {"main_id":m.get_instance_id(),"world_id":m.world.get_instance_id(),"avatar_id":m.avatar.get_instance_id(),"resident_id":m.resident.get_instance_id(),"camera_id":m.camera.get_instance_id(),"main_children":m.get_child_count(),"avatar_pos":m.avatar.position,"yaw":m.yaw,"pitch":m.pitch,"weather":m.weather.elapsed,"weather_rain":m.weather.rain_strength,"garden_elapsed":m.garden_elapsed,"garden_rain_secs":m.garden_rain_seconds,"meteor":m.meteorite.elapsed,"meteor_phase":m.meteorite.phase,"incursion":m.incursion.phase_elapsed,"incursion_left":m.incursion.remaining,"incursion_phase":m.incursion.phase,"resident_pos":m.resident.position,"resident_phase":m.resident.phase,"plaza":people,"plaza_meetings":m.plaza_life.meetings,"plaza_elapsed":m.plaza_life.meeting_elapsed,"ledger":m.pilot_state.state.duplicate(true),"primary":FileAccess.get_file_as_bytes(path),"backup":FileAccess.get_file_as_bytes(path+".bak"),"hero_anim":m.animation_player.current_animation_position if is_instance_valid(m.animation_player) else 0.0}
func snapshot_frozen(msg:String):
 var current:=state_snapshot()
 for k in parked:check(current[k]==parked[k],msg+" exact parked state "+str(k))
func subtree_nodes(n:Node,type:String)->Array:
 var result:Array=[]
 if n.is_class(type):result.append(n)
 for c in n.get_children():result.append_array(subtree_nodes(c,type))
 return result
func verify_active_arena(msg:String):
 check(host.mode=="arena" and is_instance_valid(demo) and demo.is_inside_tree(),msg+" arena in tree")
 check(not m.is_inside_tree(),msg+" original Aurora detached")
 check(root.get_camera_3d()==demo.camera and demo.camera.current,msg+" only arena camera active")
 check(subtree_nodes(host,"WorldEnvironment").size()==1,msg+" only one active environment")
 check(subtree_nodes(host,"Camera3D").size()==1,msg+" only one active camera")
 check(subtree_nodes(host,"CanvasLayer").size()==1,msg+" only arena HUD")
 check(m.audio.suspended or not m.audio.is_inside_tree(),msg+" main audio not active")
 for p in subtree_nodes(m,"AudioStreamPlayer3D"):check(not p.playing,msg+" detached main 3D audio stopped")
 check(map_signature()==initial_inputs,msg+" InputMap unchanged")
func wait_mode(mode:String):
 for j in range(hz*5):
  if host.mode==mode:break
  await process_frame
 check(host.mode==mode,"expected app mode "+mode+" got "+str(host.mode))
func enter_arena(cancel_press:=false):
 check(host.mode=="aurora" and m.is_inside_tree(),"entrance available in Aurora")
 check(m.offer_btn.visible and m.offer_btn.text=="Entrar a arena","visible contextual arena invitation "+m.offer_btn.text)
 var before:Vector3=m.avatar.position
 if cancel_press:
  tap(m.offer_btn,13,true);await wait_frames(hz)
  check(host.mode=="aurora" and m.avatar.position.distance_to(before)<.05,"cancelled entrance touch doesn't go to arena")
 tap(m.offer_btn,13)
 await wait_mode("arena")
 demo=host.arena;enc=demo.encounter;hud=demo.hud
 await wait_frames(4)
 parked=state_snapshot()
 check(parked.main_id==original_id and before.distance_to(parked.avatar_pos)<.05,"main player exactly parked at entry")
 check(not parked.primary.is_empty() and not parked.backup.is_empty(),"real isolated save and backup exist")
 verify_active_arena("entered")
 check(enc.phase=="discovery" and enc.player_hp==100 and enc.citizen_hp==100,"fresh voluntary scene, no auto combat")
 check(hud.btn_return_aurora.is_visible_in_tree() and not hud.btn_return_aurora.disabled,"permanent actual return button immediately visible")
func return_aurora():
 check(hud.btn_return_aurora.is_visible_in_tree() and not hud.btn_return_aurora.disabled,"return action available in "+enc.phase)
 snapshot_frozen("before exiting arena")
 var old_demo_id:int=demo.get_instance_id()
 tap(hud.btn_return_aurora,19)
 await wait_mode("aurora")
 check(host.aurora==m and m.get_instance_id()==original_id and m.is_inside_tree(),"same original main restored")
 check(m.world.get_instance_id()==parked.world_id and m.avatar.get_instance_id()==parked.avatar_id and m.camera.get_instance_id()==parked.camera_id,"no recreation of world/player/camera")
 check(m.get_child_count()==parked.main_children and not is_instance_id_valid(old_demo_id),"no duplicate main children, arena freed after return")
 check(m.avatar.position.distance_to(parked.avatar_pos)<.06 and m.yaw==parked.yaw and m.pitch==parked.pitch,"original avatar and view retained")
 check(m.pilot_state.state==parked.ledger and FileAccess.get_file_as_bytes(path)==parked.primary and FileAccess.get_file_as_bytes(path+".bak")==parked.backup,"return exact economy, saves, backup")
 check(m.weather.elapsed-parked.weather<.10 and m.garden_elapsed-parked.garden_elapsed<.10,"no elapsed time credited to Aurora")
 check(root.get_camera_3d()==m.camera and m.camera.current,"main camera is current again")
 check(subtree_nodes(host,"WorldEnvironment").size()==1 and subtree_nodes(host,"Camera3D").size()==1 and subtree_nodes(host,"CanvasLayer").size()==1,"single original environment/camera/HUD restored")
 check(m.move_id<0 and m.look_id<0 and m.touch_move==Vector2.ZERO and m.touch_hud.held_actions.is_empty(),"no held arena gesture leaks to main")
 check(map_signature()==initial_inputs,"original InputMap unchanged after return")
 var size_signal:=root.size_changed
 for c in [Callable(m,"clear_touch"),Callable(m,"sync_quality_layout"),Callable(m.touch_hud,"update_layout")]:check(size_signal.is_connected(c),"viewport signal restored "+str(c))
 check(resize_signature()==initial_resize,"viewport callbacks exact and unique after return; baseline "+str(initial_resize)+" now "+str(resize_signature()))
 demo=null;enc=null;hud=null
 var weather:float=m.weather.elapsed
 await wait_frames(hz)
 check(m.weather.elapsed>weather,"weather and original simulation resumed")
 check(m.avatar.position.distance_to(parked.avatar_pos)<.08,"no phantom movement after return")
func run():
 path="user://v63-host-qa-"+str(Time.get_ticks_usec())+".save"
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 check(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID,fixture.ECHO_POINT,true,true) and fixture.plant_garden(fixture.GARDEN_ID,fixture.GARDEN_POINT,true,true),"valid real garden save seeded")
 var startup:String=ProjectSettings.get_setting("application/run/main_scene")
 check(startup=="res://scenes/aurora_app_shell.tscn","actual project startup scene is host")
 host=load(startup).instantiate();host.local_save_test_path=path;root.add_child(host)
 await wait_mode("aurora");m=host.aurora;original_id=m.get_instance_id();main_viewport=m.get_viewport();initial_inputs=map_signature();initial_resize=resize_signature();print("INITIAL resize ",initial_resize)
 check(m.camera==root.get_camera_3d() and m.pilot_state.state.garden.planted,"startup loads original saved world")
 await wait_frames(hz)
 check(host.mode=="aurora" and host.arena==null and m.is_inside_tree(),"startup no arena automatically")
 # Never invoke host APIs; walk from normal startup to portal using real native joystick.
 await walk_main(Vector2(0,26));await walk_main(Vector2(-2,26))
 if mode=="ends":
  await ends_mode()
  cleanup();return
 await enter_arena(true)
 for c in [Callable(m,"clear_touch"),Callable(m,"sync_quality_layout"),Callable(m.touch_hud,"update_layout")]:check(not root.size_changed.is_connected(c),"detached viewport callback disconnected")
 root.size_changed.emit();await wait_frames(hz*4);snapshot_frozen("discovery idle arena and garden tick suspended after resize signal")
 verify_active_arena("discovery idle")
 await return_aurora()
 # Explicit fresh consent each cycle. Cancel/decline inside demo remains local;
 # permanent return action must be visible in all phases.
 await enter_arena()
 await walk_arena(Vector2(0,-56),ceili(1.4*hz))
 check(enc.phase=="discovery" and enc.invitation_available and hud.btn_decline.visible,"actual approach to encounter invites only")
 tap(hud.btn_decline,10);await wait_frames(hz)
 check(enc.phase=="discovery" and enc.outcome=="cancelled" and host.mode=="arena","local decline is not forced return")
 snapshot_frozen("local decline")
 await return_aurora()
 await enter_arena()
 await walk_arena(Vector2(0,-56),ceili(1.4*hz))
 tap(hud.btn_accept,10);await wait_frames(ceili(hz*1.2))
 check(enc.phase=="combat","real invitation accepted into active encounter")
 tap(hud.btn_shield,11);await wait_frames(2)
 var elapsed:float=enc.encounter_time
 var shield:float=enc.shield_timer
 var hp:float=enc.citizen_hp
 var bp:Vector2=hud.btn_pulse.get_global_rect().get_center()
 touch(33,bp,true)
 host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 await wait_frames(hz*2)
 check(enc.encounter_time==elapsed and enc.shield_timer==shield and enc.citizen_hp==hp,"host focus freeze active arena")
 snapshot_frozen("focus lost while arena and main parked")
 host.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
 host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 await wait_frames(hz)
 check(enc.encounter_time==elapsed,"overlap pause holds arena")
 host.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
 var old_pulses:int=enc.pulses_fired
 touch(33,bp,false);await wait_frames(3)
 check(enc.pulses_fired==old_pulses and enc.encounter_time>elapsed,"no stale release after resume")
 # Touch return while movement and look fingers held, release them after return.
 var a:Vector2=hud.idle_center
 var look_at:Vector2=hud.safe_rect.get_center()
 touch(35,a,true);touch(36,look_at,true)
 # Let return trigger while other fingers held. Existing host may defer until
 # neutral; release after tap regardless, then assert exact parked state.
 key(KEY_W,true)
 check(Input.is_physical_key_pressed(KEY_W),"actual engine physical key state held for transition")
 tap(hud.btn_return_aurora,37);touch(35,a,false);touch(36,look_at,false)
 await wait_mode("aurora")
 check(host.aurora==m and m.is_inside_tree() and m.avatar.position.distance_to(parked.avatar_pos)<.06,"return from active combat with held touches retains original world")
 check(m.move_id<0 and m.look_id<0 and m.touch_move==Vector2.ZERO,"held movement/look cannot leak")
 check(m.pilot_state.state==parked.ledger and FileAccess.get_file_as_bytes(path)==parked.primary and FileAccess.get_file_as_bytes(path+".bak")==parked.backup,"active combat return preserves exact saved state")
 check(root.get_camera_3d()==m.camera and subtree_nodes(host,"Camera3D").size()==1,"arena removed after active exit")
 check(m.arena_input_locked,"main input neutral latch remains while physical key held")
 await wait_frames(hz)
 check(m.arena_input_locked and m.avatar.position.distance_to(parked.avatar_pos)<.08,"held physical movement key does not leak to restored Aurora")
 key(KEY_W,false);await wait_frames(6)
 check(not m.arena_input_locked and not Input.is_physical_key_pressed(KEY_W),"neutral key release restores controls")
 await wait_frames(hz)
 check(m.avatar.position.distance_to(parked.avatar_pos)<.08 and m.weather.elapsed>parked.weather,"normal exploration resumes without phantom input")
 print("PASS V63 actual host ",hz," Hz ",checks," checks; Aurora walked ",walked,"m; arena walked ",arena_walked,"m; three full round trips; no handset FPS/raster")
 cleanup()
func cleanup():
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)

func aim(target:Vector3):
 var d:Vector3=target-demo.avatar.global_position
 var yaw_target:float=atan2(-d.x,-d.z)
 var diff:float=wrapf(yaw_target-demo.yaw,-PI,PI)
 var cp:Vector2=hud.safe_rect.position+hud.safe_rect.size*Vector2(.49,.55)
 touch(41,cp,true)
 var cur:=cp
 for i in range(6):
  var delta:=Vector2(clampf(-diff/.0055/6,-90,90),0)
  cur+=delta;drag(41,cur,delta)
 touch(41,cur,false)
func valid_layout(phase:String):
 var saved:Vector2=hud.size
 var rect:Rect2=hud.safe_rect
 for v in [Vector2(640,360),Vector2(740,360),Vector2(844,390),Vector2(1280,720),Vector2(390,780),Vector2(320,650)]:
  var safe:=Rect2(Vector2(10,5),v-Vector2(20,10))
  hud.apply_layout(v,safe)
  var b:Button=hud.btn_return_aurora;var r:=b.get_global_rect()
  check(b.visible and safe.grow(.01).encloses(r) and r.size.y>=40.0,phase+" return fits usable zone "+str(v)+" rect="+str(r))
  check(hud.button_at(r.get_center())==b,phase+" return center routed correctly")
  for panel in [hud.vitals_panel,hud.mission_panel,hud.invite_panel,hud.outcome_panel]:
   if panel.is_visible_in_tree():check(not r.intersects(panel.get_global_rect()),phase+" return unobscured by "+str(panel.name)+" at "+str(v))
  check(not r.intersects(hud.joystick_rect()),phase+" return avoids idle joystick")
  for node in hud.tracked_buttons:
   if node==b or not node.is_visible_in_tree():continue
   check(not r.intersects(node.get_global_rect()),phase+" return distinct from "+node.text+" at "+str(v))
 hud.apply_layout(saved,rect)
func ends_mode():
 await enter_arena();valid_layout("discovery")
 # Small real input scenario, adapted from independently reviewed PR47 touch
 # route; all health and outcomes are driven by real inputs in the host.
 await walk_arena(Vector2(0,-56),ceili(1.4*hz))
 check(enc.phase=="discovery" and enc.invitation_available,"victory mode actual invitation")
 valid_layout("invitation")
 tap(hud.btn_accept,42);await wait_frames(ceili(hz*1.2))
 check(enc.phase=="combat","actual acceptance in victory mode")
 valid_layout("combat")
 var shield_used:=false
 var dash_used:=false
 var joy:Vector2=hud.idle_center
 var previous:=Vector2.ZERO
 touch(43,joy,true)
 for step:int in range(hz*45):
  if enc.phase in ["victory","defeat"]:break
  if enc.phase=="combat" and step%maxi(1,int(hz/10))==0:
   var t:CharacterBody3D=enc.kael if enc.kael.state!="defeated" else enc.vesper
   aim(t.global_position)
   var here:Vector3=demo.avatar.global_position
   var desired:Vector3=enc.to_global(Vector3(-2.2 if t==enc.kael else 2.4,.08,2.8))
   var move:Vector3=desired-here;move.y=0
   var local:Vector3=move.rotated(Vector3.UP,-demo.camera_rig.smoothed_yaw)
   var j:Vector2=Vector2(local.x,local.z).limit_length(1.0)*hud.joystick_radius*1.2 if move.length()>.35 else Vector2.ZERO
   drag(43,joy+j,j-previous);previous=j
   if enc.shield_cd<=0 and enc.player_energy>=enc.SHIELD_COST and (enc.kael.telegraph_active or enc.vesper.telegraph_active or not shield_used):
    tap(hud.btn_shield,44);shield_used=true
   if not dash_used and enc.dash_cd<=0 and enc.player_energy>=enc.DASH_COST and enc.shield_timer<=0:
    tap(hud.btn_dash,45);dash_used=true
   if enc.pulse_cd<=0 and enc.player_energy>=enc.PULSE_COST:
    var origin:Vector3=demo.avatar.global_position+Vector3.UP*1.15
    if not enc._segment_hits_obstacle(origin,t.global_position+Vector3.UP*1.15):tap(hud.btn_pulse,46)
  var old:=pos(demo.avatar);await physics_frame
  var movement:=old.distance_to(pos(demo.avatar));arena_walked+=movement
  check(movement<.4,"combat actual continuous movement")
 touch(43,joy+previous,false);await wait_frames(5)
 check(enc.phase=="victory" and enc.hits_landed>=8 and enc.shields_used>0 and enc.dashes_used>0,"actual touch victory "+str(enc.phase))
 valid_layout("victory")
 await return_aurora()
 await enter_arena()
 await walk_arena(Vector2(0,-56),ceili(1.4*hz))
 tap(hud.btn_accept,42);await wait_frames(ceili(hz*1.2))
 check(enc.phase=="combat","actual defeat mode start")
 for j in range(hz*90):
  if enc.phase in ["victory","defeat"]:break
  await physics_frame
 check(enc.phase=="defeat","actual unprotected encounter runs to defeat")
 valid_layout("defeat")
 await return_aurora()
 print("PASS V63 host outcome paths ",hz," Hz ",checks," checks; Aurora walked ",walked,"m, combat walked ",arena_walked,"m; victory and defeat via real touches, no phone FPS/raster")
