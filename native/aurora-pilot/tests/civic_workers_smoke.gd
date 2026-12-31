extends SceneTree
var m
var walked:=0.0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)
func frames(n:int):
 for i in range(n):await physics_frame
func walk(dir:Vector2,stop:Callable):
 var h:Control=m.touch_hud;var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82);var r:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+r,r);check(m.move_id==12,"touch joystick")
 var got:=false
 var last:Vector3=m.avatar.position
 for i in range(900):
  await physics_frame
  var step:=last.distance_to(m.avatar.position);check(step<.25 and m.recovery_count==0,"continuous movement")
  walked+=step;last=m.avatar.position
  if stop.call():got=true;break
 touch(12,p+r,false);await frames(15)
 check(got and m.avatar.is_on_floor(),"milestone "+str(m.avatar.position))
func walk_x(x:float):
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x)
func walk_z(z:float):
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z)
func milestone(stage:String,max_frames:int):
 for i in range(max_frames):
  await physics_frame
  if m.pilot_state.civic_snapshot().stage==stage:return
 check(false,"stage "+stage+" stuck at "+str(m.civic_workers.oren.position)+" / "+str(m.civic_workers.maia.position)+" routes "+str(m.civic_workers.oren.route)+" / "+str(m.civic_workers.maia.route))
func load_world(path:String):
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path=path
 root.add_child(m)
 await frames(45)
func run():
 var path:="user://municipal_"+str(Time.get_ticks_usec())+".save"
 await load_world(path)
 check(m.civic_workers!=null,"workers present")
 check(m.pilot_state.state.schema_version==3,"lazy migration")
 print("spawn ",m.avatar.position)
 await walk_x(-16)
 await walk_z(4.45)
 print("dialogue pos ",m.avatar.position," / ",m.civic_workers.oren.position," ready ",m.civic_workers.oren.talk_ready()," floor ",m.avatar.is_on_floor()," / ",m.civic_workers.oren.is_on_floor())
 check(m.talk_btn.visible and m.talk_btn.text=="Hablar con Oren","actual nearby worker "+str(m.talk_btn.text))
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(99,p,true);touch(99,p,false)
 await frames(3)
 check(m.pilot_state.civic_snapshot().stage in ["requested","hauling"],"context dialogue activated")
 await milestone("hauling",300)
 await frames(35)
 check(m.civic_workers.oren.horizontal().distance_to(m.pilot_state.CIVIC_SOURCE)>.45,"collector in transit before reload")
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 var bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 await load_world(path)
 check(m.pilot_state.state==saved and bytes==FileAccess.get_file_as_bytes(path),"resume exact")
 await milestone("stocked",1500)
 var oren_dist:float=m.civic_workers.oren.travelled
 await milestone("delivering",2500)
 check(m.civic_workers.maia.cargo.visible,"visible builder cargo")
 await frames(35)
 check(m.civic_workers.maia.horizontal().distance_to(m.pilot_state.CIVIC_DEPOT)>.45,"builder in transit before reload")
 var builder_before:float=m.civic_workers.maia.travelled
 saved=m.pilot_state.state.duplicate(true)
 bytes=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 await load_world(path)
 check(m.pilot_state.state==saved and bytes==FileAccess.get_file_as_bytes(path) and m.civic_workers.maia.cargo.visible,"builder mid-haul reload exact")
 await milestone("complete",3000)
 check(m.civic_workers.panel.material_override.albedo_color==Color("#4f9b79"),"visible repair")
 check(m.pilot_state.civic_snapshot().installed==3 and m.pilot_state.state.credits==180 and m.pilot_state.state.xp==0,"exact finite materials")
 print("PASS actual touch ",walked," m; Oren ",oren_dist," m; Maia ",builder_before+m.civic_workers.maia.travelled," m; models ",m.civic_workers.oren.model_triangles+m.civic_workers.maia.model_triangles," tris")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
