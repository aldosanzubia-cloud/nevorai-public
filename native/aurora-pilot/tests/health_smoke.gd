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
 for i in range(1200):
  await physics_frame
  var step:=last.distance_to(m.avatar.position);check(step<.25 and m.recovery_count==0,"continuous movement")
  walked+=step;last=m.avatar.position
  if stop.call():got=true;break
 touch(12,p+r,false);await frames(12)
 check(got and m.avatar.is_on_floor(),"milestone "+str(m.avatar.position))
func walk_x(x:float):
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x)
func walk_z(z:float):
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z)
func click():
 check(m.offer_btn.visible and not m.offer_btn.disabled,"contextual primary action")
 var p:Vector2=m.offer_btn.get_global_rect().get_center();touch(99,p,true);touch(99,p,false)
 await frames(10)
func run():
 var path:="user://health_gate_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(90)
 var st=m.pilot_state
 check(st.state.schema_version==3 and not st.state.has("health"),"untouched original schema")
 check(not st.health_exposure("player",1.0,1.0,true,false),"insufficient dose")
 check(not st.health_exposure("player",150.0,1.0,true,true),"shelter blocks exposure")
 # Real deterministic full storm, deliberately pinned for regression instead
 # of waiting through many natural weather cycles.
 m.weather.elapsed=36;m.weather.apply_phase(36);m.weather.set_process(false)
 check(m.weather.rain_strength>.9,"actual storm")
 await walk_x(0.0)
 await walk_z(17.0)
 for i in range(32):
  if st.health_snapshot().condition=="fatigued":break
  await walk_z(38.0 if i%2==0 else 17.0)
 check(st.health_snapshot().condition=="fatigued" and st.health_snapshot().vitality==72 and st.health_snapshot("sair").condition=="fatigued","both physically exposed during storm")
 check(st.state.schema_version==5 and st.state.credits==180 and st.state.revision==0 and st.state.xp==0,"health independent of old receipts and credits")
 check(m.health.speed_multiplier()==.82 and not st.treat_health("player",Vector2.ZERO,true,true),"fatigue slows, no remote cure")
 var tired:Dictionary=st.state.duplicate(true);var bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(60);st=m.pilot_state
 check(st.state==tired and bytes==FileAccess.get_file_as_bytes(path),"fatigue persists exact")
 await walk_x(0.0);await walk_z(33.3);await walk_x(8.65)
 check(m.inside_clinic() and m.offer_btn.text=="Recibir atención","physical clinic entrance and button")
 await click();check(st.health_snapshot().vitality==100 and st.health_snapshot().condition=="well" and m.health.speed_multiplier()==1.0,"actual care and restored mobility")
 check(not m.health.clinic_ready() and st.health_snapshot().episodes==1 and st.health_snapshot().treatments==1,"duplicate denied")
 var forged:Dictionary=st.state.duplicate(true);forged.health.player.vitality=99
 check(not st.validate_snapshot(forged),"impossible health rejected")
 # Old economy/works after health migration must still succeed without a downgrade.
 check(st.work_action("wood",st.WOOD_POINT,true,true) and st.state.schema_version==5 and st.validate_snapshot(st.state),"material schema no downgrade")
 var exact:Dictionary=st.state.duplicate(true);bytes=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(30)
 check(m.pilot_state.state==exact and bytes==FileAccess.get_file_as_bytes(path),"treatment and original work persist")
 print("PASS health: ",walked,"m actual touch, storm fatigue both persons, clinic treatment, mobility, exact reload")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
