extends SceneTree
# QA: genuine native touch route, storm transitions, conservative volume, camera
# clearance and exact Vélix transfer. Synthetic save only.
var m
var assertions:=0
var failures:=0
var walked:=0.0
var observed_camera_hits:=0
var path:String
var baseline:=false
var hp_ticks:=60

func _initialize():
 var args:=OS.get_cmdline_user_args()
 if args.size()>0 and args[0] in ["30","60"]:hp_ticks=int(args[0])
 baseline="baseline" in args
 Engine.physics_ticks_per_second=hp_ticks
 call_deferred("run")

func check(ok:bool,msg:String):
 assertions+=1
 if not ok:
  failures+=1
  push_error(msg)

func frames(n:int):
 for i in n:
  # Deterministic storm; original weather remains active and updates its own
  # rain emitter, gains and context every real scene frame.
  if is_instance_valid(m.weather):
   m.weather.elapsed=34.0
  await physics_frame

func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new()
 e.index=i;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)

func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new()
 e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)

func tap(i:int,b:Button):
 var p:=b.get_global_rect().get_center()
 touch(i,p,true);touch(i,p,false)

func walk(dir:Vector2,stop:Callable):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.0*h.scale_ui
 touch(16,p,true);drag(16,p+r,r)
 check(m.move_id==16,"native touch joystick active")
 var got:=false;var last:Vector3=m.avatar.position
 for i in range(900):
  await frames(1)
  var step:float=last.distance_to(m.avatar.position)
  check(step<.31 and m.recovery_count==0,"continuous physical walk without recovery")
  walked+=step;last=m.avatar.position
  if stop.call():
   got=true
   break
 touch(16,p+r,false)
 await frames(18)
 check(got and m.avatar.is_on_floor(),"grounded route milestone "+str(m.avatar.position))
 print("ROUTE ",m.avatar.position)

func walk_x(x:float):
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x)

func walk_z(z:float):
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z)

func probe_camera():
 var old_yaw:float=m.yaw;var old_pitch:float=m.pitch
 var s:=SphereShape3D.new();s.radius=.075
 for i in range(12):
  for angle:float in [-.36,-.19,.18]:
   m.yaw=TAU*float(i)/12.0
   m.pitch=angle
   m.update_look()
   await frames(10)
   var q:=PhysicsShapeQueryParameters3D.new()
   q.shape=s;q.transform=Transform3D(Basis.IDENTITY,m.camera.global_position);q.collision_mask=1
   var hits:Array=m.get_world_3d().direct_space_state.intersect_shape(q,8)
   if not hits.is_empty():observed_camera_hits+=1
   check(hits.is_empty(),"camera volume not within solid world yaw "+str(m.yaw)+" pitch "+str(m.pitch)+" hits "+str(hits.map(func(h):return h.collider.name)))
   check(m.camera.global_position.distance_to(m.pivot.global_position)>.065,"camera maintains nonzero separation")
 m.yaw=old_yaw;m.pitch=old_pitch;m.update_look();await frames(18)

func load_world():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path=path
 root.add_child(m)
 await frames(60)
 m.weather.elapsed=34.0;m.weather.apply_phase(34.0)
 await frames(2)

func covered(p:Vector3)->bool:
 return bool(m.city_hall.municipal_hall.covered(p))

func check_shelter(wanted:bool,label:String):
 await frames(50)
 check(m.weather.rain_strength>.99,"storm fixture active")
 check(covered(m.avatar.global_position)==wanted,label+" player volume")
 check(m.inside_interior()==wanted,label+" camera interior decision")
 check(m.weather._inside_market==wanted,label+" weather inside flag")
 check(m.weather._rain.emitting!=wanted and m.weather._rain.visible!=wanted,label+" rain particle visibility")
 check(m.audio.inside_any_shelter(m.avatar.global_position)==wanted,label+" audio shelter")
 check(m.audio.classify_surface(m.avatar.global_position)==("interior" if wanted else "wet"),label+" footstep class")
 check(absf(m.audio._open_gain-(0.0 if wanted else 1.0))<.05,label+" rain open gain")
 check(absf(m.audio._shelter_gain-(.34 if wanted else 0.0))<.05,label+" rain sheltered gain")
 check(("Ayuntamiento" in m.region_name())==wanted,label+" region name")
 var target:=1.55 if wanted else 4.0
 check(absf(m.arm.spring_length-target)<.07,label+" camera target "+str(m.arm.spring_length))

func probe_volume():
 var covered_count:=0
 var state:PhysicsDirectSpaceState3D=m.get_world_3d().direct_space_state
 for ix in range(12):
  for iz in range(12):
   var x:=lerpf(-7.65,-2.95,ix/11.)
   var z:=lerpf(9.84,14.2,iz/11.)
   var from:=Vector3(x,.65,z)
   var ground:Dictionary=state.intersect_ray(PhysicsRayQueryParameters3D.create(from,Vector3(x,-1,z),1))
   if ground.is_empty():continue
   if "Desk" in str(ground.collider.name):continue
   var p:Vector3=ground.position+Vector3.UP*.025
   check(covered(p),"sheltered interior sample "+str(p))
   covered_count+=1
   var ceiling:Dictionary=state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.05,p+Vector3.UP*3.5,1))
   check(not ceiling.is_empty() and m.city_hall.is_ancestor_of(ceiling.collider),"real roof above "+str(p))
   for y:float in [p.y-.12,-2.0,2.0,3.44,4.2,12.0]:
    check(not covered(Vector3(x,y,z)),"no invisible shelter below/above room "+str(Vector3(x,y,z)))
 for x:float in [-8.05,-7.95,-2.64,-1.8]:
  for z:float in [9.85,11.0,12.2,14.2]:
   check(not covered(Vector3(x,.15,z)),"wall/exterior excluded")
 for z:float in [9.85,10.5,13.95,14.2]:
  check(not covered(Vector3(-2.70,.15,z)),"east wall wing excluded")
 for z:float in [9.45,9.60,14.43,14.65]:
  for x:float in [-7.5,-5.2,-2.85]:
   check(not covered(Vector3(x,.15,z)),"north/south wall/exterior excluded")
 for p in [Vector3(NAN,0,0),Vector3(INF,0,0),Vector3(0,NAN,0),Vector3(0,0,INF)]:
  check(not covered(p),"non-finite rejected")
 check(covered_count>100,"floor coverage samples >100")
 print("HALL geometry ",covered_count," interior floor/roof samples")
 # Non-hall roofs continue to satisfy shared predicate.
 for p in [Vector3(8,0,24),Vector3(8,0,32)]:
  check(m.audio.inside_any_shelter(p),"original market/clinic stays covered")
 for id in m.civic_buildings.BOUNDS:
  var r:Rect2=m.civic_buildings.BOUNDS[id]
  var p:=Vector3(r.get_center().x,m.civic_buildings.floor_top(id)+.025,r.get_center().y)
  check(m.weather.civic_shelter.call(p) and m.audio.inside_any_shelter(p),"original civic coverage "+id)

func run():
 path="user://city_hall_interior_qa_%d.save"%Time.get_ticks_usec()
 await load_world()
 check(m.city_hall.municipal_hall.has_method("covered"),"hall shelter predicate")
 probe_volume()
 # Genuine touch route, no teleport until post-service adversarial fixtures.
 await walk_x(-1.8)
 await walk_z(13.78)
 await check_shelter(false,"east approach")
 m.health.player_dose=20.0
 await walk_x(-5.4)
 print("HALL interior ",m.avatar.position," dose ",m.health.player_dose)
 await check_shelter(true,"main hall")
 var dose:float=m.health.player_dose
 var vitality:float=m.pilot_state.health_snapshot("player").vitality
 await frames(60)
 check(m.health.player_dose<dose-.20,"sheltered exposure decays")
 check(m.pilot_state.health_snapshot("player").vitality==vitality,"hall never gives medical treatment")
 await probe_camera()
 # Fatigued fixture must not get medical care from municipal building.
 check(m.pilot_state.health_exposure("player",150.,1.,true,false),"synthetic illness begins")
 var ill:Dictionary=m.pilot_state.health_snapshot("player")
 check(ill.vitality==72,"synthetic reduced vitality")
 await frames(90)
 check(m.pilot_state.health_snapshot("player")==ill and not m.health.clinic_ready(),"no hidden municipal treatment")
 await walk_x(-3.1)
 await walk_z(12.65)
 check(m.city_hall.desk_ready() and m.city_hall.talk_ready(),"existing government service accessible")
 tap(31,m.talk_btn);await frames(4)
 check(m.city_hall.officer_greetings==1 and "Elena Solís" in m.dialogue_label.text,"Elena spoken to in person")
 var before:Dictionary=m.pilot_state.state.duplicate(true)
 m.city_hall_ui.work_requested.emit()
 check(m.pilot_state.state==before,"closed modal signal rejected")
 tap(32,m.offer_btn);await frames(4)
 check(m.city_hall_ui.opened,"actual native municipal modal")
 tap(33,m.city_hall_ui.request_button);await frames(5)
 check(m.pilot_state.state.credits==before.credits and m.pilot_state.state.xp==before.xp,"consented repair exact economy")
 check(m.pilot_state.state.revision==before.revision+1 and m.pilot_state.city_hall_snapshot()==m.pilot_state.city_hall_row(true),"one actual request")
 check(m.city_hall_ui.request_button.disabled,"duplicate request disabled")
 tap(34,m.city_hall_ui.close_button);await frames(4)
 check(not m.city_hall_ui.opened,"municipal UI closed")
 await walk_x(-.8)
 await check_shelter(false,"east exit")
 check(not m.city_hall.desk_ready() and not m.city_hall.talk_ready(),"no service through wall or outside range")
 # On actual roof (adversarial fixture). No rain occlusion or service.
 m.avatar.position=Vector3(-5.8,4.4,13.1)
 m.avatar.velocity=Vector3.ZERO;await frames(75)
 check(not covered(m.avatar.position),"roof not sheltered")
 check(not m.city_hall.desk_ready() and not m.city_hall.talk_ready(),"roof not municipal service")
 check(not m.weather._inside_market and not m.audio.inside_any_shelter(m.avatar.position),"roof weather/audio outdoors")
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 var bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 await load_world()
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==bytes,"byte-exact save reload")
 var stocked:=false
 for i in range(2400):
  await frames(1)
  if m.pilot_state.civic_snapshot().stage=="stocked":
   stocked=true;break
 check(stocked and m.pilot_state.civic_snapshot().stock==3,"Oren conserves exactly 3 units after reload")
 print("PASS" if failures==0 else "FAIL"," hall interior QA ",hp_ticks,"Hz, ",assertions," assertions, ",failures," failures, ",walked,"m touch route; camera overlaps=",observed_camera_hits)
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(1 if failures else 0)
