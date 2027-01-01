extends SceneTree
var host
var m
var hz:=60
var checks:=0
var path:String
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,pressed:bool,canceled:=false):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled
 root.push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d
 root.push_input(e,true)
func tap(b:Button,i:=19,canceled:=false):
 check(b.is_visible_in_tree() and not b.disabled,"visible button "+b.text)
 var p:=b.get_global_rect().get_center()
 touch(i,p,true);await frames(1);touch(i,p,false,canceled);await frames(4)
func point(n:Node3D)->Vector2:return Vector2(n.position.x,n.position.z)
func walk_main(target:Vector2):
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,anchor,true)
 for i in range(hz*12):
  var delta:=target-point(m.avatar)
  if delta.length()<.13:break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(delta.length()*1.75,.4,1.0)
  drag(21,anchor+d,d-previous);previous=d
  check(m.move_id==21,"actual main joystick")
  await frames(1)
 touch(21,anchor+previous,false);await frames(ceili(hz*.4))
 check(point(m.avatar).distance_to(target)<.33,"physical path to arena "+str(m.avatar.position))
func layouts(h):
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,8,984,580)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1])
  var r:Rect2=h.btn_return_aurora.get_global_rect()
  check(h.btn_return_aurora.visible and pair[1].encloses(r) and r.size.y>=44.0,"return contained on all six layouts")
  check(h.button_at(r.get_center())==h.btn_return_aurora,"return is direct touch target")
  for b:Control in [h.btn_sound,h.btn_exit,h.vitals_panel,h.mission_panel,h.invite_panel,h.outcome_panel,h.btn_pulse,h.btn_dash,h.btn_shield]:
   if b.is_visible_in_tree():check(not r.intersects(b.get_global_rect()),"return and "+str(b.name)+" do not overlap")
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720))
func run():
 path="user://hosttest_"+str(Time.get_ticks_usec())+".save"
 host=load("res://scenes/aurora_app_shell.tscn").instantiate();host.local_save_test_path=path;root.add_child(host)
 m=host.aurora
 # Existing autonomous market transactions are outside this arena route test.
 m.resident.set_physics_process(false)
 m.resident.set_process(false)
 await frames(hz)
 check(host.mode=="aurora" and root.get_camera_3d()==m.camera,"startup main camera")
 check(m.arena_host_enabled and m.arena_marker!=null and not m.arena_entry_ready(),"optional marker and no remote entry")
 var id:int=m.get_instance_id()
 var avatar_id:int=m.avatar.get_instance_id()
 var snap:Dictionary=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(snap,m.pilot_state.validate_snapshot),"seed synthetic save")
 var save_bytes:=FileAccess.get_file_as_bytes(path)
 var backup:=FileAccess.get_file_as_bytes(path+".bak")
 await walk_main(Vector2(-2,26))
 check(m.offer_btn.visible and m.offer_btn.text==m.ARENA_ACTION,"contextual entry")
 await tap(m.offer_btn,19,true)
 check(host.mode=="aurora","cancelled touch does not enter")
 for cycle in range(2):
  await tap(m.offer_btn)
  await frames(10)
  check(host.mode=="arena" and is_instance_valid(host.arena) and not m.is_inside_tree() and not m.touch_hud.is_inside_tree(),"original world parked, arena active")
  var a=host.arena
  var p:Vector3=m.avatar.position
  var time:float=m.weather.elapsed
  var incursion_elapsed:float=m.incursion.phase_elapsed
  var npcpos:Vector3=m.plaza_life.members[0].position
  check(root.get_camera_3d()==a.camera and root.size_changed.is_connected(Callable(a,"clear_touch")) and not root.size_changed.is_connected(Callable(m,"clear_touch")),"one camera and no stale main layout callback")
  check(a.encounter.phase=="discovery" and a.hud.btn_return_aurora.visible,"starts voluntary and exit permanent")
  layouts(a.hud)
  await frames(hz*2)
  check(m.avatar.position==p and m.weather.elapsed==time and m.incursion.phase_elapsed==incursion_elapsed and m.plaza_life.members[0].position==npcpos,"parked original simulation frozen")
  await tap(a.hud.btn_return_aurora,19,true)
  check(host.mode=="arena","cancelled return does not leave")
  await tap(a.hud.btn_return_aurora)
  await frames(5)
  check(host.mode=="aurora" and host.arena==null and m.get_instance_id()==id and m.avatar.get_instance_id()==avatar_id,"same main instance and avatar, arena freed")
  check(m.avatar.position.distance_to(p)<.045,"same physical position")
  check(root.get_camera_3d()==m.camera and m.is_inside_tree(),"main scene camera recovered")
  check(root.size_changed.is_connected(Callable(m,"clear_touch")) and root.size_changed.is_connected(Callable(m,"sync_quality_layout")) and root.size_changed.is_connected(Callable(m.touch_hud,"update_layout")),"original layout callbacks recovered")
  check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==save_bytes and FileAccess.get_file_as_bytes(path+".bak")==backup,"no arena save/economy effects")
  check(m.offer_btn.visible and m.offer_btn.text==m.ARENA_ACTION,"reentry permitted only explicit action")
 print("PASS V63 arena integration smoke ",hz," Hz ",checks," checks, actual touch, repeated return, no device FPS")
 root.remove_child(host);host.free()
 quit(0)
