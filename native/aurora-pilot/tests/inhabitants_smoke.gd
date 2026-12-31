extends SceneTree
var m
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frame():
 await physics_frame
 for n in m.inhabitants.members:
  check(n.position.y > -1.0 and n.position.y < 2.2,"physical ground support")
  check(n.travelled<1000.0,"bounded NPC path")
func frames(count:int):
 for i in range(count):await frame()
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)
func walk(dir:Vector2,stop:Callable,limit:int=1700):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+r,r)
 check(m.move_id==12,"real joystick input")
 var got:=false
 for i in range(limit):
  await frame()
  if stop.call():got=true;break
 touch(12,p+r,false)
 await frames(10)
 check(got and m.avatar.is_on_floor() and m.recovery_count==0,"continuous route milestone")
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://npc-v11-test-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 await frames(20)
 var robot=m.inhabitants.members[0]
 var astral=m.inhabitants.members[1]
 check(robot.model_triangles<1400 and astral.model_triangles<1400,"bounded model geometry")
 await frames(620)
 check(robot.travelled>4 and astral.travelled>4 and robot.reached_stations>=1 and astral.reached_stations>=1,"autonomous real movement and stops")
 var prev:Vector2=robot.horizontal()
 m.weather.elapsed=36.0;m.weather.apply_phase(36.0)
 await frames(90)
 check(robot.rain_active and astral.rain_active and robot.station_index in [0,1] and astral.station_index in [0,1],"rain selects purpose stations")
 check(robot.horizontal().distance_to(prev)>.2,"actual movement in rain")
 # Approach robot from central north road; robot keeps moving until player enters its space.
 await walk(Vector2(-1,0),func():return m.avatar.position.z<=-15)
 await walk(Vector2(0,1),func():return robot.talk_ready() or m.avatar.position.x<=-21)
 if not robot.talk_ready():
  # Follow the real target using only joystick movement along the two axes.
  for i in range(6):
   if robot.talk_ready():break
   var d:Vector2=robot.horizontal()-Vector2(m.avatar.position.x,m.avatar.position.z)
   var direction:=Vector2(d.y,-d.x).normalized()
   await walk(direction,func():return robot.talk_ready(),200)
 check(robot.talk_ready() and m.talk_btn.visible and m.talk_btn.text.contains("T-07"),"contextual talk near real robot")
 var before:int=m.pilot_state.state.credits
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(21,p,true);touch(21,p,false)
 await frames(3)
 check(robot.greetings==1 and m.dialogue_label.text.contains("T-07") and m.pilot_state.state.credits==before,"actual Spanish touch dialogue, no fabricated transaction")
 m.weather.elapsed=0.0;m.weather.apply_phase(0.0)
 await frames(4)
 touch(21,p,true);touch(21,p,false);await frames(3)
 check(robot.greetings==2 and m.dialogue_label.text.contains("conocemos"),"session memory changes dialogue")
 # Move east across clear northern terrain, then south on main road to avoid the market and clinic masses.
 await walk(Vector2(0,-1),func():return m.avatar.position.x>=0)
 await walk(Vector2(1,0),func():return m.avatar.position.z>=46)
 await walk(Vector2(0,-1),func():return astral.talk_ready() or m.avatar.position.x>=22)
 if not astral.talk_ready():
  var d:Vector2=astral.horizontal()-Vector2(m.avatar.position.x,m.avatar.position.z)
  await walk(Vector2(d.y,-d.x).normalized(),func():return astral.talk_ready(),240)
 check(astral.talk_ready() and m.talk_btn.visible and m.talk_btn.text.contains("Aylin"),"second actual new resident available")
 p=m.talk_btn.get_global_rect().get_center()
 touch(21,p,true);touch(21,p,false);await frames(3)
 check(astral.greetings==1 and m.dialogue_label.text.contains("Aylin") and m.pilot_state.state.credits==before,"second physical Spanish touch dialogue")
 print("PASS inhabitants: robot ",robot.model_triangles," base triangles/",robot.model_surfaces," surfaces; astral ",astral.model_triangles,"/",astral.model_surfaces,"; robot patrol ",robot.travelled," m; astral ",astral.travelled," m; rain and physical touch conversation. Session-local only, no FPS claim")
 quit(0)
