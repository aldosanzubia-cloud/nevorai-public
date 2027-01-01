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
 var path:="user://fabrication_gate_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(45)
 var st=m.pilot_state
 check(st.state.schema_version==3 and not st.state.has("fabrication"),"initial schema unchanged")
 await walk_x(-13.5);await walk_z(14.9)
 check(m.offer_btn.text=="Recoger recortes","wood cache action "+str(m.avatar.position)+" "+m.offer_btn.text);await click()
 check(st.state.schema_version==9 and st.fabrication_snapshot().wood==1 and not m.fabrication.wood.visible,"physical cache consumed")
 # V37: the former z=10 straight crossing now meets the solid hall.
 # Continue around its south edge along the physical avenue.
 await walk_z(15.05);await walk_x(21);await walk_z(29);await walk_x(16.1)
 check(m.offer_btn.text=="Recoger fragmentos","stone cache action "+str(m.avatar.position)+" "+m.offer_btn.text);await click()
 check(st.fabrication_snapshot().stone==1 and not m.fabrication.stone.visible,"physical stone taken")
 await walk_z(41.42);await walk_x(-12);await walk_z(36.45);await walk_x(-13.05)
 check(m.offer_btn.text=="Fabricar kit","workbench action "+str(m.avatar.position)+" "+m.offer_btn.text);await click()
 var f:Dictionary=st.fabrication_snapshot()
 check(f.crafted and f.wood==0 and f.stone==0 and f.kit==1 and m.fabrication.kit.visible,"physical crafting consumes exact supplies")
 await walk_x(-12);await walk_z(41.42);await walk_x(-16.4);await walk_z(25.96);await walk_x(9.45)
 check(m.offer_btn.text=="Vender kit" and m.trade_range(),"actual cashier action "+str(m.avatar.position)+" "+m.offer_btn.text)
 var bytes:=FileAccess.get_file_as_bytes(path)
 await click()
 check(m.offer_btn.text=="Confirmar +8 Vélix" and st.state.credits==180 and FileAccess.get_file_as_bytes(path)==bytes,"side effect free quote")
 m.clear_touch();await frames(2)
 check(m.offer_btn.text=="Vender kit","focus invalidation")
 await click();await click()
 f=st.fabrication_snapshot()
 check(st.state.credits==188 and st.state.revision==4 and f.kit==0 and f.market_received==1 and m.fabrication.delivered.visible,"exact sale transfer")
 check(m.offer_btn.text=="Ver escáner" and not st.fabrication_action("sell",st.FAB_MARKET,true,true,true),"scanner available, duplicate sale denied")
 check(st.work_snapshot()==st.empty_works() and st.civic_snapshot().stage=="idle" and st.commission_snapshot().stage=="idle","other resource ledgers intact")
 var saved:Dictionary=st.state.duplicate(true);bytes=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(45)
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==bytes and m.fabrication.delivered.visible and not m.fabrication.wood.visible and not m.fabrication.stone.visible,"exact reload")
 print("PASS V20 fabrication: ",walked,"m actual touch; 2 gathers, craft, confirmed sale, Vélix 180→188, exact reload")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
