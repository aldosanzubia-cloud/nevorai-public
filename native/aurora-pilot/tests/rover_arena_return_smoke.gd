extends SceneTree
## Actual app shell entry/return + parked rover's original physical body.
## No gameplay mutation, teleports or calls to vehicle/host actions; use actual
## buttons and joystick. The fixture is an isolated save; weather held clear.
var host
var m
var hz:=60
var checks:=0
var walked:=0.0
var driven:=0.0
var parked_roundtrips:=0
var rover_id:int
var art_id:int
var path:String
var ledger:Dictionary
var primary:PackedByteArray
var backup:PackedByteArray
var peak:=0.0

func _initialize():
 var a:=OS.get_cmdline_user_args()
 if not a.is_empty():hz=clampi(int(a[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")

func require(ok:bool,msg:String):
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
 require(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"actual visible action "+b.text)
 var p:Vector2=b.get_global_rect().get_center()
 touch(i,p,true);touch(i,p,false,canceled)

func pos(n:Node3D)->Vector2:return Vector2(n.position.x,n.position.z)

func walk(target:Vector2):
 var h:Control=m.touch_hud
 var a:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,a,true)
 var arrived:=false
 for j in range(hz*35):
  var d:=target-pos(m.avatar)
  if d.length()<.13:arrived=true;break
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.7,.4,1.)
  drag(21,a+joy,joy-previous);previous=joy
  require(m.move_id==21 and m.touch_move.length()>.12,"real Aurora joystick")
  var old:=pos(m.avatar);await physics_frame
  var d_m:=old.distance_to(pos(m.avatar));walked+=d_m
  require(d_m<.25 and m.recovery_count==0,"continuous original avatar foot travel")
 touch(21,a+previous,false);await frames(ceili(hz*.4))
 require(arrived and m.avatar.is_on_floor() and not m.rover.riding and pos(m.avatar).distance_to(target)<.30,"physical walk milestone "+str(target)+" at "+str(m.avatar.position))

func wait_mode(want:String):
 for j in range(hz*8):
  if host.mode==want:break
  await physics_frame
 require(host.mode==want,"actual app mode "+want)

func wait_action(title:String):
 for j in range(hz*5):
  if m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title:return
  await physics_frame
 require(false,"actual HUD action "+title+" got "+m.offer_btn.text)

func check_identity(msg:String):
 require(m.rover.get_instance_id()==rover_id and m.rover.art.get_instance_id()==art_id,msg+" same physical rover and art")
 require(m.pilot_state.state==ledger and FileAccess.get_file_as_bytes(path)==primary and FileAccess.get_file_as_bytes(path+".bak")==backup,msg+" untouched save, backup and ledger")

func roundtrip():
 await wait_action("Entrar a arena")
 var old:Vector3=m.rover.position
 var old_yaw:float=m.rover.rotation.y
 var old_travel:float=m.rover.travelled
 var old_hits:int=m.rover.hit_count
 var old_geometry:Vector3=m.rover.solid.shape.size
 require(m.rover.is_on_floor() and not m.rover.riding,"grounded parked rover before arena")
 tap(m.offer_btn)
 await wait_mode("arena");await frames(8)
 require(not m.is_inside_tree(),"original exploration instance parked")
 check_identity("park")
 await frames(hz*2)
 require(m.rover.position==old and m.rover.rotation.y==old_yaw and m.rover.travelled==old_travel and m.rover.hit_count==old_hits,"detached rover neither moves nor counts travel/hits")
 tap(host.arena.hud.btn_return_aurora)
 await wait_mode("aurora")
 require(m.is_inside_tree() and host.aurora==m,"same Aurora reattached")
 require(m.rover.position==old and m.rover.rotation.y==old_yaw,"reattach does not assign or teleport rover pose")
 for i in range(hz):
  await physics_frame
  require(pos(m.rover).distance_to(Vector2(old.x,old.z))<.002,"no horizontal drift during physical recontact")
  require(absf(m.rover.position.y-old.y)<.02,"bounded vertical physical floor snap")
  require(m.rover.rotation.y==old_yaw and m.rover.travelled==old_travel and m.rover.hit_count==old_hits,"no new travel, yaw or hit count from recontact")
 require(not m.arena_input_locked and m.rover.is_on_floor() and not m.rover.riding,"parked rover regained actual floor contact")
 require(m.rover.speed<=m.rover.EXIT_SPEED and m.rover.velocity.length()<.02 and m.rover.solid.shape.size==old_geometry,"recovered contact without changed collision or stale intent")
 check_identity("return")
 parked_roundtrips+=1

func board_guard_checks():
 # Real jump beside the rover must not become an airborne boarding.
 require(m.rover.can_board(m.avatar),"valid grounded board before negative checks")
 tap(m.jump_btn,27)
 var airborne:=0
 for i in range(hz*2):
  await physics_frame
  if not m.avatar.is_on_floor():
   airborne+=1
   require(m.rover.actor_distance(m.avatar)<m.rover.BOARD_RANGE and m.rover.is_on_floor(),"airborne actor stays in range of grounded rover")
   require(not m.rover.can_board(m.avatar) and (not m.offer_btn.visible or m.offer_btn.text!="Subir al rover"),"airborne actor cannot board and no boarding prompt")
  elif airborne>0:break
 require(airborne>0 and m.avatar.is_on_floor(),"actual jump and landing")
 await wait_action("Subir al rover")
 # Add a real temporary thin solid only for this negative LOS test. The
 # actor and vehicle retain the actual route positions; no teleports.
 var wall:=StaticBody3D.new()
 wall.collision_layer=1;wall.collision_mask=0
 var shape:=BoxShape3D.new();shape.size=Vector3(.70,1.60,.12)
 var c:=CollisionShape3D.new();c.shape=shape;wall.add_child(c);m.world.add_child(wall)
 wall.global_position=m.rover.global_position.lerp(m.avatar.global_position,.65)+Vector3.UP*1.0
 await frames(3)
 var ray:=PhysicsRayQueryParameters3D.create(m.avatar.global_position+Vector3.UP*1.10,m.rover.global_position+Vector3.UP*.85,1|4)
 ray.exclude=[m.avatar.get_rid(),m.rover.get_rid()]
 var hit:Dictionary=m.avatar.get_world_3d().direct_space_state.intersect_ray(ray)
 require(not hit.is_empty() and hit.collider==wall,"actual solid body obstructs boarding ray")
 require(m.avatar.is_on_floor() and m.rover.is_on_floor() and m.rover.actor_distance(m.avatar)<m.rover.BOARD_RANGE and absf(m.avatar.position.y-m.rover.position.y)<.40,"both grounded and within distance/height with obstruction")
 require(not m.rover.can_board(m.avatar) and (not m.offer_btn.visible or m.offer_btn.text!="Subir al rover"),"physical line-of-sight guard is intact")
 wall.free();await frames(3)
 await wait_action("Subir al rover")
 require(m.rover.can_board(m.avatar),"valid boarding returns once obstruction removed")

func board_drive_leave(direction:Vector2,seconds:float):
 await wait_action("Subir al rover")
 require(m.rover.can_board(m.avatar) and m.avatar.is_on_floor() and m.rover.is_on_floor(),"real double grounded boarding")
 await board_guard_checks()
 tap(m.offer_btn,19,true);await frames(2)
 require(not m.rover.riding,"canceled screen touch cannot board")
 tap(m.offer_btn);await frames(hz)
 require(m.rover.riding and not m.body_visual.visible and m.avatar.collision_mask==0 and m.audio.player_driving,"actual tap board")
 require(not m.jump_btn.visible and m.avatar.position.distance_to(m.rover.rider_position())<.0001,"actual rider controls")
 var start:=pos(m.rover)
 var h:Control=m.touch_hud
 var a:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var prev:=Vector2.ZERO
 touch(21,a,true)
 for i in range(roundi(seconds*hz)):
  var local:=Vector3(direction.x,0,direction.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:=Vector2(local.x,local.z).normalized()*70.0*float(h.scale_ui)
  drag(21,a+joy,joy-prev);prev=joy
  require(m.move_id==21 and m.touch_move.length()>.8,"actual rover screen joystick")
  var old:=pos(m.rover);await physics_frame
  var dist:=pos(m.rover).distance_to(old)
  driven+=dist;peak=maxf(peak,m.rover.speed)
  require(dist<.24 and m.rover.speed<5.62 and m.avatar.position.distance_to(m.rover.rider_position())<.0001,"collision-constrained continuous rover/passenger frame")
 touch(21,a+prev,false);await frames(hz)
 require((pos(m.rover)-start).dot(direction)>1.0 and m.rover.speed<m.rover.EXIT_SPEED and m.rover.can_exit(m.avatar),"actual driven distance, braking and exit space")
 var stop:Vector3=m.rover.position
 await wait_action("Bajar del rover")
 tap(m.offer_btn);await frames(hz)
 require(not m.rover.riding and m.body_visual.visible and m.avatar.is_on_floor() and m.avatar.collision_layer==2 and m.avatar.collision_mask==5 and m.jump_btn.visible,"actual dismount restores pedestrian")
 require(m.avatar.position.distance_to(stop)<2.0 and m.rover.position.distance_to(stop)<.03,"dismount stays adjacent to same parked rover")
 check_identity("after drive")

func run():
 path="user://v67_rover_arena_"+str(Time.get_ticks_usec())+".save"
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 require(fixture.apply_change(fixture.state.duplicate(true)) and fixture.apply_change(fixture.state.duplicate(true)),"isolated save fixture")
 host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();host.local_save_test_path=path;root.add_child(host)
 await wait_mode("aurora");m=host.aurora
 m.resident.set_physics_process(false);m.weather.set_process(false);m.weather.apply_phase(0);await frames(hz)
 rover_id=m.rover.get_instance_id();art_id=m.rover.art.get_instance_id()
 ledger=m.pilot_state.state.duplicate(true);primary=FileAccess.get_file_as_bytes(path);backup=FileAccess.get_file_as_bytes(path+".bak")
 var original:Vector3=m.rover.position
 require(m.rover.is_on_floor() and not m.rover.can_board(m.avatar),"fresh rover parked and remote boarding blocked")
 await walk(Vector2(0,25.96));await walk(Vector2(-2,26))
 await roundtrip()
 await walk(Vector2(0,26));await walk(Vector2(0,49));await walk(Vector2(35,49));await walk(Vector2(35,48))
 await board_drive_leave(Vector2(1,0),1.25)
 var moved:Vector3=m.rover.position
 require(moved.x>original.x+1.0,"nondefault real parked position")
 # Return to arena a second time after moving the rover; the recovery must
 # not simply restore the authored spawn point.
 await walk(Vector2(pos(m.avatar).x,49))
 await walk(Vector2(0,49));await walk(Vector2(0,26));await walk(Vector2(-2,26))
 await roundtrip()
 require(m.rover.position.distance_to(moved)<.02 and m.rover.position.distance_to(original)>1.0,"second return preserves displaced park position")
 await walk(Vector2(0,26));await walk(Vector2(0,49));await walk(Vector2(moved.x,49));await walk(Vector2(moved.x,moved.z+1.6))
 await board_drive_leave(Vector2(-1,0),1.25)
 require(parked_roundtrips==2 and driven>3.0 and peak>2.0,"two actual returns and substantial driving")
 print("PASS V67 rover arena return ",hz," Hz ",checks," checks walked ",walked,"m driven ",driven,"m, peak ",peak,"m/s; same rover across two real arena roundtrips")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
