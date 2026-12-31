extends SceneTree
var m
var traveled:=0.0
func check(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func _initialize():call_deferred("run")
func touch(i:int,p:Vector2,pressed:bool)->void:
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2)->void:
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)
func frames(n:int)->void:
 for i in range(n):
  var before:Vector3=m.avatar.position
  await physics_frame
  var after:Vector3=m.avatar.position
  traveled+=before.distance_to(after)
  check(after.y>-1.2 and m.recovery_count==0 and before.distance_to(after)<.3,"continuous support, no teleport/fall")
func joystick(dir:Vector2,stop:Callable,limit:int)->void:
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+r,r)
 check(m.move_id==12 and m.touch_move.length()>.8,"actual touch joystick captured")
 var got:=false
 for i in range(limit):
  await frames(1)
  if stop.call():got=true;break
 touch(12,p+r,false)
 await frames(12)
 check(got and m.avatar.is_on_floor() and m.move_id<0 and m.touch_move==Vector2.ZERO,"physical milestone reached "+str(m.avatar.position))
func walk_x(x:float)->void:
 if absf(m.avatar.position.x-x)<.2:return
 var more:bool=x>m.avatar.position.x
 await joystick(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x,1800)
func walk_z(z:float)->void:
 if absf(m.avatar.position.z-z)<.2:return
 var more:bool=z>m.avatar.position.z
 await joystick(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z,1800)
func run()->void:
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://clinic-art-fixture.save"
 root.add_child(m);await frames(36)
 var art=m.world.get_node("AuroraClinicArt")
 var mi:MeshInstance3D=art.get_node("ClinicMedicalArt")
 check(mi.mesh.get_surface_count()==1 and art.triangles<=440,"one bounded batched mesh")
 check(mi.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no extra shadows")
 check(art.find_children("*","CollisionObject3D",true,false).is_empty(),"no clinic art collider")
 check(art.get_node("ClinicReceptionSign").text.contains("ATENCIÓN"),"Spanish station signage")
 await walk_x(3.4)
 await walk_z(32.9)
 check(not m.inside_clinic(),"outside before entry")
 m.weather.elapsed=36.0;m.weather.apply_phase(36.0);await frames(20)
 check(m.weather._rain.emitting,"rain active outside")
 await walk_x(8.20);await frames(20)
 check(m.inside_clinic() and m.avatar.position.distance_to(Vector3(8.65,m.avatar.position.y,33.3))<.40,"walk reached real reception station "+str(m.avatar.position))
 check(m.audio.classify_surface(m.avatar.position)=="interior" and not m.weather._rain.emitting,"roof and indoor audio retained")
 check(m.avatar.is_on_floor(),"station supported")
 await walk_x(3.4);await frames(20)
 check(not m.inside_clinic() and m.weather._rain.emitting,"physical exit and open rain maintained")
 print("PASS actual clinic art route ",traveled," m; ",art.triangles," base triangles, one mesh surface + Spanish Label3D, no collider/light.")
 quit(0)
