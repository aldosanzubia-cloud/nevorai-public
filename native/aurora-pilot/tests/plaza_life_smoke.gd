extends SceneTree
var m
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await physics_frame
func touch(pressed:bool,cancelled:=false):
 var e:=InputEventScreenTouch.new()
 e.index=42;e.pressed=pressed;e.position=m.talk_btn.get_global_rect().get_center();e.canceled=cancelled
 m.get_viewport().push_input(e,true)
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v58-plaza-smoke-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m);await frames(30)
 var plaza=m.plaza_life
 check(is_instance_valid(plaza) and plaza.enabled and plaza.members.size()==2,"exact original civilian pair")
 var a=plaza.members[0];var b=plaza.members[1]
 check(a.citizen_name=="Nemi" and b.citizen_name=="Ivo","individual names")
 var start_state:Dictionary=m.pilot_state.state.duplicate(true)
 var met:=false
 for i in range(900):
  await physics_frame
  for npc in [a,b]:
   check(npc.is_on_floor() and npc.position.z>=51.45 and npc.position.z<=53.6,"physical bounded ground routine")
   check(npc.collision_layer==4 and npc.collision_mask==7,"physical civilian collision")
  check(a.horizontal().distance_to(b.horizontal())>=1.1,"disjoint paths and meeting distance")
  if a.phase=="meeting" and b.phase=="meeting":
   met=true
   check(a.arrived() and b.arrived(),"only grounded arrivals count")
  if plaza.meetings>=1:break
 check(met and plaza.meetings==1 and a.travelled>3.3 and b.travelled>3.5,"physical walk meeting then round")
 # Isolate the narrow conversation fixture; actual dialogue is triggered
 # through the native touch action, never by manually calling dialogue.
 var p:Vector2=a.horizontal()+Vector2(-.95,0)
 m.avatar.position=Vector3(p.x,m.expansion.ground_height(p.x,p.y)+.055,p.y)
 m.avatar.velocity=Vector3.ZERO
 await frames(15)
 check(a.talk_ready() and m.talk_btn.visible and m.talk_btn.text=="Hablar con Nemi","context dialogue action")
 check(a.art.visible and a.art.loaded and a.art.surfaces==2 and a.art.selected_triangles<=5670,"rendered bounded civilian rig")
 var at:Vector2=a.horizontal()
 await frames(35)
 check(a.horizontal().distance_to(at)<.04 and a.duty=="Cede el paso","yields while visitor is close")
 touch(true);touch(false,true);await frames(3)
 check(a.greetings==0,"cancelled touch")
 touch(true);touch(false);await frames(3)
 check(a.greetings==1 and m.dialogue_label.text.begins_with("Nemi:"),"explicit touch speaks once")
 m.avatar.position=Vector3(.5,m.expansion.ground_height(.5,49.0)+.055,49.0)
 m.avatar.velocity=Vector3.ZERO
 m.weather.elapsed=36.0;m.weather.apply_phase(36.0)
 await frames(480)
 check(plaza.rain_active and a.phase=="rain_pause" and b.phase=="rain_pause","rain interrupts and pauses open-air routine")
 check(a.horizontal().distance_to(a.route[0])<.15 and b.horizontal().distance_to(b.route[0])<.15,"actual return to home station")
 var count:int=plaza.meetings
 m.weather.elapsed=0.0;m.weather.apply_phase(0.0)
 await frames(480)
 check(not plaza.rain_active and plaza.meetings>count,"clear weather resumes dry meetings")
 for key in start_state:
  if key not in ["local_market_stock","residents","health","garden"]:check(m.pilot_state.state[key]==start_state[key],"no new ledger mutation "+key)
 check(m.pilot_state.state.keys().size()==start_state.keys().size(),"no state schema changes")
 print("PASS plaza life ",checks," checks; actual routes ",a.travelled," / ",b.travelled," m, ",plaza.meetings," meetings. Desktop headless, not Android graphics/FPS.")
 quit(0)
