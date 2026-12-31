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
func commission_milestone(stage:String,n:int):
 for i in range(n):
  await physics_frame
  if m.pilot_state.commission_snapshot().stage==stage:return
 check(false,"commission stage stuck "+stage+" / "+str(m.civic_workers.maia.position)+" "+str(m.civic_workers.maia.route))
func tap_talk():
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(99,p,true);touch(99,p,false)
 await frames(3)
func run():
 var path:="user://commission_"+str(Time.get_ticks_usec())+".save"
 # Historical completed municipal ledger is a fixture, not a shortcut in game.
 var S=load("res://scripts/synthetic_state.gd");var st=S.new()
 st.enable_local_save(path)
 check(st.civic_activate("oren",S.CIVIC_SOURCE,S.CIVIC_SOURCE,true,true),"fixture civic order")
 check(st.civic_action("oren","collect",S.CIVIC_SOURCE,true),"fixture collect")
 check(st.civic_action("oren","deposit",S.CIVIC_DEPOT,true),"fixture deposit")
 check(st.civic_action("maia","withdraw",S.CIVIC_DEPOT,true),"fixture withdraw")
 check(st.civic_action("maia","repair",S.CIVIC_WORKSHOP,true),"fixture complete")
 var old:=FileAccess.get_file_as_bytes(path)
 await load_world(path)
 check(m.pilot_state.state==st.state and FileAccess.get_file_as_bytes(path)==old,"exact old save loaded")
 check(m.civic_workers.commission_site==null,"no site before consent")
 await walk_x(-16.5)
 await walk_z(41.42)
 await walk_x(-12)
 await walk_z(39.65)
 print("Maia contact ",m.avatar.position," worker ",m.civic_workers.maia.position," ready ",m.civic_workers.maia.talk_ready())
 check(m.talk_btn.visible and m.talk_btn.text=="Hablar con Maia","real Maia talk button")
 old=FileAccess.get_file_as_bytes(path)
 await tap_talk()
 print("quote state ",m.talk_btn.text," credits ",m.pilot_state.state.credits," quote ",m.civic_workers.quote_seconds," dialogue ",m.dialogue_label.text," bytes eq ",FileAccess.get_file_as_bytes(path)==old)
 check(m.talk_btn.text=="Confirmar 20 Vélix" and m.pilot_state.state.credits==180 and FileAccess.get_file_as_bytes(path)==old,"quote side effect free")
 m.clear_touch()
 await frames(2)
 check(m.talk_btn.text=="Hablar con Maia","cancel focus quote")
 await tap_talk()
 check(m.talk_btn.text=="Confirmar 20 Vélix","fresh quote")
 await tap_talk()
 check(m.pilot_state.state.credits==160 and m.pilot_state.state.schema_version==8 and m.pilot_state.commission_snapshot().stage=="ordered","once explicit paid")
 check(m.civic_workers.commission_site!=null and m.civic_workers.commission_site.triangle_count==0,"order marker only, no premature construction")
 check(m.civic_workers.maia.cargo.visible,"prefab cargo visibly carried")
 # Leave the doorway, do not block the worker.
 await walk_z(41.6)
 await walk_x(-15.6)
 await commission_milestone("foundation",1800)
 check(m.civic_workers.commission_site.installed==1 and m.civic_workers.commission_site.collision_count==0,"foundation stage only")
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 var bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free();await load_world(path)
 check(m.pilot_state.state==saved and bytes==FileAccess.get_file_as_bytes(path) and m.civic_workers.commission_site.installed==1,"exact foundation reload")
 await commission_milestone("roof_loaded",1800)
 check(m.civic_workers.maia.cargo.visible,"roof carried from workshop")
 var prev:float=m.civic_workers.maia.travelled
 await commission_milestone("complete",1800)
 check(m.civic_workers.maia.travelled-prev>5.0,"actual second delivery")
 var site=m.civic_workers.commission_site
 check(site.finished and site.collision_count==5 and site.triangle_count==204 and site.surface_count==3,"bounded physical pavilion completion")
 check(m.pilot_state.state.credits==160 and m.pilot_state.state.civic==st.state.civic and m.pilot_state.state.works==st.state.works,"single payment and old ledgers intact")
 saved=m.pilot_state.state.duplicate(true)
 bytes=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free();await load_world(path)
 check(m.pilot_state.state==saved and bytes==FileAccess.get_file_as_bytes(path) and m.civic_workers.commission_site.finished and m.civic_workers.commission_site.collision_count==5,"exact completed reload")
 # Physically enter the finished canopy; roof is active only after construction.
 await walk_x(-16.5)
 await walk_z(49.0)
 await walk_x(-6.5)
 check(m.civic_workers.covered(m.avatar.position) and m.audio.inside_any_shelter(m.avatar.position),"actual pavilion roof shelter")
 m.weather.set_process(false);m.weather.elapsed=40.0
 m.weather.apply_phase(40.0)
 m.weather._process(0.0)
 check(not m.weather._rain.visible and not m.weather._rain.emitting,"covered rain suppression")
 await walk_x(-3.9)
 m.weather._process(0.0)
 check(not m.civic_workers.covered(m.avatar.position) and m.weather._rain.visible,"rain resumes on physical exit")
 print("PASS V19 physical quote, payment and staged builder route; player travel ",walked," m; stage reloads exact; 204 triangles / 3 surfaces / 5 collisions")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
