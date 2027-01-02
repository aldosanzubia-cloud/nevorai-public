extends SceneTree
## Real app entry, ScreenTouch/Drag, physical vehicle seat travel, local exits.
## Synthetic obstruction and priority states are controlled QA fixtures only.
var m
var host
var bus
var hz:=60
var checks:=0
var walked:=0.0
var ridden:=0.0
var path:="user://v73_shuttle_"+str(Time.get_ticks_usec())+".save"
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func flat(p:Vector3)->Vector2:return Vector2(p.x,p.z)
func frames(n:int):
 for i in range(n):
  var before:Vector3=m.avatar.position
  var b:Vector3=bus.position if is_instance_valid(bus) else Vector3.ZERO
  await physics_frame
  check(m.recovery_count==0 and m.avatar.position.is_finite(),"no avatar recovery")
  var moved:=flat(m.avatar.position-before).length()
  check(moved<.24,"no avatar horizontal instantaneous move: "+str(moved))
  if is_instance_valid(bus):
   check(bus.position.is_finite() and absf(bus.position.x-bus.STOPS[0].x)<.05,"physical shuttle stays in lane: "+str(bus.position)+" blocked "+str(bus.blocked)+" moving "+str(bus.moving)+" speed "+str(bus.speed))
   check(flat(bus.position-b).length()<.10,"bounded shuttle displacement")
   if bus.riding:ridden+=moved
   else:walked+=moved
func touch(p:Vector2,pressed:bool,index:=31):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=pressed;root.push_input(e,true)
func walk(target:Vector2):
 var h=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+Vector2(.18,.84)*h.safe_rect.size
 var d0:=Vector2.ZERO
 touch(anchor,true)
 for j in range(24*hz):
  var delta:=target-flat(m.avatar.position)
  if delta.length()<.12:break
  var direction:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var d:Vector2=flat(direction).normalized()*68.*h.scale_ui*clampf(delta.length()*1.55,.42,1.)
  var e:=InputEventScreenDrag.new();e.index=31;e.position=anchor+d;e.relative=d-d0;root.push_input(e,true);d0=d
  await frames(1)
  check(m.move_id==31,"actual joystick")
 touch(anchor+d0,false);await frames(ceili(hz*.35))
 check(flat(m.avatar.position).distance_to(target)<.30 and m.avatar.is_on_floor(),"physical walk "+str(target)+" actual "+str(m.avatar.position))
func tap(button:Button,transition:=false):
 check(button.visible and not button.disabled,"visible enabled touch "+button.text)
 var p:=button.get_global_rect().get_center()
 touch(p,true,32);await physics_frame;touch(p,false,32)
 if transition:await physics_frame
 else:await frames(3)
func wait_for(predicate:Callable,seconds:float,msg:String):
 for i in range(ceili(hz*seconds)):
  if predicate.call():break
  await frames(1)
 check(predicate.call(),msg)
func snap()->Array:
 return [m.pilot_state.state.duplicate(true),FileAccess.get_file_as_bytes(path),FileAccess.get_file_as_bytes(path+".bak")]
func same(s:Array,msg:String):
 check(m.pilot_state.state==s[0] and FileAccess.get_file_as_bytes(path)==s[1] and FileAccess.get_file_as_bytes(path+".bak")==s[2],msg)
func check_legacy_clearance():
 var bounds:=Rect2(-16.92,-8.32,1.14,9.94)
 var civic=m.civic_workers
 var state=load("res://scripts/synthetic_state.gd")
 var paths=[[state.CIVIC_SOURCE,civic.A,state.CIVIC_DEPOT],[civic.CORRIDOR_N,civic.CORRIDOR_S],[civic.CORRIDOR_N,civic.A,state.CIVIC_DEPOT],[civic.CORRIDOR_S,civic.B,state.CIVIC_WORKSHOP]]
 for route in paths:
  for i in range(route.size()-1):
   var a:Vector2=route[i];var b:Vector2=route[i+1]
   var count:=ceili(a.distance_to(b)/.15)
   for j in range(count+1):check(not bounds.grow(.75).has_point(a.lerp(b,float(j)/maxi(1,count))),"preserved civic route clearance")
 for citizen in m.inhabitants.members:
  var patrol:Array[Vector2]=citizen.stations
  for i in range(patrol.size()):
   var a:=patrol[i];var b:=patrol[(i+1)%patrol.size()]
   var count:=ceili(a.distance_to(b)/.12)
   for j in range(count+1):check(not bounds.grow(.45).has_point(a.lerp(b,float(j)/maxi(1,count))),"existing inhabitant patrol clearance")
 var landscape=m.world.get_node("AuroraLandscape")
 for route in landscape.route_points:
  for i in range(route.size()-1):
   var a:Vector2=route[i];var b:Vector2=route[i+1]
   var count:=ceili(a.distance_to(b)/.2)
   for j in range(count+1):check(not bounds.grow(1.4).has_point(a.lerp(b,float(j)/maxi(1,count))),"preserved trail clearance")
 var grasses=m.world.get_node("AuroraGrassTufts")
 for patch in grasses.instance_points:
  for p in patch:check(not bounds.grow(.5).has_point(flat(p)),"existing grass retained outside sweep")
 var hall=m.travel_hall
 for x in [hall.RAMP.position.x,hall.RAMP.end.x]:
  for z in [hall.RAMP.position.y,hall.RAMP.end.y]:
   check(not bounds.grow(.5).has_point(flat(hall.to_global(Vector3(x,0,z)))),"existing station ramp clearance")
 check(not bounds.grow(.5).intersects(m.nursery.RAMP),"existing nursery ramp remains separate")
func test_obstacle():
 var barrier:=StaticBody3D.new();barrier.name="QATransitObstruction";barrier.collision_layer=1;barrier.collision_mask=4
 var collider:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.50,.75,.34)
 collider.shape=shape;collider.position.y=.375;barrier.add_child(collider)
 var p:=Vector2(bus.STOPS[0].x,-4.2)
 m.world.add_child(barrier);barrier.position=bus.feet(p)
 await wait_for(func():return bus.blocked and bus.speed<.02,25.,"actual static obstruction stops vehicle")
 var stand:Vector3=bus.position;await frames(hz)
 check(stand.distance_to(bus.position)<.025,"safe wait at blocked corridor: "+str(stand)+" → "+str(bus.position))
 barrier.queue_free();await frames(3)
 await wait_for(func():return bus.speed>.35,5.,"real movement resumes when obstruction removed")
func run():
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 check(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID,fixture.ECHO_POINT,true,true),"valid previous progress")
 host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();host.local_save_test_path=path;root.add_child(host)
 await physics_frame
 m=host.aurora;bus=m.shuttle
 check(is_instance_valid(bus),"actual new vehicle from app")
 m.weather.set_process(false);m.weather.apply_phase(0.)
 await wait_for(func():return bus.validated,5.,"actual route clearance validated")
 check(bus.check_count==248 and bus.max_grade<.14 and bus.min_normal>.94,"full swept clearance envelope")
 check(bus.art.surfaces==6 and bus.art.triangles<1600 and bus.art.wheels.size()==4,"bounded original vehicle geometry")
 check_legacy_clearance()
 print("Shuttle geometry ",bus.art.triangles," tris, ",bus.art.surfaces," surfaces; clearance checks ",bus.check_count," max grade ",bus.max_grade)
 check(not bus.riding and not bus.can_board(m.avatar,false),"no remote/forced boarding")
 await test_obstacle()
 # Real known station approach, outside Oren/Maia and legacy path.
 await walk(Vector2(0,flat(m.avatar.position).y));await walk(Vector2(0,9));await walk(Vector2(-9,9));await walk(Vector2(-12,2.8));await walk(Vector2(-20.25,4));await walk(Vector2(-18.4,4));await walk(Vector2(-18.4,1.8));await walk(bus.STOPS[0]+Vector2(-1.2,0))
 await wait_for(func():return m.pilot_state.state.residents[fixture.SAIR_ID].goal=="rest",30.,"existing autonomous Sair transaction settled")
 var saved:=snap()
 await wait_for(func():return bus.stop_index==0 and not bus.moving and bus.can_board(m.avatar,false) and m.offer_btn.text==bus.BOARD_ACTION,28.,"physical actual station boarding point")
 check(not bus.riding,"arrival alone never boards")
 # Health/meteorite guard checks are synthetic, no saved damage.
 m.health.player_dose=36.;await frames(3)
 check(not bus.can_board(m.avatar,m.cooperation_blocked_now()) and m.offer_btn.text!=bus.BOARD_ACTION and "Fatiga" in m.hud.text,"health hides boarding")
 m.health.player_dose=0.
 m.meteorite.set_physics_process(false);m.meteorite.phase="warning";await frames(3)
 check(m.offer_btn.text!=bus.BOARD_ACTION and "meteorito" in m.hud.text.to_lower(),"meteorite priority")
 m.meteorite.phase="idle";m.meteorite.set_physics_process(true);await frames(3)
 # Weather waits at stop without forcing passenger movement.
 m.weather.apply_phase(34.);await frames(4)
 var hold:float=bus.dwell;await frames(hz)
 check(not bus.moving and absf(hold-bus.dwell)<.01 and bus.weather_hold,"thunder holds vehicle at actual stop")
 check(m.offer_btn.text==bus.BOARD_ACTION,"boarding remains deliberate optional shelter")
 await tap(m.offer_btn)
 await wait_for(func():return bus.riding and bus.transition.is_empty() and bus.boardings==1,2.,"local gradual boarding")
 check(m.avatar.collision_layer==0 and m.avatar.collision_mask==0 and not m.body_visual.visible and m.covered_civic_space(m.avatar.global_position),"actual covered cabin passenger")
 check(m.avatar.position.distance_to(bus.seat())<.02 and not m.arena_entry_ready(),"passenger cannot start arena")
 same(saved,"boarding no economics or save change")
 # Settings pause the service; left joystick cannot drive the autonomous shuttle.
 var center:Vector2=m.touch_hud.safe_rect.position+m.touch_hud.safe_rect.size*Vector2(.18,.84)
 touch(center,true,44);await frames(2)
 check(m.move_id<0,"passenger cannot drive shuttle with joystick");touch(center,false,44)
 m.weather.apply_phase(0.);await frames(3)
 await wait_for(func():return bus.moving and bus.speed>.4,8.,"real departure to Vivero")
 check(m.offer_btn.text==bus.WAIT_ACTION and m.offer_btn.disabled and not m.interact_primary(),"cannot jump out while moving")
 await tap(m.quality.menu_button);check(m.quality.menu_open,"actual settings modal")
 var at:Vector3=bus.position;await frames(hz)
 check(at.distance_to(bus.position)<.025 and bus.riding,"settings pause while physically seated")
 await tap(m.quality.menu_button);check(not m.quality.menu_open,"settings close")
 # A sustained occupied lane must not imprison a passenger. A second real
 # test-only collider demonstrates the nearby exit becomes available without
 # forcing the rider out; clear the obstacle and finish the scheduled trip.
 var obstruction:=StaticBody3D.new();obstruction.name="QAPassengerObstruction";obstruction.collision_layer=1;obstruction.collision_mask=4
 var col:=CollisionShape3D.new();var shp:=BoxShape3D.new();shp.size=Vector3(.50,.75,.34);col.shape=shp;col.position.y=.375;obstruction.add_child(col)
 m.world.add_child(obstruction);obstruction.position=bus.feet(Vector2(bus.STOPS[0].x,-5.6))
 await wait_for(func():return bus.blocked_seconds>=1.5 and bus.can_exit(m.avatar),10.,"sustained physical obstruction offers safe local passenger exit")
 check(bus.riding and m.offer_btn.visible and m.offer_btn.text==bus.EXIT_ACTION,"no forced exit at obstruction")
 obstruction.queue_free();await frames(3)
 await wait_for(func():return bus.stop_index==1 and not bus.moving and bus.can_exit(m.avatar),12.,"physical trip reached Vivero, not teleport")
 check(m.offer_btn.text==bus.EXIT_ACTION and bus.travelled>9.2,"actual destination exit")
 await tap(m.offer_btn)
 await wait_for(func():return not bus.riding and bus.exits==1,2.,"gradual verified exit")
 await frames(20)
 check(m.avatar.is_on_floor() and m.avatar.collision_layer==2 and m.avatar.collision_mask==5 and m.body_visual.visible,"grounded restored avatar after local exit")
 check(flat(m.avatar.position).distance_to(bus.STOPS[1])<1.5,"local exit at Vivero")
 same(saved,"trip and exit no saved or economic mutation")
 print("Travel reached ",m.avatar.position," vehicle ",bus.position," arrivals ",bus.arrivals," ridden ",ridden)
 # Real old arena remains reachable on foot, and the shuttle parks with city.
 await walk(Vector2(-13.0,-7.3));await walk(Vector2(-13.0,-12.0));await walk(Vector2(-15.2,-11.8));await walk(Vector2(-18.65,-11.8))
 check(m.nursery.covered(m.avatar.position),"real Vivero doorway reached on foot after transit")
 await walk(Vector2(-15.2,-11.8));await walk(Vector2(0,-12));await walk(Vector2(0,-4));await walk(Vector2(0,9));await walk(Vector2(0,26));await walk(Vector2(-2,26))
 check(m.arena_entry_ready() and m.offer_btn.text==m.ARENA_ACTION,"existing arena still accessible")
 var bus_id:int=bus.get_instance_id()
 await tap(m.offer_btn,true)
 for i in range(hz*3):
  if host.mode=="arena":break
  await process_frame
 check(host.mode=="arena" and not m.is_inside_tree(),"parked actual city")
 var parked:Vector3=bus.position
 for i in range(10):await physics_frame
 check(parked==bus.position,"no shuttle tick in arena")
 await tap(host.arena.hud.btn_return_aurora,true)
 for i in range(hz*4):
  if host.mode=="aurora" and not m.arena_input_locked:break
  await process_frame
 check(host.mode=="aurora" and m.shuttle.get_instance_id()==bus_id and bus.boardings==1 and bus.exits==1,"same vehicle after arena")
 same(saved,"arena no transit reward or mutation")
 print("PASS V73 shuttle ",hz,"Hz ",checks," checks, actual walk ",walked,"m rider ",ridden,"m service ",bus.travelled,"m")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit()
