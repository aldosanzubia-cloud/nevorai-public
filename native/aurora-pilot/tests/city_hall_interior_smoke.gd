extends SceneTree
## Native municipal hall interior regression with synthetic state only. Actual touch
## joystick path through east entrance; test weather, foley and camera.
const CameraRig=preload("res://scripts/aurora_camera_rig.gd")
const State=preload("res://scripts/synthetic_state.gd")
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
func walk(dir:Vector2,stop:Callable,distance:Callable)->void:
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.0*h.scale_ui
 var last:Vector3=m.avatar.position
 var got:=false
 var slow:=false
 touch(16,p,true);drag(16,p+r,r)
 check(m.move_id==16,"actual touch movement admitted")
 for i in range(900):
  await physics_frame
  var d:=last.distance_to(m.avatar.position)
  check(d<.30 and m.recovery_count==0,"continuous physical walk")
  walked+=d;last=m.avatar.position
  if stop.call():got=true;break
  if not slow and distance.call()<.75:
   slow=true
   var prev:=r
   r=dir*32.0*h.scale_ui
   drag(16,p+r,r-prev)
 touch(16,p+r,false)
 await frames(18)
 check(got and m.avatar.is_on_floor(),"milestone physically grounded "+str(m.avatar.position))
func walk_x(target:float)->void:
 var more:bool=target>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=target if more else m.avatar.position.x<=target,func():return absf(target-m.avatar.position.x))
func walk_z(target:float)->void:
 var more:bool=target>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=target if more else m.avatar.position.z<=target,func():return absf(target-m.avatar.position.z))
func storm()->void:
 m.weather.elapsed=33.0
 m.weather.apply_phase(33.0)
 m.audio.set_mode(2,false)
func press_button(b:Control,index:int)->void:
 var pt:=b.get_global_rect().get_center()
 touch(index,pt,true);touch(index,pt,false)
 await frames(4)
func run()->void:
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(45)
 check(not m.inside_city_hall() and not m.inside_interior(),"spawn outdoors")
 var hall=m.city_hall.municipal_hall
 var gy:float=hall.ground_y(-6.5,12.2)
 check(hall.covered(Vector3(-6.5,gy,12.2)),"true rear interior floor")
 for p:Vector3 in [Vector3(-8.1,gy,12.2),Vector3(-7.90,gy,12.2),Vector3(-6.5,gy,9.50),Vector3(-6.5,gy,14.45),Vector3(-2.2,gy,12.2),Vector3(-2.75,gy,10.55),Vector3(-2.75,gy,14.0),Vector3(-2.75,1.2,12.2),Vector3(-6.5,gy-.15,12.2),Vector3(-6.5,1.65,12.2),Vector3(-6.5,3.35,12.2),Vector3(INF,0,0)]:
  check(not hall.covered(p),"outside/wall/below floor/head-through-roof rejected: "+str(p))
 var roof_query:=PhysicsRayQueryParameters3D.create(Vector3(-6.5,gy+1.4,12.2),Vector3(-6.5,4.3,12.2),1)
 var roof_hit:Dictionary=m.avatar.get_world_3d().direct_space_state.intersect_ray(roof_query)
 check(not roof_hit.is_empty() and absf(float(roof_hit.position.y)-3.22)<.03,"actual physical overhead roof")
 var yaw_0:float=m.yaw
 await walk_x(-1.8)
 storm()
 await walk_z(12.55)
 await frames(90)
 check(not m.inside_city_hall(),"original avenue remains open air")
 check(m.weather.rain_strength>.90 and m.weather._rain.emitting and m.weather._rain.visible,"actual storm outside")
 check(m.audio._open_gain>.9 and m.audio._shelter_gain<.01,"outdoor foley")
 await walk_x(-2.95)
 check(m.inside_city_hall() and m.inside_interior() and m.region_name()=="Interior · Ayuntamiento","physical entry and HUD region")
 check(m.city_hall.desk_ready() and m.city_hall.talk_ready(),"municipal desk and Elena reachable within hall")
 m.health.player_dose=10.0
 await frames(90)
 check(m.weather.rain_strength>.90 and m.weather._inside_market and not m.weather._rain.emitting and not m.weather._rain.visible,"global storm continues but local rain suppressed under roof")
 check(m.audio.inside_any_shelter(m.avatar.global_position) and m.audio.classify_surface(m.avatar.global_position)=="interior","same shelter predicate controls foley")
 check(m.audio._open_gain<.01 and absf(m.audio._shelter_gain-m.weather.rain_strength*.34)<.01,"attenuated rain audio indoors")
 check(m.health.player_dose<9.7 and m.pilot_state.health_condition()=="well","shelter reduces dose but does not provide clinical treatment")
 check(absf(m.arm.spring_length-CameraRig.COMPACT_SPRING_LENGTH)<.02 and absf(m.camera.fov-CameraRig.COMPACT_FOV)<.02,"compact camera settles")
 var space:PhysicsDirectSpaceState3D=m.avatar.get_world_3d().direct_space_state
 var sphere:=SphereShape3D.new();sphere.radius=.075
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=sphere;q.collision_mask=1
 for i in range(8):
  m.yaw=yaw_0+TAU*float(i)/8.0
  await frames(26)
  check(m.arm.get_hit_length()<=CameraRig.COMPACT_SPRING_LENGTH+.03 and m.arm.get_hit_length()>.18,"collision-aware spring at angle "+str(i))
  q.transform=Transform3D(Basis.IDENTITY,m.camera.global_position)
  check(space.intersect_shape(q,1).is_empty(),"camera outside solids")
 var state_before:Dictionary=m.pilot_state.state.duplicate(true)
 await press_button(m.talk_btn,25)
 check(m.city_hall.officer_greetings==1 and "Elena Solís" in m.dialogue_label.text,"real tap talks to Elena")
 await press_button(m.offer_btn,26)
 check(m.city_hall_ui.opened and not m.touch_hud.visible,"municipal modal opened via real touch")
 check(m.pilot_state.state==state_before,"consultation does not change save or economy")
 check(not m.city_hall_ui.request_button.disabled,"request enabled inside physical hall")
 await press_button(m.city_hall_ui.request_button,28)
 check(m.pilot_state.state.schema_version==11 and m.pilot_state.city_hall_snapshot()==m.pilot_state.city_hall_row(true),"municipal request persists existing schema")
 check(m.pilot_state.civic_snapshot().stage in ["requested","hauling"] and m.pilot_state.state.credits==180 and m.pilot_state.state.xp==0 and m.pilot_state.state.revision==1,"explicit request activates original finite civic work once at 0 Vélix")
 check(m.city_hall_ui.request_button.disabled and not m.city_hall.request_municipal_workshop_repair().ok,"duplicate rejected")

 await press_button(m.city_hall_ui.close_button,27)
 check(not m.city_hall_ui.opened and m.touch_hud.visible,"close restores walk controls")
 m.yaw=yaw_0;m.update_look()
 # Explore the actual larger rear room by walking beside, rather than through,
 # the existing solid desk. No teleport or test-only bypass.
 storm()
 await walk_z(13.33)
 await walk_x(-6.50)
 await walk_z(12.2)
 check(m.avatar.position.x < -6.40 and m.inside_city_hall() and m.avatar.is_on_floor(),"actual traversal from entrance to rear room")
 check(m.weather._inside_market and m.audio.classify_surface(m.avatar.global_position)=="interior","rear room offers same physical cover")
 # Synthetic fatigued state simulates a previously exhausted visitor;
 # hall should not silently grant the real clinic's treatment.
 check(m.pilot_state.health_exposure("player",State.HEALTH_DOSE,.95,true,false),"synthetic fatigue prior to sheltered rest")

 for i in range(8):
  m.yaw=yaw_0+TAU*float(i)/8.0
  await frames(26)
  q.transform=Transform3D(Basis.IDENTITY,m.camera.global_position)
  check(space.intersect_shape(q,1).is_empty() and m.arm.get_hit_length()>.18,"rear room spring sweep "+str(i))
 check(m.pilot_state.health_condition()=="fatigued" and not m.health.clinic_ready() and m.health.interact()=="","municipal shelter cannot provide clinic treatment")
 m.yaw=yaw_0;m.update_look()
 await walk_x(-7.35)
 for i in range(8):
  m.yaw=yaw_0+TAU*float(i)/8.0
  await frames(26)
  q.transform=Transform3D(Basis.IDENTITY,m.camera.global_position)
  check(space.intersect_shape(q,1).is_empty() and m.arm.get_hit_length()>.08,"near west wall collision-aware spring "+str(i))
 m.yaw=yaw_0;m.update_look()
 storm()

 await walk_z(13.33)
 await walk_x(-1.65)

 await frames(90)
 check(not m.inside_city_hall() and not m.inside_interior() and m.region_name()!="Interior · Ayuntamiento","physical exit to plaza")
 check(m.weather.rain_strength>.90 and m.weather._rain.emitting and m.weather._rain.visible,"rain resumes outside")
 check(m.audio._shelter_gain<.01 and m.audio._open_gain>.90 and m.audio.classify_surface(m.avatar.global_position)=="wet","open-air foley restored")
 check(absf(m.arm.spring_length-CameraRig.OUTDOOR_SPRING_LENGTH)<.03 and absf(m.camera.fov-CameraRig.BASE_FOV)<.03,"original camera restored outdoors")
 print("PASS native hall interior (physics ",Engine.physics_ticks_per_second,"Hz): ",checks," checks, ",walked,"m touch path; actual storm shelter and foley, modal, camera, exit; headless only")
 root.remove_child(m);m.free();quit(0)
