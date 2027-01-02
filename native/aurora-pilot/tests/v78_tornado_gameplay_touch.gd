extends SceneTree
## Actual entry / actual touchscreen movement, optional event and refuge guard.
var m
var host
var storm
var hz:=30
var checks:=0
var foot:=0.
var path:="user://tornado_gameplay_"+str(Time.get_ticks_usec())+".save"
var states:Dictionary={}
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz;call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func flat(p:Vector3)->Vector2:return Vector2(p.x,p.z)
func frames(n:int):
 for i in range(n):
  var before:Vector3=m.avatar.position
  await physics_frame
  var d:=flat(m.avatar.position-before).length();foot+=d
  check(d<.24 and m.recovery_count==0 and m.avatar.position.is_finite(),"continuous real avatar motion, no recovery")
  if storm.active() and not storm.paused_for_priority:
   check(storm.intensity>=0. and storm.intensity<=1. and storm.visible_dust<=24,"bounded effects")
func touch(p:Vector2,pressed:bool,index:=39):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=pressed;root.push_input(e,true)
func walk(target:Vector2):
 var hud=m.touch_hud
 var anchor:Vector2=hud.safe_rect.position+Vector2(.18,.84)*hud.safe_rect.size
 var prev:=Vector2.ZERO;touch(anchor,true)
 for i in range(hz*24):
  var delta:=target-flat(m.avatar.position)
  if delta.length()<.12:break
  var direction:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var d:Vector2=flat(direction).normalized()*68.*hud.scale_ui*clampf(delta.length()*1.55,.42,1.)
  var e:=InputEventScreenDrag.new();e.index=39;e.position=anchor+d;e.relative=d-prev;root.push_input(e,true);prev=d
  await frames(1);check(m.move_id==39,"actual joystick")
 touch(anchor+prev,false)
 await frames(ceili(hz*.32))
 check(flat(m.avatar.position).distance_to(target)<.30 and m.avatar.is_on_floor(),"physical arrival "+str(target)+" actual "+str(m.avatar.position))
func tap(button:Button):
 check(button.is_visible_in_tree() and not button.disabled,"real accessible button "+button.text)
 var p:=button.get_global_rect().get_center()
 touch(p,true,40);await physics_frame;touch(p,false,40);await frames(3)
func wait_until(predicate:Callable,sec:float,msg:String):
 for i in range(ceili(hz*sec)):
  if predicate.call():break
  await frames(1)
 check(predicate.call(),msg+" phase "+storm.phase+" offer "+m.offer_btn.text)
func snapshot()->Array:return [m.pilot_state.state.duplicate(true),FileAccess.get_file_as_bytes(path),FileAccess.get_file_as_bytes(path+".bak")]
func same(old:Array,msg:String):check(old==snapshot(),msg)
func actual_button(action:String):
 await wait_until(func():return m.offer_btn.text==action and m.offer_btn.visible and not m.offer_btn.disabled,4.,"context action "+action)
 await tap(m.offer_btn)
func to_observer():
 await walk(Vector2(0,flat(m.avatar.position).y));await walk(Vector2(0,9));await walk(Vector2(.5,-4));await walk(Vector2(.5,-16.2));await walk(storm.OBSERVE)
 check(storm.safe_observer(m.avatar.position,m.avatar.is_on_floor()),"actual safe observation")
func station_from_center():
 await walk(Vector2(0,9));await walk(Vector2(-9,9));await walk(Vector2(-12,2.8));await walk(Vector2(-20.25,4));await walk(storm.REFUGE)
 check(m.travel_hall.covered(m.avatar.position) and storm.safe_shelter(m.avatar.position,m.avatar.is_on_floor()) and m.weather.inside_shelter_at(m.avatar.position),"actual covered station interior")
func from_station_to_observer():
 await walk(Vector2(-20.25,4));await walk(Vector2(-12,2.8));await walk(Vector2(-9,9));await walk(Vector2(0,9));await walk(Vector2(.5,-4));await walk(Vector2(.5,-16.2));await walk(storm.OBSERVE)
 check(storm.safe_observer(m.avatar.position,m.avatar.is_on_floor()),"station to observation on foot")
func from_observer_to_station():
 await walk(Vector2(.5,-16.2));await walk(Vector2(.5,-4));await station_from_center()
func route_checks():
 var landscape=m.world.get_node("AuroraLandscape")
 for route in landscape.route_points:
  for i in range(route.size()-1):
   var a:Vector2=route[i];var b:Vector2=route[i+1]
   for j in range(21):
    var q:=a.lerp(b,j/20.)
    check(Geometry2D.get_closest_point_to_segment(q,storm.A,storm.B).distance_to(q)>storm.RISK+.6,"legacy trail avoids risk")
 for citizen in m.inhabitants.members:
  var route:Array[Vector2]=citizen.stations
  for i in range(route.size()):
   for j in range(21):
    var p:=route[i].lerp(route[(i+1)%route.size()],j/20.)
    check(Geometry2D.get_closest_point_to_segment(p,storm.A,storm.B).distance_to(p)>storm.RISK+.45,"legacy NPC patrol")
 check(Geometry2D.get_closest_point_to_segment(m.meteorite.CENTER,storm.A,storm.B).distance_to(m.meteorite.CENTER)>12.,"separate meteorite")
 check(storm.find_children("*","CollisionObject3D",true,false).is_empty() and storm.find_children("*","Light3D",true,false).is_empty(),"no new collision/light")
func priority_gate():
 var elapsed:float=storm.elapsed
 await tap(m.quality.menu_button)
 check(m.quality.menu_open,"actual settings opens")
 await frames(hz)
 check(storm.paused_for_priority and storm.elapsed<=elapsed+.20 and not storm.art.visible and not storm.warning_trace.visible and m.weather.tornado_local_wind==Vector2.ZERO,"settings pauses/clears")
 await tap(m.quality.menu_button)
 check(not m.quality.menu_open,"settings closed")
 await frames(3)
 m.weather.apply_phase(35.)
 await frames(3)
 check(storm.paused_for_priority and not storm.warning_trace.visible and m.weather._rain.direction==m.weather.BASE_RAIN_DIR,"existing electrical storm exclusive")
 m.weather.apply_phase(0.);await frames(3)
 m.health.player_dose=36.;await frames(3)
 check(storm.paused_for_priority and m.offer_btn.text!=storm.CANCEL_ACTION,"health priority")
 m.health.player_dose=0.;await frames(3)
 m.meteorite.set_physics_process(false);m.meteorite.phase="warning";await frames(3)
 check(storm.paused_for_priority and not storm.art.visible and m.phone.weather_alert.is_empty() and "meteorito" in m.hud.text.to_lower(),"meteorite priority hides tornado")
 m.meteorite.phase="idle";m.meteorite.set_physics_process(true);await frames(3)
 check(not storm.paused_for_priority and storm.phase=="warning","resumption after higher priority")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(storm.paused_for_priority and not storm.art.visible and not storm.warning_trace.visible and m.weather.tornado_local_wind==Vector2.ZERO,"focus suspension clears presentation synchronously")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames(3)
 check(not storm.paused_for_priority and storm.phase=="warning","focus resumption")
func observer_trial(complete:bool):
 var saved:=snapshot()
 await actual_button(storm.OBS_ACTION)
 check(storm.phase=="warning" and storm.choice=="observe" and storm.warning_trace.visible,"voluntary actual warning starts")
 await priority_gate()
 await walk(Vector2(-6.0,-16.2))
 check(not storm.safe_observer(m.avatar.position,m.avatar.is_on_floor()),"left safe observation by real touch")
 await wait_until(func():return storm.phase=="waiting_safe",12.,"unsafe physical position holds climax")
 check(not storm.art.visible and storm.warning_trace.visible,"unsafe warning remains")
 await walk(storm.OBSERVE)
 await wait_until(func():return storm.phase=="climax" and storm.intensity>.80,6.,"safe physical return starts real effect")
 check(storm.art.visible and storm.cloud.visible and storm.visible_dust<=24 and storm.art.position.is_finite(),"funnel/cloud present")
 check(storm.local_wind(m.avatar.position,false).length()>.02 and m.weather.tornado_local_wind.length()>.02,"local wind applied to existing weather")
 m.quality.set_mode(0,false);await frames(3)
 check(storm.visible_dust==0 and not storm.ribbons.visible and storm.art.rotation.y==0. and storm.cloud.visible and storm.shell_mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"Ahorro no swirl/dust; cloud visible")
 m.quality.set_mode(2,false);await frames(3)
 check(storm.visible_dust>0 and storm.ribbons.visible and storm.visible_dust<=24,"Alto bounded wind visuals")
 if not complete:
  await actual_button(storm.CANCEL_ACTION)
  check(storm.phase=="idle" and not storm.art.visible and m.weather.tornado_local_wind==Vector2.ZERO and m.weather._rain.direction==m.weather.BASE_RAIN_DIR,"voluntary cancel and exact weather restore")
  same(saved,"cancel no state/save mutation")
  return
 await wait_until(func():return storm.phase=="aftermath",13.,"climax finishes")
 check(storm.wake.visible,"temporary trail after storm")
 await wait_until(func():return storm.phase=="complete",12.,"after-effects finish")
 check(storm.successful and storm.safe_seconds>=8. and storm.sheltered_seconds==0. and storm.completed_runs==1,"safe observation registered")
 same(saved,"completed observation no mutation")
func refuge_trial(complete:bool):
 var saved:=snapshot()
 await actual_button(storm.REFUGE_ACTION)
 check(storm.phase=="warning" and storm.choice=="refuge","actual interior refuge choice")
 check(m.phone.weather_alert.contains("estación"),"Spanish in-game warning")
 if not complete:
  await actual_button(storm.CANCEL_ACTION)
  check(storm.phase=="idle" and storm.stops>=1,"shelter voluntary cancel")
  same(saved,"refuge cancel no mutation")
  return
 await wait_until(func():return storm.phase=="climax" and storm.intensity>.8,14.,"shelter allows climax")
 check(storm.safe_shelter(m.avatar.position,m.avatar.is_on_floor()) and storm.local_wind(m.avatar.position,true)==Vector2.ZERO and m.weather.tornado_local_wind==Vector2.ZERO,"actual interior sheltered; no wind at avatar")
 await wait_until(func():return storm.phase=="aftermath",14.,"climax finishes from refuge")
 await wait_until(func():return storm.phase=="complete",12.,"aftermath finishes")
 check(storm.successful and storm.sheltered_seconds>=8. and storm.safe_seconds==0. and storm.completed_runs==1,"physical refuge registered")
 same(saved,"completed refuge no mutation")
func run():
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 check(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID,fixture.ECHO_POINT,true,true),"previous progress")
 host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();host.local_save_test_path=path;root.add_child(host)
 await physics_frame;m=host.aurora;storm=m.tornado
 check(is_instance_valid(storm),"actual main event mounted")
 m.weather.set_process(false);m.weather.apply_phase(0.)
 await wait_until(func():return storm.route_valid,5.,"real corridor and shelter validated")
 check(storm.clearance_checks==271 and storm.triangles==1138,"bounded route/geometry "+str(storm.triangles))
 route_checks()
 check(storm.ready_action(m.avatar.position,m.avatar.is_on_floor(),false).is_empty() and storm.interact(storm.OBS_ACTION,m.avatar.position,true,false).is_empty(),"no remote activation")
 if hz==30:
  await walk(Vector2(0,flat(m.avatar.position).y));await station_from_center()
  await refuge_trial(false)
  await from_station_to_observer();await observer_trial(true)
 else:
  await to_observer();await observer_trial(false)
  await from_observer_to_station();await refuge_trial(true)
 check(not storm.art.visible and not storm.warning_trace.visible and not storm.wake.visible and storm.visible_dust==0 and m.weather.tornado_local_wind==Vector2.ZERO and m.weather._rain.direction==m.weather.BASE_RAIN_DIR,"all effects cleared and base weather restored")
 check(m.meteorite.phase=="idle" and not m.vehicle_riding() and m.avatar.is_on_floor() and m.recovery_count==0,"old play preserved")
 check(storm.ready_action(m.avatar.position,true,false).is_empty(),"successful event can only complete once per session")
 print("PASS V78 integrated tornado ",hz,"Hz ",checks," checks, ",foot,"m physical touch, ",storm.clearance_checks," probes, ",storm.triangles," base tris, observer ",storm.safe_seconds,"s refuge ",storm.sheltered_seconds,"s")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit()
