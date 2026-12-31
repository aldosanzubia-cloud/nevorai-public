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
func click(btn:Button):
 check(btn.visible and not btn.disabled,"contextual action "+btn.text)
 var p:Vector2=btn.get_global_rect().get_center();touch(99,p,true);touch(99,p,false)
 await frames(8)
func follow_robot():
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 touch(12,p,true)
 var last:Vector3=m.avatar.position
 var reached:=false
 for i in range(900):
  var delta:Vector2=m.impact_quest.robot.horizontal()-Vector2(m.avatar.position.x,m.avatar.position.z)
  var rr:Vector2=Vector2(delta.y,-delta.x).normalized()*70.0*h.scale_ui
  drag(12,p+rr,rr)
  await physics_frame
  var step:=last.distance_to(m.avatar.position);check(step<.25 and m.recovery_count==0,"continuous tracking")
  walked+=step;last=m.avatar.position
  if delta.length()<1.35 and m.impact_quest.robot_ready():reached=true;break
 touch(12,p,false);await frames(15)
 check(reached and m.impact_quest.robot_ready(),"T-07 contact "+str(m.avatar.position)+" "+str(m.impact_quest.robot.position))
func load_world(path:String):
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(45)
func run():
 var path:="user://impact_survey_"+str(Time.get_ticks_usec())+".save"
 await load_world(path)
 var st=m.pilot_state
 check(not st.state.has("impact_quest") and not m.impact_quest.marker,"no quest before event")
 m.weather.set_process(false);m.weather.apply_phase(0.0)
 # Trigger the original meteorite by its physical touch gate, no seed/teleport.
 await walk_x(0);await walk_z(-12);await walk_x(14.2)
 check(m.offer_btn.text=="Observar meteorito","existing event action")
 await click(m.offer_btn);await frames(625)
 check(m.meteorite.phase=="complete" and st.state.has("meteorite"),"existing event completed")
 check(not st.state.has("impact_quest") and not m.impact_quest.marker,"quest not automatic")
 await walk_x(-14.0)
 await follow_robot()
 check(m.talk_btn.text=="Hablar con T-07","physical robot contact")
 var bytes:=FileAccess.get_file_as_bytes(path)
 await click(m.talk_btn)
 check(m.talk_btn.text=="Aceptar misión" and not st.state.has("impact_quest") and bytes==FileAccess.get_file_as_bytes(path),"offer is only dialogue")
 m.clear_touch();await frames(2)
 check(m.talk_btn.text=="Hablar con T-07","focus interruption cancels offer")
 await click(m.talk_btn);await click(m.talk_btn)
 check(st.state.schema_version==10 and st.impact_quest_snapshot().stage=="accepted" and m.impact_quest.marker!=null and st.state.xp==0 and st.state.credits==180,"explicit accept + marker")
 check(m.hud.text.contains("Escáner 115") and not m.impact_quest.scan_ready(),"market guidance without tool")
 var accepted:Dictionary=st.state.duplicate(true);bytes=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free();await load_world(path)
 st=m.pilot_state
 check(st.state==accepted and FileAccess.get_file_as_bytes(path)==bytes and m.impact_quest.marker!=null,"accepted save exact")
 # Fresh spawn still on street, walk through actual market entrance and buy scanner.
 await walk_x(9.45)
 check(m.trade_range() and m.offer_btn.text=="Ver escáner","cashier scanner")
 await click(m.offer_btn);await click(m.confirm_btn)
 check(st.state.gear==["scanner"] and st.state.credits==65 and st.state.schema_version==10,"scanner purchased through intact old ledger")
 await walk_x(3.5);await walk_z(20.0);await walk_x(13.5);await walk_z(19.5);await walk_x(15.0);await walk_z(7.0);await walk_z(-9.0)
 check(m.offer_btn.text=="Escanear impacto" and m.impact_quest.scan_ready(),"physical scanner at safe survey node "+str(m.avatar.position)+" "+m.offer_btn.text)
 var old_col:Color=m.impact_quest.signal_material.albedo_color
 await click(m.offer_btn)
 check(st.state.xp==10 and st.state.credits==65 and st.impact_quest_snapshot().stage=="recorded" and st.state.revision==3,"one record and reward")
 check(m.impact_quest.signal_material.albedo_color!=old_col and m.impact_quest.notice.text.contains("REGISTRO MUNICIPAL"),"actual visual marker changes")
 check(not st.impact_quest_scan(st.IMPACT_QUEST_ID,st.IMPACT_QUEST_POINT,true,true),"double scan denied")
 var saved:Dictionary=st.state.duplicate(true);bytes=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free();await load_world(path)
 check(m.pilot_state.state==saved and bytes==FileAccess.get_file_as_bytes(path) and m.impact_quest.notice.text.contains("REGISTRO MUNICIPAL") and m.meteorite.phase=="complete","permanent record & old crater exact")
 print("PASS V21 Ecos del impacto: ",walked," m actual touch, actual meteorite / T-07 / scanner / persistent record, +10 XP once, no credits granted")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
