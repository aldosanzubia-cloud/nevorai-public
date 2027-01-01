extends SceneTree
## V48 actual native rover integration; positive route uses screen touch only.
var m
var hz:=60
var travelled:=0.0
var count:=0
var samples:=0
var covered_samples:=0
var rover:Node3D
var driving_distance:=0.0
var driving_frames:=0
var max_speed:=0.0
var last_vehicle:=Vector3.ZERO
var audit_vehicle_shape:=BoxShape3D.new()
var min_grounded:=0
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 audit_vehicle_shape.size=Vector3(1.47,1.35,2.47)
 call_deferred("run")
func check(ok:bool,msg:String):
 count+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var p:Vector3=m.avatar.position
 await physics_frame
 var q:Vector3=m.avatar.position
 var distance:=Vector2(q.x-p.x,q.z-p.z).length()
 check(distance<.35 and q.y>-1.2 and m.recovery_count==0,"continuous physics; no recovery or teleport")
 if is_instance_valid(rover) and rover.riding:
  var rv:Vector3=rover.global_position
  var d:=Vector2(rv.x-last_vehicle.x,rv.z-last_vehicle.z).length()
  check(d<.22 and rv.is_finite(),"continuous vehicle collision-constrained motion")
  check(rv.x>=25.64 and rv.x<=42.36 and rv.z>=31.64 and rv.z<=53.36,"vehicle practice area bound")
  driving_distance+=d;driving_frames+=1;max_speed=maxf(max_speed,d*hz);last_vehicle=rv
  check(d*hz<5.55,"actual speed cap")
  if rover.is_on_floor():min_grounded+=1
  var query:=PhysicsShapeQueryParameters3D.new()
  query.shape=audit_vehicle_shape;query.transform=Transform3D(rover.global_basis,rover.global_position+Vector3.UP*.80);query.collision_mask=1|4
  query.exclude=[rover.get_rid(),m.avatar.get_rid()]
  check(rover.get_world_3d().direct_space_state.intersect_shape(query,4).is_empty(),"no material deep chassis overlap with world or NPC collision bodies")
 travelled+=distance;samples+=1
 if m.covered_civic_space(q):covered_samples+=1
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=16;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=16;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*30):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var magnitude:=clampf(delta.length()*1.75,.40,1.0)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*magnitude
  drag(p+d,d-previous);previous=d
  check(m.move_id==16 and m.touch_move.length()>.12,"screen joystick captured")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"milestone "+str(target)+" actual "+str(m.avatar.position))

func click(b:Button,index:=91):
 var p:Vector2=b.get_global_rect().get_center()
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=true;m.get_viewport().push_input(e,true)
 e=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=false;m.get_viewport().push_input(e,true)
 for i in range(2):await physics_frame
 if is_instance_valid(rover):last_vehicle=rover.global_position
func hold_input(dir:Vector2,seconds:float):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var d:Vector2=dir*70.0*h.scale_ui
 touch(p,true);drag(p+d,d)
 check(m.move_id==16 and m.touch_move.length()>.12,"native screen steering/drive captured")
 await frames(ceili(seconds*hz))
 touch(p+d,false)
 await frames(ceili(hz*.25))
func drive_world(direction:Vector2,seconds:float,release:=true):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 for i in range(ceili(seconds*hz)):
  var local:=Vector3(direction.x,0,direction.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var d:Vector2=Vector2(local.x,local.z)*70.0*h.scale_ui
  drag(p+d,d-previous);previous=d
  check(m.move_id==16 and m.touch_move.length()>.12,"actual native joystick captured for driving")
  await step()
 if release:
  touch(p+previous,false)
  await frames(hz)
func inspect_geometry():
 check(rover is CharacterBody3D,"actual character-body vehicle")
 var cols:=rover.find_children("*","CollisionShape3D",true,false)
 check(cols.size()==1 and cols[0].shape is BoxShape3D and not cols[0].disabled,"one collision shape")
 check(cols[0].shape.size.is_equal_approx(Vector3(1.5,1.48,2.5)),"bounded actual box")
 check(rover.collision_layer!=0 and rover.collision_mask&1!=0,"physical rover")
 var count_tri:=0;var surf:=0
 for mi:MeshInstance3D in rover.find_children("*","MeshInstance3D",true,false):
  if mi.mesh==null:continue
  for j in range(mi.mesh.get_surface_count()):
   var arr:Array=mi.mesh.surface_get_arrays(j)
   var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
   var ind:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   count_tri+=(v.size() if ind.is_empty() else ind.size())/3
   surf+=1
   for p in v:check(p.is_finite(),"vehicle mesh finite")
 check(count_tri>20 and count_tri<12000 and surf<60,"bounded visible vehicle mesh budget")
 print("ROVER mesh ",count_tri," triangles, ",surf," surfaces")
func player_capsule_clear():
 var c:CollisionShape3D=m.avatar.find_children("*","CollisionShape3D",true,false)[0]
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=c.shape;q.transform=c.global_transform;q.transform.origin.y+=.045;q.collision_mask=7;q.exclude=[m.avatar.get_rid()]
 check(m.avatar.get_world_3d().direct_space_state.intersect_shape(q,16).is_empty(),"actual exit capsule clear")
func blocker(at:Vector3,layer:int,size:Vector3)->StaticBody3D:
 var body:=StaticBody3D.new();body.collision_layer=layer;body.collision_mask=0
 var shape:=BoxShape3D.new();shape.size=size
 var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col)
 m.world.add_child(body);body.global_position=at
 return body
func run():
 var path:="user://v48_qa_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 rover=m.rover
 check(is_instance_valid(rover) and not rover.riding,"actual main rover parked")
 check(not rover.can_board(m.avatar),"remote spawn cannot board")
 var original_layer:int=m.avatar.collision_layer;var original_mask:int=m.avatar.collision_mask
 var original_vis:bool=m.body_visual.visible
 inspect_geometry()
 m.weather.set_process(false);m.weather.apply_phase(0)
 var parked:Vector3=rover.global_position
 check(absf(parked.x-35)<.01 and absf(parked.z-46.5)<.01,"rover starts at authored parking area")
 check(not m.offer_btn.visible or not m.offer_btn.text.contains("rover"),"remote HUD no board")
 var initial:Dictionary=m.pilot_state.state.duplicate(true)
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 await walk(Vector2(35,49))
 await walk(Vector2(35,48))
 check(rover.can_board(m.avatar) and m.offer_btn.visible and m.offer_btn.text.contains("Subir"),"native boarding button near physical side")
 # Synthetic wall fixture placed only for the negative LOS check. Actual
 # player remains grounded outside; no test teleport in successful route.
 var point:Vector3=rover.global_position.lerp(m.avatar.global_position,.65)+Vector3.UP*1.0
 var wall:=blocker(point,1,Vector3(.7,1.6,.12))
 await frames(2)
 check(not rover.can_board(m.avatar),"physical wall prevents boarding within range")
 check(not m.offer_btn.visible or not m.offer_btn.text.contains("Subir"),"blocked board not offered")
 wall.free();await frames(2)
 check(rover.can_board(m.avatar),"board returns once obstruction removed")
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 var before_bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
 await click(m.offer_btn)
 check(rover.riding and not m.body_visual.visible and m.avatar.collision_layer==0 and m.avatar.collision_mask==0,"riding hides pedestrian and disables pedestrian collision")
 check(m.offer_btn.visible and m.offer_btn.text.contains("Bajar"),"native exit button shown stopped")
 check(not m.jump_btn.visible or m.jump_btn.disabled,"jump unavailable while driving")
 check(not m.talk_btn.visible,"ordinary NPC dialogue unavailable while driving")
 check(m.audio.player_driving and not m.phone.open_button.visible,"driving suppresses walking foley and phone")
 var old_steps:int=m.audio.player_steps
 m.weather.apply_phase(38);m.weather._process(.0)
 check(m.weather._rain.emitting,"open-world weather stays active while driving")
 m.health.player_dose=5.0
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==before_bytes,"boarding is session-only state")
 await frames(hz)
 check(absf(m.camera_rig.smoothed_spring_length-5.2)<.05 and absf(m.arm.spring_length-m.camera_rig.smoothed_spring_length)<.00001,"smooth actual rover camera "+str(m.camera_rig.smoothed_spring_length)+" arm="+str(m.arm.spring_length))
 # Verify adaptive boarding/exit button fits actual safe-area fixtures,
 # with no joystick overlap. Restore original real test viewport.
 var h:Control=m.touch_hud
 for row in [[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(360,780),Rect2(0,22,360,736)]]:
  h.apply_layout(row[0],row[1]);m.sync_quality_layout();m.refresh_hud()
  var b:Rect2=m.offer_btn.get_global_rect()
  check(row[1].encloses(b) and not b.intersects(Rect2(h.idle_center-Vector2.ONE*h.joystick_radius,Vector2.ONE*h.joystick_radius*2)),"mobile ride controls inside safe area")
 h.update_layout();m.sync_quality_layout();m.refresh_hud()
 last_vehicle=rover.global_position
 # Intent toward station, physical obstacle must prevent penetration.
 var north_start:Vector3=rover.global_position
 await drive_world(Vector2(0,-1),2.5)
 check(rover.global_position.z>=44.65,"cannot penetrate real station wall")
 check(rover.hit_count>0,"real station collision occurred")
 check(rover.global_position.distance_to(north_start)<2.5,"northward approach blocked by station or safe parcel gate")
 var result:Vector3=rover.global_position
 print("NORTH STOP ",result," blocked=",rover.blocked)
 await drive_world(Vector2(0,1),1.5)
 check(rover.global_position.z>result.z+.5,"reverse or redirect leaves obstacle")
 result=rover.global_position
 # Drive toward a nearby static stand-in on the same collision layer as
 # existing walking NPCs. No real character or save is altered by fixture.
 var npc_at:=result+Vector3(1.9,.8,0)
 var npc:=blocker(npc_at,4,Vector3(.5,1.5,2.5))
 await frames(2)
 var start_hit:int=rover.hit_count
 await drive_world(Vector2(1,0),2.0)
 check(rover.hit_count>start_hit,"physical NPC layer obstacle collides")
 check(rover.global_position.x<npc_at.x-.75 and npc.global_position==npc_at,"rover stops before occupant and never pushes fixture")
 npc.free();await frames(2)
 result=rover.global_position
 await drive_world(Vector2(1,0),2.0)
 check(rover.global_position.x>result.x+.5,"actual steering east")
 check(rover.global_position.x<=42.36,"east center bound")
 check(m.audio.player_steps==old_steps and m.health.player_dose<=5.01,"driving is not pedestrian footsteps or rain exertion")
 m.weather.apply_phase(0);m.weather._process(.0)
 var stop:Vector3=rover.global_position
 await frames(hz)
 check(rover.global_position.distance_to(stop)<.05 and absf(rover.speed)<.08,"brake and stable stop")
 # Phone while driving either explicitly unavailable or opens only after a
 # safe stop and preserves ride; never initiates an external request.
 if m.phone.open_button.visible and not m.phone.open_button.disabled:
  await click(m.phone.open_button)
  if m.phone.opened:
   stop=rover.global_position
   await hold_input(Vector2(0,-1),.5)
   check(rover.global_position.distance_to(stop)<.05,"phone modal blocks driving")
   await click(m.phone.close_button)
  check(rover.riding and not m.phone.opened,"phone closes without softlock")
 # Actual focus cancellation clears a held drive gesture.
 await drive_world(Vector2(-1,0),.7,false)
 m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(m.move_id<0 and m.touch_move==Vector2.ZERO,"focus clears held steering")
 await frames(hz*2)
 stop=rover.global_position
 Input.action_press("forward")
 await frames(hz)
 Input.action_release("forward")
 check(rover.global_position.distance_to(stop)<.05,"focus blocks keyboard too")
 check(rover.global_position.distance_to(stop)<.05 and absf(rover.speed)<.08,"focus brakes and no stale propulsion")
 m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 check(rover.riding and m.offer_btn.visible and not m.offer_btn.disabled,"no focus softlock; exit available")
 # Block all three authored candidate exit points with synthetic NPC-layer
 # obstacles. Must fail closed, preserving ride and avatar collision state.
 var blocks:Array=[]
 for off in [Vector3(1.13,0,0),Vector3(-1.13,0,0),Vector3(0,0,1.62)]:
  blocks.append(blocker(rover.to_global(off)+Vector3.UP*.8,4,Vector3(.4,1.45,.4)))
 await frames(2)
 check(not rover.can_exit(m.avatar),"NPC-layer occupancy makes all exits unsafe")
 await click(m.offer_btn)
 check(rover.riding and m.avatar.collision_layer==0 and not m.body_visual.visible,"unsafe exit rejects without softlock")
 for b in blocks:b.free()
 await frames(2)
 check(rover.can_exit(m.avatar),"clear side exit available again")
 await click(m.offer_btn)
 check(not rover.riding and m.body_visual.visible==original_vis and m.avatar.collision_layer==original_layer and m.avatar.collision_mask==original_mask,"safe exit restores exact pedestrian layer/mask/art")
 await frames(hz)
 check(m.avatar.is_on_floor() and m.avatar.global_position.distance_to(rover.global_position)<3.0,"exit lands on actual nearby parcel floor")
 check(not m.audio.player_driving and m.phone.open_button.visible and m.jump_btn.visible,"exit restores phone, jump and footstep contract")
 check(absf(m.camera_rig.smoothed_spring_length-m.camera_rig.OUTDOOR_SPRING_LENGTH)<.08,"exit smooth camera return")
 player_capsule_clear()
 check(m.pilot_state.health_condition()=="well" and m.credits==180 and m.receipts==0 and m.recovery_count==0,"old health, wallet, recovery unaffected")
 var restored:Dictionary=m.pilot_state.state.duplicate(true)
 for key in initial.keys():
  if key not in ["local_market_stock","residents"]:check(restored.get(key)==initial[key],"legacy state unchanged "+str(key))
 check(m.pilot_state.validate_snapshot(restored),"legacy schema remains valid")
 var bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 rover=m.rover
 await frames(hz)
 check(m.pilot_state.state==restored and FileAccess.get_file_as_bytes(path)==bytes,"reloaded exact saved state")
 check(not rover.riding and rover.global_position.distance_to(parked)<.05,"session-only vehicle resets parked after reload")
 check(min_grounded>=driving_frames*.98,"continuous terrain contact")
 print("PASS V48 independent ",hz," Hz ",count," checks; driving ",driving_distance,"m (",driving_frames," samples), peak observed ",max_speed,"m/s; player touch path ",travelled,"m; no phone FPS")
 quit(0)
