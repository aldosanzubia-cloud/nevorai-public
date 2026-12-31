extends SceneTree
var m
var traveled:=0.0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(count:int):
 for i in range(count):await process_frame
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r;m.get_viewport().push_input(e,true)
func walk(dir:Vector2,stop:Callable,limit:int=1800):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82);var r:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+r,r)
 check(m.move_id==12,"actual touch joystick input")
 var got:=false
 for i in range(limit):
  var old:Vector3=m.avatar.position
  await physics_frame
  traveled+=m.avatar.position.distance_to(old)
  check(m.avatar.position.distance_to(old)<.25 and m.recovery_count==0,"physical continuous path")
  if stop.call():got=true;break
 touch(12,p+r,false)
 for i in range(12):await physics_frame
 check(got and m.avatar.is_on_floor(),"physical walking milestone")

func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://grass-v15-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 await frames(30)
 var grass=m.world.get_node("AuroraGrassTufts")
 m.quality.set_mode(0,false);await frames(24)
 check(not grass.near_flags[0] and grass.batches[0].multimesh.visible_instance_count==4,"far patch bound")
 # Use known central walking route, then leave road toward NW edge.
 await walk(Vector2(0,1),func():return m.avatar.position.x<=0)
 await walk(Vector2(-1,0),func():return m.avatar.position.z<=8)
 await walk(Vector2(0,1),func():return m.avatar.position.x<=-4.5)
 await frames(24)
 check(grass.near_flags[0] and grass.batches[0].multimesh.visible_instance_count==12,"near low density by actual touch")
 for i in [1,2,0]:
  m.quality.set_mode(i,false);await frames(24)
  check(grass.near_flags[0] and grass.batches[0].multimesh.visible_instance_count==grass.NEAR_COUNTS[i],"near profile density")
 await walk(Vector2(0,-1),func():return m.avatar.position.x>=0)
 await walk(Vector2(1,0),func():return m.avatar.position.z>=26)
 await frames(24)
 check(not grass.near_flags[0] and grass.batches[0].multimesh.visible_instance_count==4,"far restored after physical departure")
 print("PASS physical touch grass density route ",traveled,"m, 4→12/28/48→4; no handset FPS measurement")
 quit(0)
