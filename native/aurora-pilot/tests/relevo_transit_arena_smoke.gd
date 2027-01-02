extends SceneTree
## Relevo priority proof: actual app entry, optional real shuttle/arena and same attempt after return.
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
func station_target(p:Vector2)->Vector2:
 return flat(m.travel_hall.to_global(Vector3(p.x,0,p.y)))
func wallet()->Array:
 return [m.pilot_state.state.credits,m.pilot_state.state.xp,m.pilot_state.state.gear.duplicate(true),m.pilot_state.state.resources.duplicate(true)]
func run():
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 check(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID,fixture.ECHO_POINT,true,true),"valid old progress for actual arena")
 host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();host.local_save_test_path=path;root.add_child(host)
 await physics_frame
 m=host.aurora;bus=m.shuttle
 check(is_instance_valid(m.relevo) and m.relevo.phase=="idle" and is_instance_valid(bus),"actual app entry with existing transport and optional session mission")
 m.weather.set_process(false);m.weather.apply_phase(0.)
 await wait_for(func():return bus.validated,5.,"existing physical route validated")
 await walk(Vector2(0,flat(m.avatar.position).y));await walk(Vector2(0,8));await walk(Vector2(-10,8));await walk(Vector2(-12,2.8))
 await walk(station_target(Vector2(-11.5,5.3)));await walk(station_target(Vector2(-17.,5.3)))
 var talia=m.travel_staff[0]
 for attempt in range(3):
  var p:Vector3=m.travel_hall.to_local(talia.person.global_position)
  await walk(station_target(Vector2(p.x,4.7)))
  if talia.talk_ready():break
 check(talia.talk_ready() and m.talk_btn.text=="Hablar con Talia","actual Talia talk in station")
 await tap(m.talk_btn);check(m.offer_btn.text==m.relevo.ACCEPT,"real voluntary offer")
 var saved:=wallet();await tap(m.offer_btn)
 var relay=m.relevo;var token:int=relay.report_serial
 check(relay.phase=="active" and not relay.assisted and not m.cooperation_blocked_now(),"mission does not block existing mechanisms")
 await walk(station_target(Vector2(-17.,5.3)));await walk(station_target(Vector2(-11.5,5.3)))
 await walk(Vector2(-18.4,4));await walk(Vector2(-18.4,1.8));await walk(bus.STOPS[0]+Vector2(-1.2,0))
 await wait_for(func():return bus.stop_index==0 and not bus.moving and bus.can_board(m.avatar,false) and m.offer_btn.text==bus.BOARD_ACTION,28.,"real old shuttle priority above optional Cancelar relevo")
 check(relay.phase=="active" and not bus.riding,"no forced travel")
 await tap(m.offer_btn)
 await wait_for(func():return bus.riding and bus.transition.is_empty(),3.,"actual board")
 check(relay.assisted and relay.phase=="active" and relay.report_serial==token,"assisted route without cancel")
 var before:float=relay.elapsed
 await wait_for(func():return bus.stop_index==1 and not bus.moving and bus.can_exit(m.avatar),20.,"actual shuttle arrives Vivero")
 check(relay.elapsed==before and relay.phase=="active" and m.offer_btn.text==bus.EXIT_ACTION,"timer paused while physical ride; exit priority")
 await tap(m.offer_btn)
 await wait_for(func():return not bus.riding and bus.exits==1,3.,"actual safe exit")
 await frames(20)
 check(m.avatar.is_on_floor(),"actual grounded avatar after gradual exit")
 check(relay.report_serial==token and relay.assisted and relay.phase=="active","same report seated to on-foot")
 await walk(Vector2(-13.0,-7.3));await walk(Vector2(-13.0,-12.0));await walk(Vector2(0,-12.0));await walk(Vector2(0,-4.0));await walk(Vector2(0,9.0));await walk(Vector2(0,26.0));await walk(Vector2(-2,26))
 check(m.arena_entry_ready() and m.offer_btn.text==m.ARENA_ACTION and relay.phase=="active","real old arena unobstructed by optional mission")
 var relay_id:int=relay.get_instance_id()
 await tap(m.offer_btn,true)
 for i in range(hz*4):
  if host.mode=="arena":break
  await process_frame
 check(host.mode=="arena" and not m.is_inside_tree(),"actual city parked")
 before=relay.elapsed
 for i in range(hz):await physics_frame
 check(relay.elapsed==before and relay.report_serial==token,"no hidden timer in parked city")
 await tap(host.arena.hud.btn_return_aurora,true)
 for i in range(hz*4):
  if host.mode=="aurora" and not m.arena_input_locked:break
  await process_frame
 check(host.mode=="aurora" and m.relevo.get_instance_id()==relay_id and relay.report_serial==token and relay.assisted,"actual same mission and report after arena")
 await frames(hz/2)
 # No ability reset or teleport; finish the actual assisted delivery to Elena.
 await walk(Vector2(0,26));await walk(Vector2(0,12.55));await walk(Vector2(-1.8,12.55));await walk(Vector2(-2.95,12.55))
 check(m.city_hall.talk_ready() and m.inside_city_hall() and m.offer_btn.text=="Abrir Ayuntamiento","receiver physically reached after travel and arena")
 await tap(m.talk_btn);check(m.talk_btn.text=="Entregar a Elena","actual second-touch confirmation")
 await tap(m.talk_btn)
 check(relay.phase=="complete" and relay.completed==1 and relay.receipts.size()==1 and relay.receipts.elena.assisted and relay.receipts.elena.best<0. and relay.receipts.elena.serial==token,"assisted route awards exactly one seal but no ranked time")
 check(wallet()==saved and not m.pilot_state.state.has("relevo") and not FileAccess.get_file_as_string(path).contains('"relevo"'),"no new ledger/save data")
 print("PASS Relevo transport/arena ",hz,"Hz ",checks," checks, ",walked,"m touch, ",ridden,"m actual assisted ride, same mission restored and delivered without rank")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
