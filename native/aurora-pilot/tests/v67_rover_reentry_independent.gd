extends SceneTree
## V67 independent actual touchscreen regression for V65/V66 reproduced floor-contact loss.
## Test setup only: isolated valid save, weather held clear and a temporary real solid for LOS.
## No direct vehicle/host/movement calls; 30/60 Hz simulation is NOT phone FPS.
var host
var m
var hz:=60
var mode:="return"
var checks:=0
var walked:=0.0
var driven:=0.0
var path:String
var rover_identity:=0
var art_identity:=0
var shape_identity:=0
var initial_inputs:Dictionary
var retained:Dictionary
var returned:=0
var denied_airborne:=0
var worst_vertical:=0.0
var worst_horizontal:=0.0
var peak:=0.0
func _initialize():
 var a:=OS.get_cmdline_user_args()
 if not a.is_empty():hz=clampi(int(a[0]),30,60)
 if a.size()>1:mode=a[1]
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String)->bool:
 checks+=1
 if not ok:
  push_error(msg)
  quit(1)
  assert(ok,msg)
 return ok
func wait_frames(n:int):
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,pressed:bool,canceled:bool=false):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled;root.push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d;root.push_input(e,true)
func key(code:Key,pressed:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;Input.parse_input_event(e);Input.flush_buffered_events()
func tap(b:Button,i:=9,cancelled:=false):
 check(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"actual visible enabled button "+b.text)
 var p:Vector2=b.get_global_rect().get_center();touch(i,p,true);touch(i,p,false,cancelled)
func pos(n:Node3D)->Vector2:return Vector2(n.position.x,n.position.z)
func walk_main(target:Vector2):
 var h:Control=m.touch_hud
 var a:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,a,true)
 var arrived:=false
 for j in range(hz*15):
  var d:=target-pos(m.avatar)
  if d.length()<.13:arrived=true;break
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.7,.4,1.)
  drag(21,a+joy,joy-previous);previous=joy
  check(m.move_id==21 and m.touch_move.length()>.12,"real Aurora joystick")
  var old:=pos(m.avatar);await physics_frame
  var delta:=old.distance_to(pos(m.avatar));walked+=delta
  check(delta<.25 and m.recovery_count==0,"continuous original main avatar")
 touch(21,a+previous,false);await wait_frames(ceili(hz*.4))
 check(arrived and m.avatar.is_on_floor() and pos(m.avatar).distance_to(target)<.30,"physical main destination "+str(target)+" at "+str(m.avatar.position))
func map_signature()->Dictionary:
 var d:Dictionary={}
 for a in InputMap.get_actions():
  var arr:Array=[]
  for ev in InputMap.action_get_events(a):arr.append(ev.as_text())
  d[a]=arr
 return d
func wait_mode(mode:String):
 for j in range(hz*5):
  if host.mode==mode:break
  await process_frame
 check(host.mode==mode,"expected app mode "+mode+" got "+str(host.mode))
func wait_action(title:String):
 for j in range(hz*15):
  if m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title:return
  await physics_frame
 check(false,"expected actual touch action "+title+" got "+m.offer_btn.text)
func snapshot_kit()->Dictionary:
 return {"ledger":m.pilot_state.state.duplicate(true),"primary":FileAccess.get_file_as_bytes(path),"backup":FileAccess.get_file_as_bytes(path+".bak")}
func unchanged(expected:Dictionary,msg:String):
 check(snapshot_kit()==expected,msg)
func av(title:String)->bool:
 return m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title

func floor_under_vehicle()->Dictionary:
 var rover:CharacterBody3D=m.rover
 var q:=PhysicsRayQueryParameters3D.create(rover.global_position+Vector3.UP*2.0,rover.global_position-Vector3.UP*.8,1)
 q.exclude=[rover.get_rid(),m.avatar.get_rid()]
 return rover.get_world_3d().direct_space_state.intersect_ray(q)

func assert_identity(msg:String):
 check(host.aurora==m and m.rover.get_instance_id()==rover_identity and m.rover.art.get_instance_id()==art_identity and m.rover.solid.shape.get_instance_id()==shape_identity,msg+" original world, rover, visual and solid shape")
 unchanged(retained,msg+" exact primary, backup and state")
 check(map_signature()==initial_inputs,msg+" original InputMap")

func parked_pose()->Dictionary:
 var v:CharacterBody3D=m.rover
 return {"position":v.position,"yaw":v.rotation.y,"travel":v.travelled,"hits":v.hit_count,"speed":v.speed,"blocked":v.blocked,"shape":v.solid.shape.size}

func unchanged_park(before:Dictionary,post_reentry:bool,msg:String):
 var v:CharacterBody3D=m.rover
 var d:Vector3=v.position-before.position
 if post_reentry:
  worst_vertical=maxf(worst_vertical,absf(d.y));worst_horizontal=maxf(worst_horizontal,Vector2(d.x,d.z).length())
  check(absf(d.y)<.02 and Vector2(d.x,d.z).length()<.002,msg+" actual contact recovery bounded")
 else:check(d==Vector3.ZERO,msg+" detached pose exact")
 check(v.rotation.y==before.yaw and v.travelled==before.travel and v.hit_count==before.hits and v.blocked==before.blocked and v.solid.shape.size==before.shape and v.speed==before.speed,msg+" no yaw, odometer, hit, geometry or speed mutation")

func return_from_arena():
 await wait_action("Entrar a arena")
 var before:=parked_pose()
 check(m.rover.is_on_floor() and m.rover._settle_time==0.0 and not m.rover.riding and m.rover._parked_contact_refresh==0.0,"initial actual grounded, settled parked rover")
 tap(m.offer_btn,19)
 await wait_mode("arena")
 var a=host.arena
 check(not m.is_inside_tree() and root.get_camera_3d()==a.camera,"real host parked world and active arena camera")
 for i in range(hz):
  await physics_frame
  unchanged_park(before,false,"detached")
  check(m.rover._parked_contact_refresh==0.0,"no refresh timer while detached")
 tap(a.hud.btn_return_aurora,19)
 await wait_mode("aurora")
 check(host.aurora==m and m.is_inside_tree(),"actual return same Aurora")
 var recovery_frames:=0
 for i in range(hz*2):
  await physics_frame
  unchanged_park(before,true,"post arena")
  check(m.rover._parked_contact_refresh>=0.0 and m.rover._parked_contact_refresh<=.25,"bounded contact refresh")
  if not m.rover.is_on_floor():recovery_frames+=1
  if i>=ceili(hz*.30):
   check(m.rover.is_on_floor() and m.rover._parked_contact_refresh==0.0 and m.rover._settle_time==0.0,"settled actual floor contact within bounded window, no ongoing refresh")
   check(m.rover.velocity.length()<.02 and not m.rover.riding,"no idle motion or seat state")
 var support:=floor_under_vehicle()
 check(not support.is_empty() and support.normal.y>.85 and absf(m.rover.global_position.y-support.position.y)<.12,"actual terrain within parked physical body support")
 check(recovery_frames<=ceili(hz*.25),"bounded floor recovery, not perpetual")
 assert_identity("returned")
 returned+=1
 print("RETURN ",returned," contact after ",recovery_frames," observed frames; position ",m.rover.position," yaw ",m.rover.rotation.y," odometer ",m.rover.travelled)

func board_negatives():
 await wait_action("Subir al rover")
 check(m.rover.can_board(m.avatar) and m.rover.is_on_floor() and m.avatar.is_on_floor(),"valid parked boarding after route")
 # Real canceled tap must not engage the vehicle.
 tap(m.offer_btn,29,true);await wait_frames(2)
 check(not m.rover.riding,"cancelled boarding release denied")
 # Actual jump inside range.
 tap(m.jump_btn,23)
 var saw_air:=false
 for i in range(hz*2):
  await physics_frame
  if not m.avatar.is_on_floor():
   saw_air=true
   denied_airborne+=1
   check(m.rover.actor_distance(m.avatar)<m.rover.BOARD_RANGE and m.rover.is_on_floor() and not m.rover.riding,"jump remains close to physically grounded rover")
   check(not m.rover.can_board(m.avatar) and not av("Subir al rover"),"airborne proximity does not bypass guard")
  elif saw_air:break
 check(saw_air and m.avatar.is_on_floor(),"landed from real jump")
 await wait_action("Subir al rover")
 # Real solid wall that blocks boarding line, while preserving both bodies and distance.
 var v:CharacterBody3D=m.rover
 var wall:=StaticBody3D.new()
 wall.collision_layer=1;wall.collision_mask=0
 var shape:=BoxShape3D.new();shape.size=Vector3(.62,1.6,.09)
 var collider:=CollisionShape3D.new();collider.shape=shape;wall.add_child(collider)
 m.world.add_child(wall)
 var ray_a:Vector3=m.avatar.global_position+Vector3.UP*1.1
 var ray_b:Vector3=v.global_position+Vector3.UP*.85
 var line:=ray_b-ray_a
 wall.global_position=ray_a.lerp(ray_b,.36)
 wall.rotation.y=atan2(line.x,line.z)
 await wait_frames(3)
 var q:=PhysicsRayQueryParameters3D.create(ray_a,ray_b,1|4);q.exclude=[m.avatar.get_rid(),v.get_rid()]
 var hit:=v.get_world_3d().direct_space_state.intersect_ray(q)
 check(not hit.is_empty() and hit.collider==wall,"actual physical wall blocks real LOS")
 check(v.actor_distance(m.avatar)<v.BOARD_RANGE and m.avatar.is_on_floor() and v.is_on_floor(),"near and both grounded, LOS only reason for denial")
 check(not v.can_board(m.avatar) and not av("Subir al rover") and not v.riding,"no boarding through temporary wall")
 wall.free();await wait_frames(3)
 await wait_action("Subir al rover")
 check(v.can_board(m.avatar),"real board returns after removing wall")

func drive(direction:Vector2,seconds:float):
 var h:Control=m.touch_hud
 var a:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var prev:=Vector2.ZERO
 var v:CharacterBody3D=m.rover
 touch(21,a,true)
 var start:Vector2=pos(v)
 for i in range(roundi(hz*seconds)):
  var local:=Vector3(direction.x,0,direction.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:=Vector2(local.x,local.z).normalized()*70*float(h.scale_ui)
  drag(21,a+joy,joy-prev);prev=joy
  check(m.move_id==21 and m.touch_move.length()>.8,"actual vehicle touchscreen control")
  var before:Vector2=pos(v);await physics_frame
  var delta:=before.distance_to(pos(v))
  driven+=delta;peak=maxf(peak,v.speed)
  check(delta<.24 and v.speed<5.62 and m.avatar.position.distance_to(v.rider_position())<.0001 and v.riding,"continuous actual rider physical path")
 touch(21,a+prev,false);await wait_frames(hz)
 check(v.speed<v.EXIT_SPEED and v.velocity.length()<.3 and v.can_exit(m.avatar),"real braking and safe dismount")
 check(pos(v).distance_to(start)>.2,"actual rover displacement")

func board():
 await board_negatives()
 tap(m.offer_btn,19);await wait_frames(hz)
 check(m.rover.riding and m.avatar.position.distance_to(m.rover.rider_position())<.0001 and m.avatar.collision_layer==0 and m.avatar.collision_mask==0 and not m.body_visual.visible and not m.jump_btn.visible and m.audio.player_driving,"actual HUD board and seat state")
 assert_identity("board")

func dismount():
 await wait_action("Bajar del rover")
 check(m.rover.can_exit(m.avatar),"physical safe exit")
 var stop:Vector3=m.rover.position
 tap(m.offer_btn,19);await wait_frames(hz)
 check(not m.rover.riding and m.avatar.is_on_floor() and m.body_visual.visible and m.avatar.collision_layer==2 and m.avatar.collision_mask==5 and m.jump_btn.visible and not m.audio.player_driving,"actual dismount restores original foot controls")
 check(m.avatar.position.distance_to(stop)<2.0 and m.rover.position.distance_to(stop)<.03 and m.rover.is_on_floor(),"exit adjacent to original physically parked body")
 assert_identity("dismount")

func walk_to_rover():
 var p:Vector2=pos(m.rover)
 await walk_main(Vector2(0,26));await walk_main(Vector2(0,49))
 await walk_main(Vector2(p.x,49));await walk_main(p+Vector2(0,1.65))
 check(m.rover.actor_distance(m.avatar)<m.rover.BOARD_RANGE,"walked to current true rover location")

func run():
 path="user://rover_reentry_independent_"+str(Time.get_ticks_usec())+".save"
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 check(fixture.apply_change(fixture.state.duplicate(true)) and fixture.apply_change(fixture.state.duplicate(true)),"isolated valid save fixture")
 host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();host.local_save_test_path=path;root.add_child(host);await wait_mode("aurora")
 m=host.aurora;m.resident.set_physics_process(false);m.weather.set_process(false);m.weather.apply_phase(0);await wait_frames(hz)
 rover_identity=m.rover.get_instance_id();art_identity=m.rover.art.get_instance_id();shape_identity=m.rover.solid.shape.get_instance_id()
 initial_inputs=map_signature();retained=snapshot_kit()
 var original:=parked_pose()
 check(m.rover.is_on_floor() and not m.rover.can_board(m.avatar),"fresh settled rover, distant player denied")
 await walk_main(Vector2(0,25.96));await walk_main(Vector2(-2,26));await return_from_arena()
 await walk_to_rover();await board()
 await drive(Vector2(1,0),1.25)
 # Rotate physically, but keep clear space to the south for later pedestrian approach.
 await drive(Vector2(0,1),.65)
 await dismount()
 var displaced:=parked_pose()
 check(displaced.position.distance_to(original.position)>1.0 and displaced.travel>original.travel and absf(wrapf(displaced.yaw-original.yaw,-PI,PI))>.15,"real nondefault parked location and yaw")
 await walk_main(Vector2(pos(m.avatar).x,49));await walk_main(Vector2(0,49));await walk_main(Vector2(0,26));await walk_main(Vector2(-2,26))
 await return_from_arena()
 unchanged_park(displaced,true,"second return original displaced pose")
 await walk_to_rover();await board()
 await drive(Vector2(-1,0),1.25);await dismount()
 check(returned==2 and driven>3.0 and peak>2.0 and denied_airborne>0,"two genuine arena returns, two guarded drives")
 assert_identity("final")
 print("PASS V67 independent rover arena ",hz," Hz ",checks," checks; ",walked,"m foot ",driven,"m driven; peak ",peak,"m/s; ",denied_airborne," airborne denials; max drift horizontal ",worst_horizontal,"m vertical ",worst_vertical,"m")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
