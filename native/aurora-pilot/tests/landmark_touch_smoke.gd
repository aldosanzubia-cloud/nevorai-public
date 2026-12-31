extends SceneTree
var m
var traveled:=0.0
var samples:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var p:Vector3=m.avatar.position
 await physics_frame
 var q:Vector3=m.avatar.position
 var d:=Vector2(q.x-p.x,q.z-p.z).length()
 check(d<.25 and q.y>-1.2 and m.recovery_count==0,"continuous, no falling")
 traveled+=d;samples+=1
func frames(n:int):
 for i in range(n):await step()
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func stick(dir:Vector2,end:Callable):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82);var d:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+d,d)
 check(m.move_id==12 and m.touch_move.length()>.8,"actual screen joystick")
 var found:=false
 for i in range(1700):
  await step()
  if end.call():found=true;break
 touch(12,p+d,false);await frames(12)
 check(found and m.avatar.is_on_floor() and m.move_id<0,"physical milestone reached "+str(m.avatar.position))
func walk_x(x:float):
 if absf(m.avatar.position.x-x)<.2:return
 var plus:bool=x>m.avatar.position.x
 await stick(Vector2(0,-1 if plus else 1),func():return m.avatar.position.x>=x if plus else m.avatar.position.x<=x)
func walk_z(z:float):
 if absf(m.avatar.position.z-z)<.2:return
 var plus:bool=z>m.avatar.position.z
 await stick(Vector2(1 if plus else -1,0),func():return m.avatar.position.z>=z if plus else m.avatar.position.z<=z)
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m);await frames(36)
 await walk_x(0.0)
 await walk_z(10.4)
 await walk_x(10.35)
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var d:Vector2=Vector2(-1,0)*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+d,d)
 check(m.move_id==12,"actual joystick")
 await frames(100)
 touch(12,p+d,false);await frames(12)
 check(m.avatar.position.z>8.9 and m.avatar.position.z<9.9,"unchanged solid tower pedestal blocks player")
 await walk_z(10.4)
 await walk_x(0.0)
 await walk_z(7.0)
 await walk_x(-5.2)
 check(m.avatar.position.x<-5.0,"physical approach to north tree")
 print("PASS actual landmark touch route ",snappedf(traveled,.1),"m / ",samples," physics samples; solid tower and no recovery")
 quit(0)
