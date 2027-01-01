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
func click():
 check(m.offer_btn.visible and not m.offer_btn.disabled,"contextual primary action")
 var p:Vector2=m.offer_btn.get_global_rect().get_center();touch(99,p,true);touch(99,p,false)
 await frames(10)
func run():
 var path:="user://works_gate_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(45)
 var st=m.pilot_state
 check(st.state.schema_version==3 and not st.state.has("works"),"untouched old schema")
 check(not st.work_action("wood",Vector2.ZERO,true,true),"out of range")
 check(not st.work_action("wood",st.WOOD_POINT,false,true),"airborne denied")
 check(not st.work_action("wood",st.WOOD_POINT,true,false),"occluded denied")
 check(not st.work_action("build",st.WORK_POINT,true,true),"no free build")
 await walk_x(-14.9);await walk_z(19)
 check(m.offer_btn.text=="Recoger madera","wood button");await click()
 check(st.state.schema_version==4 and st.work_snapshot().wood==2 and not m.works.wood.visible,"one wood gather")
 check(not st.work_action("wood",st.WOOD_POINT,true,true),"duplicate denied")
 # V37: the former z=10 straight crossing now meets the solid hall.
 # Continue around its south edge along the physical avenue.
 await walk_z(16.0);await walk_x(17);await walk_z(8)
 check(m.offer_btn.text=="Recoger piedra","stone button");await click()
 check(st.work_snapshot().stone==2 and not m.works.stone.visible,"one stone gather")
 await walk_x(0);await walk_z(46);await walk_x(-12)
 check(m.offer_btn.text=="Restaurar refugio","physical build button");await click()
 var w:Dictionary=st.work_snapshot()
 check(w.built and w.wood==0 and w.stone==0 and m.works.completed.visible,"materials consumed and visible built")
 check(st.state.revision==3 and st.state.credits==180 and st.state.xp==0 and st.state.gear.is_empty(),"legacy ledger unaffected")
 check(not st.work_action("build",st.WORK_POINT,true,true),"duplicate build denied")
 var forged:Dictionary=st.state.duplicate(true);forged.works.wood=2
 check(not st.validate_snapshot(forged),"impossible material balances rejected")
 var exact:Dictionary=st.state.duplicate(true);var bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(45)
 check(m.pilot_state.state==exact and bytes==FileAccess.get_file_as_bytes(path) and m.works.completed.visible and not m.works.wood.visible and not m.works.stone.visible,"persisted build exact")
 print("PASS works: ",walked,"m actual touch; wood/stone/build/debit/save+reload")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
