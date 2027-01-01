extends SceneTree
## Native scene, genuine HUD touch path, no physical Android device claim.
var m
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,what:String):
 checks+=1
 if not ok:push_error(what);quit(1);assert(ok,what)
func frames(n:int):
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,down:bool):
 var e:=InputEventScreenTouch.new()
 e.index=i;e.position=p;e.pressed=down
 m.get_viewport().push_input(e,true)
func tap(i:int,p:Vector2):
 touch(i,p,true);touch(i,p,false)
func cancel(i:int,p:Vector2):
 var e:=InputEventScreenTouch.new()
 e.index=i;e.position=p;e.pressed=false;e.canceled=true
 m.get_viewport().push_input(e,true)
func drag(i:int,at:Vector2,delta:Vector2):
 var e:=InputEventScreenDrag.new()
 e.index=i;e.position=at;e.relative=delta
 m.get_viewport().push_input(e,true)
func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m);await frames(30)
 var map=m.minimap;var h=m.touch_hud
 check(is_instance_valid(map),"map exists")
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();await frames(5)
 check(map.available and map.visible and map.toggle.visible,"map default visible")
 print("map ",map.panel_rect," roads ",map.road_polygons.size()," points ",map.landmarks)
 check(map.panel_rect==Rect2(768,72,330,210),"normal panel")
 check(map.toggle.get_rect()==Rect2(768,18,126,44),"normal button")
 check(map.mouse_filter==Control.MOUSE_FILTER_IGNORE,"passive map")
 check(not h.is_ui_hit(map.panel_rect.get_center()),"passive map allows camera")
 check(map.world_bounds==Rect2(-24,-21,68,76),"exact L-shaped world")
 check(map.landmarks.size()==8 and map.routes.size()==6 and map.road_polygons.size()>8,"real POIs, routes, actual road triangles")
 check(not map.inside_map(Vector2(35,0)) and map.inside_map(Vector2(35,40)),"exclude unbuilt pocket area")
 for place in map.landmarks:
  var p:Vector2=place.point
  check(map.inside_map(p) and map.plot_to_world(map.world_to_plot(p)).distance_to(p)<.0001,"projection accurate")
 var counts:int=map.sample_count
 var p0:Vector3=m.avatar.global_position
 var drag_start:Vector2=h.joystick_center
 touch(6,drag_start,true);drag(6,drag_start+Vector2(0,-h.joystick_radius*.85),Vector2(0,-h.joystick_radius*.85))
 await frames(60)
 touch(6,drag_start,false);await frames(14)
 check(m.avatar.global_position.distance_to(p0)>1.0,"genuine native touch displacement")
 check(map.player_point.distance_to(Vector2(m.avatar.global_position.x,m.avatar.global_position.z))<.15,"map follows position")
 check(map.sample_count-counts>=10 and map.sample_count-counts<=14,"bounded sampling")
 # Button owns only its touch; passive card supports camera drag.
 var t:Vector2=map.toggle.get_rect().get_center()
 tap(7,t);check(not map.visible and not map.desired_open and map.toggle.visible,"toggle closed")
 var before:int=map.sample_count;await frames(20);check(map.sample_count==before,"hidden no samples")
 tap(7,t);check(map.visible and map.desired_open,"toggle reopened")
 var yaw:float=m.yaw
 var look:Vector2=map.panel_rect.get_center()
 touch(8,look,true);drag(8,look+Vector2(24,0),Vector2(24,0));touch(8,look,false)
 check(not is_equal_approx(yaw,m.yaw),"look gestures work over card")
 # Opening settings clears held map action; its release must not toggle.
 touch(9,t,true);m.quality.set_menu_open(true);await frames(2)
 check(not map.available and not map.toggle.visible,"quality modal hides map")
 m.quality.set_menu_open(false);await frames(3);touch(9,t,false)
 check(map.visible and map.desired_open,"no stale toggle")
 var prev:int=map.sample_count
 map.notification(NOTIFICATION_APPLICATION_PAUSED)
 map.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
 await frames(20)
 check(map.sample_count==prev and map.suspended,"focus alone cannot resume paused map")
 map.notification(NOTIFICATION_APPLICATION_RESUMED);await frames(20)
 check(map.sample_count>prev and not map.suspended,"resume sampling")
 for fixture in [[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(390,780),Rect2(0,44,390,702)]]:
  h.apply_layout(fixture[0],fixture[1]);m.sync_quality_layout();await frames(3)
  check(not map.visible and not map.toggle.visible,"narrow/portrait hide")
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();await frames(4)
 check(map.visible and map.toggle.visible,"restore normal")
 print("PASS recovered V56 minimap ",checks," checks; native touch ",p0.distance_to(m.avatar.global_position),"m; no phone FPS.")
 quit(0)
