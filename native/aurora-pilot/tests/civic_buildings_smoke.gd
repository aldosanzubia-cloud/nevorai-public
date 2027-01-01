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

func verify_region(id:String,floor:float):
 check(m.civic_buildings.inside_id(m.avatar.position)==id,"inside id "+str(m.avatar.position))
 check(m.avatar.is_on_floor() and absf(m.avatar.position.y-floor)<.13,"physical floor")
 check(m.region_name().begins_with("Interior"),"interior HUD")
 # Real touch look, wall collision prevents spring arm continuing beyond a wall.
 var p:=Vector2(900,300);var old_yaw:float=m.yaw
 touch(17,p,true);check(m.look_id==17,"touch camera admitted")
 drag(17,p+Vector2(65,0),Vector2(65,0));await frames(15)
 check(absf(m.yaw-old_yaw)>.1,"touch camera turned")
 touch(17,p+Vector2(65,0),false);await frames(15)
 check(m.arm.get_hit_length()<3.99 and m.arm.get_hit_length()>0,"camera safe arm length")
 print(id," floor=",m.avatar.position.y," expected=",floor," arm=",m.arm.get_hit_length())
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m);await frames(45)
 print("bounds floor=",m.civic_buildings.heights," triangles=",m.civic_buildings.triangle_count," physical shapes=",m.civic_buildings.collision_count)
 check(m.civic_buildings.collision_count==26,"26 physical shapes")
 var args:=OS.get_cmdline_user_args();m.quality.set_mode(int(args[0]) if not args.is_empty() else 1,false)
 check(m.expansion.legacy_ground_faces==14484 and m.expansion.ground_faces==15844 and m.expansion.core_ground_faces==4680,"old terrain counts")
 check(absf(m.civic_buildings.floor_top("depot")-.326069128)<.0001 and absf(m.civic_buildings.floor_top("workshop")-.056457295)<.0001,"exact restored floor elevations")
 await walk_x(0);await walk_z(2.8);await walk_x(-12);await walk_z(-1.2)
 await verify_region("depot",m.civic_buildings.floor_top("depot"))
 m.yaw=-PI/2;m.update_look()
 await walk_z(2.8)
 check(not m.civic_buildings.inside_building(m.avatar.position),"depot exit")
 await walk_x(0);await walk_z(41.3);await walk_x(-12);await walk_z(38.4)
 await verify_region("workshop",m.civic_buildings.floor_top("workshop"))
 m.yaw=-PI/2;m.update_look()
 await walk_z(41.4)
 check(not m.civic_buildings.inside_building(m.avatar.position),"workshop exit")
 await walk_x(0);await walk_z(26)
 print("PASS civic buildings preset ",m.quality.current_mode,": ",walked,"m actual touch; floor, entrance, exit, interior labels, camera, old core return")
 quit(0)
