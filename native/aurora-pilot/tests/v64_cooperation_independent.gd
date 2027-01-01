extends SceneTree
## Independent V64 actual touchscreen cooperation, paused logistics, optional lifecycle.
## No direct gameplay-state mutation except valid save and documented synthetic blocked emergency.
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
var recovery
var inc
var coop
var last_actor:Vector3
var actor_walked:=0.0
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
 return {"main_id":m.get_instance_id(),"world_id":m.world.get_instance_id(),"avatar_id":m.avatar.get_instance_id(),"resident_id":m.resident.get_instance_id(),"camera_id":m.camera.get_instance_id(),"main_children":m.get_child_count(),"avatar_pos":m.avatar.position,"yaw":m.yaw,"pitch":m.pitch,"weather":m.weather.elapsed,"weather_rain":m.weather.rain_strength,"garden_elapsed":m.garden_elapsed,"garden_rain_secs":m.garden_rain_seconds,"meteor":m.meteorite.elapsed,"meteor_phase":m.meteorite.phase,"incursion":m.incursion.phase_elapsed,"incursion_left":m.incursion.remaining,"incursion_phase":m.incursion.phase,"resident_pos":m.resident.position,"resident_phase":m.resident.phase,"plaza":people,"plaza_meetings":m.plaza_life.meetings,"plaza_elapsed":m.plaza_life.meeting_elapsed,"ledger":m.pilot_state.state.duplicate(true),"primary":FileAccess.get_file_as_bytes(path),"backup":FileAccess.get_file_as_bytes(path+".bak"),"hero_anim":m.animation_player.current_animation_position if is_instance_valid(m.animation_player) else 0.0,"cooperation":coop_snapshot()}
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
 var elapsed:float=m.incursion.phase_elapsed;var phase:String=m.incursion.phase
 await wait_frames(hz)
 check(m.incursion.phase!=phase or m.incursion.phase_elapsed>elapsed,"original incursion simulation resumed despite fixed test weather")
 check(m.avatar.position.distance_to(parked.avatar_pos)<.08,"no phantom movement after return")
func visible_meshes(n:Node)->int:
 if not is_instance_valid(n):return 0
 var count:=1 if n is MeshInstance3D and n.is_visible_in_tree() else 0
 for c in n.get_children():count+=visible_meshes(c)
 return count
func wait_action(title:String):
 for j in range(hz*15):
  if m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title:return
  await physics_frame
 check(false,"expected actual touch action "+title+" got "+m.offer_btn.text)
func coop_snapshot()->Array:
 var tech=coop.technician
 return [coop.phase,coop.calibrated,coop.calibrations,coop.travelled,tech.get_instance_id() if is_instance_valid(tech) else 0,tech.position if is_instance_valid(tech) else Vector3.ZERO,tech.velocity if is_instance_valid(tech) else Vector3.ZERO]
func wait_phase(value:String,max_time:=20.0):
 for j in range(ceili(hz*max_time)):
  if coop.phase==value:return
  await physics_frame
 check(false,"expected cooperation phase "+value+" got "+str(coop.phase))
func snapshot_kit()->Dictionary:
 return {"ledger":m.pilot_state.state.duplicate(true),"primary":FileAccess.get_file_as_bytes(path),"backup":FileAccess.get_file_as_bytes(path+".bak")}
func unchanged(expected:Dictionary,msg:String):
 check(snapshot_kit()==expected,msg)
func av(title:String)->bool:
 return m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title
func to_relay():
 await walk_main(Vector2(0,25.96));await walk_main(Vector2(0,40));await walk_main(Vector2(0,45));await walk_main(Vector2(-11.7,45));await walk_main(Vector2(-11.7,49));await walk_main(Vector2(-17,51.1));await walk_main(recovery.CACHE+Vector2(0,-.9))
func from_relay():
 await walk_main(Vector2(-17,51.1));await walk_main(Vector2(-11.7,49));await walk_main(Vector2(-11.7,45));await walk_main(Vector2(0,45));await walk_main(Vector2(0,40));await walk_main(Vector2(0,26));await walk_main(Vector2(-2,26))
func run():
 path="user://v64-coop-"+str(Time.get_ticks_usec())+".save"
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 check(fixture.apply_change(fixture.state.duplicate(true)) and fixture.apply_change(fixture.state.duplicate(true)),"valid save and backup")
 var startup:String=ProjectSettings.get_setting("application/run/main_scene")
 check(startup=="res://scenes/aurora_app_shell.tscn","actual release startup")
 host=load(startup).instantiate();host.local_save_test_path=path;root.add_child(host)
 await wait_mode("aurora")
 m=host.aurora;original_id=m.get_instance_id();main_viewport=m.get_viewport();initial_inputs=map_signature();initial_resize=resize_signature()
 m.resident.set_physics_process(false);m.weather.set_process(false);m.weather.apply_phase(0)
 await wait_frames(hz);inc=m.incursion;recovery=inc.recovery;coop=inc.recovery_coop
 var saved:=snapshot_kit()
 check(not saved.primary.is_empty() and not saved.backup.is_empty(),"isolated save fixture")
 check(coop.phase=="idle" and not coop.calibrated and coop.calibrations==0 and not is_instance_valid(coop.technician),"new game no forced cooperative mission")
 for j in range(hz*65):
  if inc.phase=="ignored":break
  await physics_frame
 check(inc.phase=="ignored" and recovery.stage=="damaged" and coop.phase=="idle","naturally expired defense leaves damaged relay, not a forced technician")
 unchanged(saved,"ordinary ignored defense doesn't alter save")
 await to_relay()
 await wait_action("Recoger repuestos")
 tap(m.offer_btn,48);await wait_frames(3)
 check(recovery.stage=="carrying" and visible_meshes(recovery.carry_root)>0 and coop.phase=="idle","actual carried spare remains unchanged")
 await walk_main(Vector2(-17.2,52));await walk_main(recovery.SITE+Vector2(.9,0))
 await wait_action("Restaurar baliza")
 tap(m.offer_btn,48,true);await wait_frames(3)
 check(recovery.stage=="carrying" and coop.phase=="idle","cancelled repair doesn't launch cooperative task")
 tap(m.offer_btn,48);await wait_frames(3)
 check(recovery.stage=="restored" and recovery.repaired==1 and visible_meshes(recovery.intact_root)>0 and visible_meshes(recovery.carry_root)==0,"original one touch repair still works immediately")
 check(coop.phase=="en_route" and is_instance_valid(coop.technician) and not coop.calibrated and coop.calibrations==0,"technician en route only after player action")
 var tech=coop.technician
 var origin:Vector3=tech.position
 var tech_id:int=tech.get_instance_id()
 var initial_travel:float=coop.travelled
 check(not av("Calibrar con Sena"),"not offered at wrong spot before helper arrival")
 # True phone UI and focus lifecycle while walking. No position or phase mutation.
 tap(m.phone.open_button,49);await wait_frames(3)
 check(m.phone.opened,"actual phone modal opened")
 var paused_pos:Vector3=tech.position;var paused_travel:float=coop.travelled
 await wait_frames(hz*2)
 check(tech.position==paused_pos and coop.travelled==paused_travel and coop.phase=="en_route","phone freezes grounded helper movement and work")
 tap(m.phone.close_button,49);await wait_frames(3)
 check(not m.phone.opened,"actual phone closed")
 host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 await wait_frames(2)
 paused_pos=tech.position;paused_travel=coop.travelled
 await wait_frames(hz*2)
 check(tech.position==paused_pos and coop.travelled==paused_travel and coop.phase=="en_route","focus loss freezes cooperative action")
 host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 # Observe every real NPC physics frame as technician travels, no state injection.
 var prev:Vector3=tech.position
 for j in range(hz*30):
  if coop.phase=="ready":break
  await physics_frame
  var dist:float=Vector2(tech.position.x,tech.position.z).distance_to(Vector2(prev.x,prev.z))
  actor_walked+=dist;prev=tech.position
  check(dist<.18 and tech.position.y>-1.2 and not coop.calibrated,"bounded physical technician motion, no early calibration")
 check(coop.phase=="ready" and tech.get_instance_id()==tech_id and tech.is_on_floor(),"same grounded technician arrives naturally")
 check(coop.travelled>initial_travel and actor_walked>1.0 and tech.position.distance_to(origin)>1.0,"actual substantial NPC travel")
 check(recovery.stage=="restored" and recovery.repaired==1,"old restored relay stays intact")
 unchanged(saved,"NPC travel unchanged economy, save and backup")
 # A new task cannot be completed remotely. Send physical movement to service point.
 check(not av("Calibrar con Sena"),"service interaction strictly local at old east repair route")
 await walk_main(Vector2(-21.2,52.0));await walk_main(Vector2(-21.65,53.0))
 await wait_action("Calibrar con Sena")
 check(visible_meshes(coop.service_root)>0 and not coop.calibrated,"visible physical service pedestal before calibration")
 var pedestal_id:int=coop.service_root.get_instance_id()
 var amber:Color=coop.indicator.albedo_color
 check(amber==Color("#e2b075") and coop.title.text=="CONSOLA · SIN CALIBRAR" and tech.label.visible and tech.duty.contains("Lista"),"amber console and actual nearby grounded technician display distinct state")
 # Insert QA-only barrier in ray from avatar to console and remove immediately.
 var wall:=StaticBody3D.new();var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new()
 shape.size=Vector3(.12,2.6,1.0);collision.shape=shape;wall.add_child(collision)
 wall.collision_layer=1;wall.collision_mask=0;m.world.add_child(wall)
 var a:Vector3=m.avatar.position;var b:Vector3=coop.service_root.position
 wall.position=(a+b)*.5+Vector3.UP*1.0
 wall.rotation.y=atan2(-(b.z-a.z),b.x-a.x)
 await wait_frames(4)
 check(not av("Calibrar con Sena") and inc.interact().is_empty() and not coop.calibrated,"world barrier blocks real line of sight and completion")
 wall.queue_free();await wait_frames(4);await wait_action("Calibrar con Sena")
 var button_rect:Rect2=m.offer_btn.get_global_rect()
 check(m.touch_hud.safe_rect.encloses(button_rect) and m.touch_hud.button_at(button_rect.get_center())==m.offer_btn,"cooperation button lies inside safe rect, reachable")
 tap(m.offer_btn,48,true);await wait_frames(3)
 check(not coop.calibrated and coop.calibrations==0 and coop.phase=="ready","cancelled cooperation touch doesn't apply")
 var bp:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(56,bp,true);host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT);await wait_frames(3);host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN);touch(56,bp,false);await wait_frames(3)
 check(not coop.calibrated and coop.calibrations==0,"stale touch after focus fails closed")
 await wait_action("Calibrar con Sena")
 # Synthetic priority guard only: actual meteor gameplay is separately regressed.
 var met=m.meteorite
 check(met.phase=="idle","meteor baseline")
 met.set_physics_process(false);met.phase="warning";await wait_frames(4)
 check(not av("Calibrar con Sena") and inc.ready_action().is_empty() and not coop.calibrated,"emergency priority blocks cooperation without consuming state")
 met.phase="idle";met.set_physics_process(true);await wait_frames(4)
 await wait_action("Calibrar con Sena")
 if mode=="park":
  # Park Aurora while the completed physical arrival waits for explicit confirmation.
  await walk_main(Vector2(-21.2,52.0));await walk_main(Vector2(-17.2,52.0));await from_relay()
  await wait_action("Entrar a arena")
  await enter_arena()
  var parked_coop:=coop_snapshot()
  await wait_frames(hz*4);snapshot_frozen("parked cooperation")
  check(coop_snapshot()==parked_coop,"parked cooperative state exact")
  await return_aurora()
  check(coop.technician.get_instance_id()==tech_id and coop.service_root.get_instance_id()==pedestal_id and not coop.calibrated and coop.phase=="ready","same technician and pedestal after arena")
  await to_relay();await walk_main(Vector2(-17.2,52));await walk_main(Vector2(-21.2,52.0));await walk_main(Vector2(-21.65,53.0));await wait_action("Calibrar con Sena")
 tap(m.offer_btn,48);await wait_frames(4)
 check(coop.calibrated and coop.phase=="calibrated" and coop.calibrations==1,"explicit actual touch calibrates once")
 check(coop.service_root.get_instance_id()==pedestal_id and visible_meshes(coop.service_root)>0,"same physical service pedestal after calibration")
 check(coop.indicator.albedo_color==Color("#80e6bf") and coop.indicator.emission==coop.indicator.albedo_color and coop.indicator.albedo_color!=amber and coop.title.text=="CONSOLA · SEÑAL ENLAZADA" and tech.duty.contains("Señal enlazada"),"actual material and text visibly switch after touch")
 check(not av("Calibrar con Sena") and coop.calibrations==1 and recovery.repaired==1,"no duplicate reward or original repair")
 unchanged(saved,"whole cooperation and optional arena no changes to economy and saved files")
 # Capture generation immediately: an ignored alert can expire during the
 # following idle interval after returning from the arena.
 var damaged:int=recovery.damaged
 var total_tech_travel:float=coop.travelled
 await wait_frames(hz*3)
 check(coop.calibrations==1,"no passive repeated calibration")
 # Natural later ignored alert invalidates old calibration and retires previous actor once.
 for j in range(hz*65):
  if recovery.damaged>damaged:break
  await physics_frame
 await wait_frames(2)
 check(recovery.damaged==damaged+1 and recovery.stage=="damaged" and coop.phase=="idle" and not coop.calibrated and coop.calibrations==1 and not is_instance_id_valid(tech_id),"new natural damage retires technician and resets only transient calibration")
 check(coop.service_root.get_instance_id()==pedestal_id and not coop.service_root.visible and coop.indicator.albedo_color==amber,"same hidden pedestal reset, no accumulating props")
 unchanged(saved,"new damage doesn't charge or write saves")
 print("PASS V64 actual cooperative recovery ",mode," ",hz," Hz ",checks," checks; actual player ",walked,"m; independently observed technician ",actor_walked,"m; helper travelled ",total_tech_travel,"m; no phone FPS/raster")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
