extends SceneTree
## V65 actual touch approach and irrigation of the new original nursery.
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
 var path:="user://v65_nursery_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var n=m.nursery
 check(is_instance_valid(n) and n.enabled,"nursery built on exact pinned terrain")
 print("Nursery budget ",n.triangles," triangles ",n.surfaces," surfaces ",n.collider_count," shapes, ramp grade ",n.ramp_max_grade)
 check(n.triangles<=2200 and n.surfaces==4 and n.collider_count<=25 and n.ramp_max_grade<=.24,"bounded art budget")
 check(not n.watered and n.cycles==0 and n.dry_art.visible and not n.wet_art.visible,"initial dry beds")
 check(not n.interaction_ready(m.avatar),"far valve unavailable")
 m.weather.set_process(false);m.weather.apply_phase(0)
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,-8))
 await walk(Vector2(-12,-8))
 await walk(Vector2(-15,-11.8))
 check(not n.covered(m.avatar.position),"outside not sheltered")
 await walk(Vector2(-19,-11.8))
 check(n.covered(m.avatar.position) and m.covered_civic_space(m.avatar.position) and m.weather.inside_shelter_at(m.avatar.position),"inside physical roof shelter")
 check(absf(m.avatar.position.y-n.FLOOR)<.08,"walkable mineral foundation")
 await walk(Vector2(-20.45,-11.8))
 check(n.interaction_ready(m.avatar) and m.offer_btn.text=="Regar vivero" and m.offer_btn.visible and not m.offer_btn.disabled,"near contextual button")
 check(m.region_name()=="Interior · Vivero del Alba","interior region")
 var snap:Dictionary=m.pilot_state.state.duplicate(true);var save:=FileAccess.get_file_as_bytes(path);var backup:=FileAccess.get_file_as_bytes(path+".bak")
 # Same-tick global guard, without relying on frame cache.
 m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(not m.interact_primary() and not n.watered,"focus guard immediately denies")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames(3)
 await button_click()
 check(n.watered and n.cycles==1 and n.wet_art.visible and not n.dry_art.visible,"actual touch changes meshes once")
 check(n.state_label.text=="SEMILLAS · RIEGO COMPLETO" and not n.interaction_ready(m.avatar),"completed signal and action unavailable")
 check(not m.interact_primary() and n.cycles==1,"no duplicate irrigation")
 check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==save and FileAccess.get_file_as_bytes(path+".bak")==backup,"no ledger/save change")
 var space=m.world.get_world_3d().direct_space_state
 for x in [-21.4,-20.0,-18.6]:
  var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,5,-11.8),Vector3(x,1,-11.8),1))
  check(not hit.is_empty() and hit.collider==n.solid and hit.position.y>=n.ROOF_BOTTOM,"real solid roof")
 for i in range(55):
  var x:=lerpf(n.RAMP.position.x,n.RAMP.end.x,i/54.)
  var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,1.05,-11.8),Vector3(x,-2,-11.8),1))
  check(not hit.is_empty() and hit.position.y>=m.expansion.ground_height(x,-11.8)-.02 and hit.position.y<=n.FLOOR+.01,"safe continuous ramp")
 m.weather.apply_phase(34);await frames(hz/4)
 check(m.weather.inside_shelter_at(m.avatar.position) and n.cycles==1,"storm stays sheltered")
 m.weather.apply_phase(0)
 await walk(Vector2(-15,-11.8))
 check(not n.covered(m.avatar.position) and not n.interaction_ready(m.avatar),"exit intact")
 await walk(Vector2(-12,-8))
 print("PASS V65 nursery ",hz," Hz ",checks," checks ",walked,"m actual touch")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
