extends SceneTree
## Actual app shell and touch-driven route at 30/60 Hz. No phone measurements.
var host
var m
var hz:=60
var checks:=0
var walked:=0.0
var birds:Array=[]
var previous_birds:Array[Vector3]=[]
var track_birds:=false
var min_ground_gap:=INF
var modes_seen:Array[Dictionary]=[{},{}]
var last_flap:Array[float]=[0.0,0.0]
var moving_wings:=0
var occupancy_checks:=0
var path:="user://v74_velaria_"+str(Time.get_ticks_usec())+".save"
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
 if not birds.is_empty():
  var space:PhysicsDirectSpaceState3D=m.avatar.get_world_3d().direct_space_state
  for i in range(birds.size()):
   var bird=birds[i]
   var pos:Vector3=bird.global_position
   check(pos.is_finite() and bird.FIELD.has_point(bird.point()) and bird.height>=.145 and bird.height<=2.55,"finite habitat and elevation")
   if track_birds:check(pos.distance_to(previous_birds[i])<=1.86/hz+.0001,"bounded airborne motion")
   var h:=space.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*3.0,pos-Vector3.UP*4.0,1))
   check(not h.is_empty() and String(h.collider.name).begins_with("ExpandedGround"),"actual static ground below bird")
   var ground_delta:float=pos.y-h.position.y
   min_ground_gap=minf(min_ground_gap,ground_delta)
   check(absf(ground_delta-bird.height)<.04 and ground_delta>.135,"render and physical terrain match")
   if ground_delta>.85 and Engine.get_physics_frames()%10==0:
    var shape:=SphereShape3D.new();shape.radius=.80
    var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,pos);q.collision_mask=1;q.exclude=[m.avatar.get_rid()]
    check(space.intersect_shape(q,8).is_empty(),"actual flight envelope no static obstacle")
    occupancy_checks+=1
   modes_seen[i][bird.mode]=true
   if bird.mode=="Vuela" and absf(bird.art.wing_left.rotation.z-last_flap[i])>.001:moving_wings+=1
   last_flap[i]=bird.art.wing_left.rotation.z
   if track_birds:previous_birds[i]=pos
   else:previous_birds.append(pos)
  check(birds[0].global_position.distance_to(birds[1].global_position)>2.0,"independent birds remain separated")
  track_birds=true
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool,index:=21):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=pressed;root.push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;root.push_input(e,true)
func tap(b:Button,transition:=false):
 check(b.visible and not b.disabled,"visible enabled touch button "+b.text)
 var p:=b.get_global_rect().get_center()
 touch(p,true,22);await physics_frame;touch(p,false,22)
 if transition:await physics_frame
 else:await frames(3)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*18):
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

func inspect_art(bird):
 var total:=0
 check(bird.art.parts.size()==4 and bird.art.surfaces==4,"four opaque distinct anatomy batches")
 for part in bird.art.parts:
  check(part.mesh.get_surface_count()==1 and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one batch no shadow draw")
  var arr:Array=part.mesh.surface_get_arrays(0)
  var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
  var colors:PackedColorArray=arr[Mesh.ARRAY_COLOR]
  check(v.size()==normals.size() and colors.size()==v.size(),"smooth normals and authored colour")
  total+=idx.size()/3
  for j in range(0,idx.size(),3):
   var a:int=idx[j];var b:int=idx[j+1];var c:int=idx[j+2]
   var cross:Vector3=(v[b]-v[a]).cross(v[c]-v[a])
   check(cross.length()>.0000001 and cross.dot(normals[a]+normals[b]+normals[c])<0.0,"nondegenerate outward triangle")
 check(total==bird.art.triangles and total==1468,"bounded triangle budget "+str(total))
 check(bird.find_children("*","CollisionObject3D",true,false).is_empty(),"no physical blocker or trigger")
func run():
 var fixture=load("res://scripts/synthetic_state.gd").new()
 fixture.enable_local_save(path)
 check(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID,fixture.ECHO_POINT,true,true),"old state fixture")
 check(fixture.resident_purchase(fixture.SAIR_ID,fixture.MARKET_POINT,true) and fixture.resident_returned(fixture.SAIR_ID,fixture.HOME_POINT,true),"resident already completed")
 host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();host.local_save_test_path=path;root.add_child(host)
 m=host.aurora
 await frames(hz)
 birds=m.velarias
 check(host.mode=="aurora" and birds.size()==2 and m.luxids.size()==2,"actual entry and two new birds plus prior fauna")
 check(birds[0].identity=="Auria" and birds[1].identity=="Senda","unique individuals")
 for bird in birds:inspect_art(bird)
 m.weather.set_process(false);m.weather.apply_phase(0.0)
 await frames(hz*2)
 check(modes_seen[0].has("Despega"),"autonomous takeoff")
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(-5.5,26.0))
 await walk(Vector2(-8.6,25.9))
 await walk(Vector2(-12.0,25.8))
 await walk(Vector2(-13.6,25.8))
 await frames(hz*4)
 check(birds[0].reaction_count>0 and birds[0].label.visible and birds[0].travelled>2.0,"actual touch encounter triggers local retreat and visible identity")
 check(birds[1].travelled>2.0 and moving_wings>15,"second independent circuit and visible wing motion")
 var ledger:Dictionary=m.pilot_state.state.duplicate(true)
 var primary:=FileAccess.get_file_as_bytes(path)
 var backup:=FileAccess.get_file_as_bytes(path+".bak")
 var positions:Array[Vector3]=[birds[0].global_position,birds[1].global_position]
 var clocks:Array[float]=[birds[0].art.clock,birds[1].art.clock]
 await tap(m.phone.open_button);await frames(hz)
 check(m.phone.opened and not birds[0].label.visible,"no wildlife UI overlay during phone")
 for i in range(2):
  check(birds[i].global_position.distance_to(positions[i])<.08 and absf(birds[i].art.clock-clocks[i])<.05,"modal freezes flight and animation")
 await tap(m.phone.close_button)
 # Exact old priority gates: no wildlife animation can distract or advance
 # during a high priority incident; no production disaster is synthesized.
 positions=[birds[0].global_position,birds[1].global_position]
 var old_phase:String=m.meteorite.phase
 var was_processing:bool=m.meteorite.is_physics_processing()
 m.meteorite.set_physics_process(false)
 m.meteorite.phase="warning"
 check(m.cooperation_blocked_now(),"meteorite priority")
 await frames(hz/2)
 for i in range(2):check(birds[i].global_position==positions[i] and not birds[i].label.visible,"warning freezes wildlife")
 m.meteorite.phase=old_phase
 m.meteorite.set_physics_process(was_processing)
 await walk(Vector2(-8.6,25.9))
 await frames(hz*12)
 check(birds[0].circuit_count>0 and birds[1].circuit_count>0,"both completed a natural local circuit")
 # Real weather phase, not direct bird mode change: must land gradually.
 m.weather.apply_phase(36.0)
 check(m.weather.rain_strength>.30,"actual storm phase")
 await frames(hz*10)
 for bird in birds:
  check(bird.mode=="Descansa" and bird.rest_count>0 and bird.height<.19,"weather induced gradual ground rest")
  check(bird.blocked_steps==0,"no rejected out of bounds requests")
  check(bird.art.spread<.05 and bird.art.wing_left.rotation.y>1.32 and bird.art.wing_right.rotation.y< -1.32 and absf(bird.art.wing_left.rotation.z)<.20 and absf(bird.art.wing_right.rotation.z)<.20,"resting wings sweep back and fold low against flanks")
 m.weather.apply_phase(0.0)
 await frames(hz*7)
 check(modes_seen[0].has("Aterriza") and modes_seen[1].has("Aterriza") and modes_seen[0].has("Vuela") and modes_seen[1].has("Vuela"),"all natural phases observed")
 check(m.pilot_state.state==ledger and FileAccess.get_file_as_bytes(path)==primary and FileAccess.get_file_as_bytes(path+".bak")==backup,"wildlife no save or rewards")
 await walk(Vector2(-5.7,26.0));await walk(Vector2(-2.0,26.0));await frames(hz/2)
 check(m.offer_btn.visible and m.offer_btn.text==m.ARENA_ACTION,"arena action unaffected by wildlife")
 var old_birds:Array=birds.duplicate()
 await tap(m.offer_btn,true)
 for i in range(hz):
  if host.mode=="arena":break
  await physics_frame
 check(host.mode=="arena" and not m.is_inside_tree(),"actual arena scene boundary")
 positions=[birds[0].position,birds[1].position]
 clocks=[birds[0].art.clock,birds[1].art.clock]
 for i in range(12):await physics_frame
 for i in range(2):check(birds[i].position==positions[i] and birds[i].art.clock==clocks[i],"air circuit frozen outside Aurora")
 var return_btn:Button=host.arena.hud.btn_return_aurora
 var screen:=return_btn.get_global_rect().get_center()
 touch(screen,true,22);await physics_frame;touch(screen,false,22)
 for i in range(hz*2):
  if host.mode=="aurora" and not m.arena_input_locked:break
  await physics_frame
 check(host.mode=="aurora" and m==host.aurora and birds[0]==old_birds[0] and birds[1]==old_birds[1],"same wildlife after actual return")
 check(m.pilot_state.state==ledger and FileAccess.get_file_as_bytes(path)==primary and FileAccess.get_file_as_bytes(path+".bak")==backup,"arena and wildlife preserve exact ledger")
 print("PASS V74 Velarias ",hz,"Hz ",checks," checks, ",walked,"m actual touch; ",birds[0].art.triangles+birds[1].art.triangles," triangles / 8 surfaces; migrations ",birds[0].travelled," / ",birds[1].travelled," m; wing changes ",moving_wings,"; envelope ",occupancy_checks,"; min physical ground gap ",min_ground_gap)
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
