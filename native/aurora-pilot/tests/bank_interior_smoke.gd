extends SceneTree
## Native bank interior regression with synthetic state only. Actual touch
## joystick path through west entrance; test weather, foley and camera.
const CameraRig=preload("res://scripts/aurora_camera_rig.gd")
var m
var checks:=0
var walked:=0.0
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and args[0] in ["30","60"]:
  Engine.physics_ticks_per_second=int(args[0])
 call_deferred("run")
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func frames(n:int)->void:
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,pressed:bool)->void:
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2)->void:
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r;m.get_viewport().push_input(e,true)
func walk(dir:Vector2,stop:Callable)->void:
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.0*h.scale_ui
 var last:Vector3=m.avatar.position
 var got:=false
 touch(16,p,true);drag(16,p+r,r)
 check(m.move_id==16,"actual touch movement admitted")
 for i in range(900):
  await physics_frame
  var d:=last.distance_to(m.avatar.position)
  check(d<.30 and m.recovery_count==0,"continuous physical walk")
  walked+=d;last=m.avatar.position
  if stop.call():got=true;break
 touch(16,p+r,false)
 await frames(18)
 check(got and m.avatar.is_on_floor(),"milestone physically grounded "+str(m.avatar.position))
func local_foot(local:Vector3)->Vector3:
 return m.bank.branch_host.to_global(local+Vector3(0,m.bank.floor_top_y,0))
func is_inside(local:Vector3)->bool:
 return m.bank.inside_bank(local_foot(local))
func test_volume()->void:
 for pos:Vector3 in [
  Vector3(-1.37,0,0),Vector3(-1.0,0,0),Vector3(1.2,0,0),
  Vector3(.5,0,-1.2),Vector3(.5,.8,1.2),
  Vector3(-1.47,.0,0),Vector3(.0,-.02,.0),Vector3(.0,.99,.0)
 ]:check(is_inside(pos),"valid local feet beneath actual roof "+str(pos))
 for pos:Vector3 in [
  Vector3(-1.8,0,0),Vector3(-1.49,0,0),Vector3(1.36,0,0),
  Vector3(0,0,-1.46),Vector3(0,0,1.46),Vector3(-1.34,0,1.33),
  Vector3(-1.34,0,-1.33),Vector3(0,-.15,0),Vector3(0,1.05,0),
  Vector3(0,2.84,0),Vector3(0,4.0,0),Vector3(8,0,9)
 ]:check(not is_inside(pos),"outside/wall/below floor/above roof rejected "+str(pos))
 check(not m.bank.inside_bank(Vector3(INF,0,0)),"nonfinite input rejected")
 # Pure predicate follows local transform (world x/z aren't assumed).
 var host:Node3D=m.bank.branch_host
 var original:Transform3D=host.transform
 host.position+=Vector3(2.2,.3,-3.1);host.rotation.y=.4
 check(is_inside(Vector3(-1.0,0,0)) and not is_inside(Vector3(-2.0,0,0)),"transformed local bank volume")
 host.transform=original
func storm()->void:
 m.weather.elapsed=33.0
 m.weather.apply_phase(33.0)
 # Preserve original audiovisual modes and update from the actual player.
 m.audio.set_mode(2,false)
func run()->void:
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(45)
 test_volume()
 check(not m.inside_bank() and not m.inside_interior(),"outside at spawn")
 # Physical roof actually occludes a ray in the existing sun direction.
 var sun_direction:Vector3=m.district_sun.global_transform.basis.z.normalized()
 var beneath:=local_foot(Vector3(.9,1.4,-.1))
 var ray:=PhysicsRayQueryParameters3D.create(beneath,beneath+sun_direction*10.0,1)
 var roof_hit:Dictionary=m.bank.get_world_3d().direct_space_state.intersect_ray(ray)
 check(not roof_hit.is_empty() and roof_hit.collider==m.bank.branch_body and roof_hit.position.y>=m.bank.floor_top_y+2.63 and roof_hit.position.y<=m.bank.floor_top_y+2.85,"physical roof blocks existing sun direction")
 check(m.bank.structure_mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and m.bank.structure_triangles==108,"one original structural shadow caster")
 var original_mode:int=m.quality.current_mode
 m.quality.set_mode(0,false)
 check(not m.district_sun.shadow_enabled,"saving preset still disables sun shadows")
 m.quality.set_mode(1,false)
 check(m.district_sun.shadow_enabled,"balanced preset still enables sun shadows")
 m.quality.set_mode(2,false)
 check(m.district_sun.shadow_enabled,"high preset still enables sun shadows")
 m.quality.set_mode(original_mode,false)
 var yaw_0:float=m.yaw
 await walk(Vector2(-1,0),func():return m.avatar.position.z<=13.0)
 check(absf(m.avatar.position.x-3.8)<.1,"avenue alignment")
 storm()
 await frames(50)
 check(m.weather.rain_strength>.90 and m.weather._rain.emitting and m.weather._rain.visible,"real storm outside")
 check(m.audio._open_gain>.9 and m.audio._shelter_gain<.01,"outdoor foley")
 check(m.audio.classify_surface(m.avatar.global_position)=="wet","wet street footsteps")
 m.health.player_dose=6.0
 await walk(Vector2(0,-1),func():return m.avatar.position.x>=5.0)
 check(not m.inside_bank(),"ramp approach is still outside")
 check(m.health.player_dose>6.0,"running outside accumulates exposure")
 await walk(Vector2(0,-1),func():return m.avatar.position.x>=6.20)
 check(m.inside_bank() and m.inside_interior() and m.region_name()=="Interior · Banco","physical entry into bank, HUD region")
 check(m.bank.branch_ready() and m.bank.talk_ready(),"counter remains physically usable")
 # Allow smooth camera/foley to settle, and verify shelter without healing.
 m.health.player_dose=10.0
 await frames(90)
 check(m.weather.rain_strength>.90 and m.weather._inside_market and not m.weather._rain.emitting and not m.weather._rain.visible,"rain suppressed indoors, global storm unchanged")
 check(m.audio.inside_any_shelter(m.avatar.global_position) and m.audio.classify_surface(m.avatar.global_position)=="interior","same covered foley predicate")
 check(m.audio._open_gain<.01 and absf(m.audio._shelter_gain-m.weather.rain_strength*.34)<.01,"interior rain attenuation")
 check(m.health.player_dose<9.7 and m.pilot_state.health_condition()=="well","sheltered dose decays without treatment")
 check(absf(m.arm.spring_length-CameraRig.COMPACT_SPRING_LENGTH)<.02 and absf(m.camera.fov-CameraRig.COMPACT_FOV)<.02,"compact indoor camera settles")
 # Rotate around the actual player at the teller. Existing spring arm must
 # shorten rather than pass through the wall/roof, with plausible view distance.
 var space:PhysicsDirectSpaceState3D=m.avatar.get_world_3d().direct_space_state
 var sphere:=SphereShape3D.new();sphere.radius=.075
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=sphere;q.collision_mask=1
 for i in range(8):
  m.yaw=yaw_0+TAU*float(i)/8.0
  await frames(26)
  check(m.arm.get_hit_length()<=CameraRig.COMPACT_SPRING_LENGTH+.03 and m.arm.get_hit_length()>.18,"safe compact spring sweep angle "+str(i))
  q.transform=Transform3D(Basis.IDENTITY,m.camera.global_position)
  check(space.intersect_shape(q,1).is_empty(),"camera stays out of solid world")
 # Existing teller state and healthy gameplay remain untouched.
 check(m.credits==180 and m.pilot_state.bank_snapshot().balance==0 and m.pilot_state.health_condition()=="well","no credit/treatment changes from shelter")
 m.yaw=yaw_0;m.update_look()
 storm()
 await walk(Vector2(0,1),func():return m.avatar.position.x<=4.9)
 await frames(90)
 check(not m.inside_bank() and not m.inside_interior() and m.region_name()!="Interior · Banco","exit to avenue")
 check(m.weather.rain_strength>.90 and m.weather._rain.emitting and m.weather._rain.visible,"rain resumes immediately after exit")
 check(m.audio._shelter_gain<.01 and m.audio._open_gain>.90 and m.audio.classify_surface(m.avatar.global_position)=="wet","open-air foley restored")
 check(absf(m.arm.spring_length-CameraRig.OUTDOOR_SPRING_LENGTH)<.03 and absf(m.camera.fov-CameraRig.BASE_FOV)<.03,"original camera restored outdoors")
 print("PASS native bank interior (physics ",Engine.physics_ticks_per_second,"Hz): ",checks," checks, ",walked,"m touch path; real storm shelter, compact camera, exit, no auto-treatment; headless only")
 root.remove_child(m);m.free();quit(0)
