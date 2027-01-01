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

func walk_x(x:float):
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x)

func walk_z(z:float):
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z)

func covered(p:Vector3)->bool:
 return bool(m.bank.call("inside_bank",p)) if m.bank.has_method("inside_bank") else false

func local_pt(x:float,y:float,z:float)->Vector3:
 return m.bank.branch_host.to_global(Vector3(x,m.bank.floor_top_y+y,z))

func check_coverage_volume():
 check(m.bank.has_method("inside_bank")!=baseline,"new bank shelter predicate")
 if baseline:return
 for x:float in [-1.35,-.95,-.57,.55,1.10]:
  for z:float in [-1.10,-.60,0,.60,1.10]:
   check(covered(local_pt(x,.01,z)),"valid floor under ceiling "+str(Vector2(x,z)))
   check(covered(local_pt(x,.40,z)),"valid airborne feet/head under ceiling")
   for y:float in [-.10,1.10,2.64,2.85,8.0]:
    check(not covered(local_pt(x,y,z)),"no invisible shelter below floor / head through ceiling / on or above roof")
 for x:float in [-2.2,-1.7,-1.481,1.25,1.40,1.81]:
  for z:float in [-1.0,0,1.0]:
   check(not covered(local_pt(x,.02,z)),"no ramp/wall/outside shelter "+str(Vector2(x,z)))
 for z:float in [-2.0,-1.50,-1.36,1.36,1.46,2.0]:
  for x:float in [-1.2,0,1.1]:
   check(not covered(local_pt(x,.02,z)),"side walls excluded "+str(Vector2(x,z)))
 for p in [Vector3(NAN,0,0),Vector3(INF,0,0),Vector3(0,NAN,0),Vector3(0,0,INF)]:
  check(not covered(p),"non-finite coordinate rejected")
 # Verify preserved other building coverage through same actual callable.
 for p:Vector3 in [Vector3(8,0,24),Vector3(8,0,32)]:
  check(m.audio.inside_any_shelter(p),"market/clinic audio sheltered unchanged")
 for id in m.civic_buildings.BOUNDS:
  var r:Rect2=m.civic_buildings.BOUNDS[id]
  var p:=Vector3(r.get_center().x,m.civic_buildings.floor_top(id)+.025,r.get_center().y)
  check(m.weather.civic_shelter.call(p) and m.audio.inside_any_shelter(p),"preserve existing civic shelter "+id)

func check_roof_and_quality():
 var caster_count:=0
 var lights:=0
 for n in m.bank.find_children("*","Light3D",true,false):lights+=1
 for n in m.bank.find_children("*","GeometryInstance3D",true,false):
  if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
   caster_count+=1
   check(n==m.bank.structure_mesh,"only existing structure casts shadow")
 check(caster_count==1 and lights==0,"one original caster, zero added lights")
 var prev:int=m.quality.current_mode
 m.quality.set_mode(0,false)
 check(not m.quality._sun.shadow_enabled,"saving disables dynamic shadows")
 m.quality.set_mode(2,false)
 check(m.quality._sun.shadow_enabled,"high retains original directional shadows")
 m.quality.set_mode(prev,false)
 for ix in range(11):
  for iz in range(11):
   var p:Vector3=local_pt(lerpf(-1.40,1.15,ix/10.0),0,lerpf(-1.20,1.20,iz/10.0))
   var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*4,p+Vector3.UP*1.65,1)
   var hit=m.get_world_3d().direct_space_state.intersect_ray(q)
   check(not hit.is_empty() and hit.collider==m.bank.branch_body,"roof contacts physical bank above player head")

func check_actual_shelter(wanted:bool,label:String):
 await frames(50)
 check(m.weather.rain_strength>.99,"storm fixture active")
 check(covered(m.avatar.global_position)==wanted,label+" player volume")
 check(m.inside_interior()==wanted,label+" camera interior decision")
 check(m.weather._inside_market==wanted,label+" weather inside flag")
 check(m.weather._rain.emitting!=wanted and m.weather._rain.visible!=wanted,label+" rain particle visibility")
 check(m.audio.inside_any_shelter(m.avatar.global_position)==wanted,label+" audio shelter")
 check(m.audio.classify_surface(m.avatar.global_position)==("interior" if wanted else "wet"),label+" footstep class")
 check(absf(m.audio._open_gain-(0.0 if wanted else 1.0))<.05,label+" open-rain gain")
 check(absf(m.audio._shelter_gain-(.34 if wanted else 0.0))<.05,label+" sheltered-rain gain")
 check(("Banco" in m.region_name())==wanted,label+" region name")
 var target:=1.55 if wanted else 4.0
 check(absf(m.arm.spring_length-target)<.07,label+" camera target length "+str(m.arm.spring_length))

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

func run():
 path="user://bank_interior_qa_%d.save"%Time.get_ticks_usec()
 await load_world()
 check(m.bank.collider_count==10,"bank existing solid colliders retained")
 print("BASE_BANK floor=",m.bank.floor_top_y," structure=",m.bank.structure_triangles," accents=",m.bank.accent_triangles)
 check_coverage_volume()
 if not baseline:check_roof_and_quality()
 await walk_x(3.8)
 await walk_z(13.0)
 await walk_x(5.25)
 if not baseline:
  await check_actual_shelter(false,"west entry approach")
 m.health.player_dose=20.0
 await walk_x(6.20)
 check(m.bank.branch_ready() and m.bank.talk_ready(),"native route reaches and services teller")
 print("TELLER ",m.avatar.position," dose=",m.health.player_dose," region=",m.region_name()," spring=",m.arm.spring_length," audio=",m.audio._open_gain,",",m.audio._shelter_gain)
 if not baseline:
  await check_actual_shelter(true,"inside teller")
  var dose:float=m.health.player_dose
  await frames(60)
  check(m.health.player_dose<dose-.20,"integrated sheltered exposure decays")
  await probe_camera()
 # Existing real touch transaction.
 var credits:int=m.pilot_state.state.credits
 tap(31,m.offer_btn);await frames(4)
 check(m.bank_ui.opened,"actual bank touch UI opened")
 tap(32,m.bank_ui.amount_buttons[2]);await frames(3)
 check(m.pilot_state.state.credits==credits and m.pilot_state.bank_snapshot().balance==0,"selection does not transfer")
 tap(33,m.bank_ui.confirm_button);await frames(5)
 check(m.pilot_state.state.credits==credits-50 and m.pilot_state.bank_snapshot().balance==50,"exact consent deposit")
 check(m.pilot_state.state.schema_version==12 and m.pilot_state.bank_snapshot().seq==1,"schema12/one transfer")
 tap(34,m.bank_ui.close_button);await frames(5)
 await walk_x(4.0)
 check(not m.bank.branch_ready(),"no bank action beyond access")
 if not baseline:
  await check_actual_shelter(false,"physical exit")
  # Roof and wall are not shelters even if the player is geographically within
  # the footprint. Use direct test fixture for adversarial unreachable y.
  m.avatar.position=local_pt(0,3.2,0)
  m.avatar.velocity=Vector3.ZERO
  await frames(45)
  check(not covered(m.avatar.global_position) and not m.audio.inside_any_shelter(m.avatar.global_position) and not m.weather._inside_market,"roof player remains outdoors")
  check(not m.bank.branch_ready() and not m.bank.talk_ready(),"roof cannot bank")
 var saved=m.pilot_state.state.duplicate(true)
 var bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 await load_world()
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==bytes,"byte-exact save reload")
 check(m.pilot_state.state.credits+ m.pilot_state.bank_snapshot().balance==credits,"conservation on reload")
 print("PASS" if failures==0 else "FAIL"," bank interior QA ",hp_ticks,"Hz, ",assertions," assertions, ",failures," failures, ",walked,"m touch route; camera overlap count=",observed_camera_hits)
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(1 if failures else 0)
