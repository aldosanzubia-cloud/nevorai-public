extends SceneTree
## V52 touch-driven physical status screen, from unchanged spawn.
var m
var hz:=60
var checks:=0
var walked:=0.0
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
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=21;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func button_click():
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(p,true);await physics_frame;touch(p,false)
 await physics_frame
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*35):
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
func run():
 var path:="user://v52_readout_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var o=m.observatory
 check(is_instance_valid(o) and o.enabled,"observatory built in pinned context")
 check(o.triangles==1168+70 and o.surfaces==3 and o.collider_count==11 and o.ramp_max_grade<=.23 and absf(o.world_terrain_max-.41187195)<.0001,"budget")
 check(not o.interaction_ready(m.avatar),"distant console unavailable")
 check(is_instance_valid(o.readout) and not o.readout.visible and o.readout_updates==0,"screen has zero text updates at distant spawn")
 check(o.get_node("ConsoleRefresh").wait_time==.25 and o.get_node("ConsoleRefresh").process_callback==Timer.TIMER_PROCESS_PHYSICS,"bounded 4 Hz timer")
 check(o.readout.get_child_count()==3 and o.get_node("ConsoleReadout/ReadoutTitle").text=="LÚMINA · ESTADO LOCAL","exact three labels")
 for label:Label3D in o.readout.get_children():
  check(not label.shaded and not label.no_depth_test and label.billboard==BaseMaterial3D.BILLBOARD_DISABLED,"mounted unshaded label, no depth override/billboard")
  check(absf(label.position.x-13.709)<.001 and absf(label.position.z-18.8)<.001 and absf(label.rotation.y-PI/2)<.001,"screen label physical transform")
 m.weather.set_process(false);m.weather.apply_phase(0)
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,4.0))
 await walk(Vector2(11.2,4.0))
 check(not o.covered(m.avatar.position),"outside not shelter")
 await walk(Vector2(11.2,1.3))
 check(o.inside(m.avatar.position) and m.covered_civic_space(m.avatar.position) and m.weather.inside_shelter_at(m.avatar.position),"inside roof sheltered")
 await walk(Vector2(11.2,.15))
 check(o.interaction_ready(m.avatar) and m.offer_btn.text=="Consultar clima" and m.offer_btn.visible and not m.offer_btn.disabled,"near grounded contextual button")
 check(m.region_name()=="Interior · Observatorio","region name")
 await frames(ceili(hz*.40))
 check(o.readout.visible and o.readout_weather.text=="CLIMA · DESPEJADO" and o.readout_impact.text=="METEORITO · SIN IMPACTO","actual current status mounted and visible")
 var updates:int=o.readout_updates
 var samples:int=o.readout_samples
 await frames(2*hz)
 check(o.readout_updates==updates,"unchanged state never rebuilds glyphs")
 check(o.readout_samples-samples>=7 and o.readout_samples-samples<=9,"bounded about 4 timer samples per second")
 for mode:int in [0,1,2]:
  check(m.quality.set_mode(mode,false),"apply existing profile")
  await frames(ceili(hz*.36))
  check(o.readout.visible and o.readout_updates==updates,"near readable at every profile without redundant writes")

 var snap:Dictionary=m.pilot_state.state.duplicate(true);var before:=FileAccess.get_file_as_bytes(path)
 await button_click()
 check(m.dialogue_label.text=="Observatorio · Despejado · Sin impacto registrado","real current clear state")
 m.weather.apply_phase(34)
 await frames(hz/4)
 await button_click()
 check(m.dialogue_label.text=="Observatorio · Tormenta eléctrica · Sin impacto registrado","real current storm state")
 await frames(ceili(hz*.36))
 check(o.readout.visible and o.readout_weather.text=="CLIMA · TORMENTA ELÉCTRICA" and o.readout_updates==updates+1,"display follows real weather change once")
 # Exercise all phase projections against an isolated, paused event source.
 # This fixture never triggers, saves or fabricates a gameplay event.
 m.meteorite.set_physics_process(false)
 var cases:Dictionary={"warning":"ALERTA","falling":"EN DESCENSO","waiting_clear":"EVACUAR ZONA","impact":"IMPACTO CONFIRMADO","complete":"CRÁTER REGISTRADO","error":"NO DISPONIBLE","unknown V52 fixture":"NO DISPONIBLE","idle":"SIN IMPACTO"}
 for phase:String in cases:
  m.meteorite.phase=phase
  await frames(ceili(hz*.36))
  check(o.readout_impact.text=="METEORITO · "+cases[phase],"phase projection "+phase)
  for label:Label3D in o.readout.get_children():
   var width:float=label.font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x*label.pixel_size
   var height:float=label.font.get_height(label.font_size)*label.pixel_size
   check(width<=1.12 and height<=.10,"actual font metric fits screen "+label.text+" width "+str(width)+" height "+str(height))
 m.meteorite.set_physics_process(true)
 check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==before,"console never changes state/save")
 var space=m.world.get_world_3d().direct_space_state
 var roof:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(11.2,5,.15),Vector3(11.2,1,.15),1))
 check(not roof.is_empty() and roof.collider.name=="ObservatoryStructure" and roof.position.y>3.1,"physical sloped roof")
 for i in range(45):
  var z:=1.55+i*.04
  var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(11.2,1,z),Vector3(11.2,-3,z),1))
  check(not hit.is_empty() and hit.position.y>.20 and hit.position.y<.48,"continuous ramp/terrain ray support")
 m.weather.apply_phase(0)
 await walk(Vector2(11.2,4.0))
 check(not o.covered(m.avatar.position) and not o.interaction_ready(m.avatar) and m.region_name()!="Interior · Observatorio","exit to original trail")
 await frames(ceili(hz*.36))
 check(not o.readout.visible,"outside readout hidden")
 var hidden_updates:int=o.readout_updates
 m.weather.apply_phase(34);await frames(hz)
 check(o.readout_updates==hidden_updates and not o.readout.visible,"hidden readout does not rebuild for weather change")
 await walk(Vector2(11.2,1.3))
 await walk(Vector2(11.2,.15))
 await frames(ceili(hz*.36))
 check(o.readout.visible and o.readout_weather.text=="CLIMA · TORMENTA ELÉCTRICA","re-entry shows latest live actual status")
 m.weather.apply_phase(0)
 await walk(Vector2(11.2,4.0))
 await walk(Vector2(20.8,4.0))
 await walk(Vector2(20.8,7.0))
 check(m.recovery_count==0 and walked>55.0,"original trail remains open")
 # Full ordinary save reload: the display itself is ephemeral.
 var persisted:Dictionary=m.pilot_state.state.duplicate(true)
 var persisted_bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 o=m.observatory
 check(m.pilot_state.state==persisted and FileAccess.get_file_as_bytes(path)==persisted_bytes,"save bytes unchanged after reload")
 check(not o.readout.visible and o.readout_updates==0,"reloaded screen starts hidden, no stale status")
 # Invalid context fixture: failed setup must not create or start readout.
 var invalid:=preload("res://scripts/aurora_observatory.gd").new()
 var was_matched:bool=m.expansion.matched_context
 m.expansion.matched_context=false
 check(not invalid.setup(m.expansion),"mismatched context refuses observatory")
 invalid.configure_readout(m.avatar,m.weather,m.meteorite,m.quality)
 check(not is_instance_valid(invalid.readout) and invalid.get_child_count()==0,"invalid site never creates readout or timer")
 m.expansion.matched_context=was_matched;invalid.free()
 print("PASS V52 mounted readout ",hz," Hz ",checks," checks and ",walked," m actual touch, ",o.triangles," tris/",o.surfaces," surfaces/",o.collider_count," shapes")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
