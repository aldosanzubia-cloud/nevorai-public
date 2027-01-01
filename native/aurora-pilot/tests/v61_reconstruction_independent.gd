extends SceneTree
## Independent QA: real touch routing through Aurora main; headless fixed simulation rates, not phone FPS.
var m
var i
var r
var checks:=0
var hz:=60
var mode:="ignored"
var walked:=0.0
var last:=Vector2.ZERO
var path:=""
var saved:Dictionary
var save_bytes:PackedByteArray
var backup_bytes:PackedByteArray
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if args.size()>0:hz=clampi(int(args[0]),30,60)
 if args.size()>1:mode=args[1]
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func touch(index:int,p:Vector2,down:bool,cancelled:=false):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=down;e.canceled=cancelled
 m.get_viewport().push_input(e,true)
func drag(index:int,p:Vector2,delta:Vector2):
 var e:=InputEventScreenDrag.new();e.index=index;e.position=p;e.relative=delta
 m.get_viewport().push_input(e,true)
func pos()->Vector2:return Vector2(m.avatar.position.x,m.avatar.position.z)
func frames(n:int):
 for k in range(n):
  await physics_frame
  var distance:=pos().distance_to(last)
  walked+=distance
  check(distance<.25 and m.recovery_count==0 and m.avatar.position.y>-1.2,"actual continuous player step")
  last=pos()
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,anchor,true)
 var reached:=false
 for k in range(hz*40):
  var d:=target-pos()
  if d.length()<.15:reached=true;break
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var j:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.8,.4,1.0)
  drag(21,anchor+j,j-previous);previous=j
  check(m.move_id==21,"real joystick capture")
  await frames(1)
 touch(21,anchor+previous,false);await frames(ceili(hz*.25))
 check(reached and m.avatar.is_on_floor() and pos().distance_to(target)<.35,"actual physical target "+str(target)+" got "+str(pos()))
func available(title:String)->bool:
 return m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title
func tap_btn(b:Button,cancelled:=false):
 check(b.visible and not b.disabled,"visible enabled button "+b.text)
 var p:=b.get_global_rect().get_center()
 touch(22,p,true);await frames(1);touch(22,p,false,cancelled);await frames(2)
func tap(title:String,cancelled:=false):
 check(available(title),"correct contextual button "+title+" got "+m.offer_btn.text)
 await tap_btn(m.offer_btn,cancelled)
func wait_state(c:Callable,max_time:float,reason:String):
 for k in range(ceili(max_time*hz)):
  if c.call():return
  await frames(1)
 check(c.call(),reason)
func approach():
 await walk(Vector2(0,25.96))
 await walk(Vector2(0,40))
 await walk(Vector2(0,45))
 await walk(Vector2(-10,45))
 await walk(i.RALLY+Vector2(0,-.65))
func join():
 await wait_state(func():return i.phase=="alert" and i.ready_action()=="join" and available("Unirse a la defensa"),70.,"optional alert join ready")
 await tap("Unirse a la defensa")
 check(i.phase=="active","accepted actual button")
func snapshot()->void:
 saved=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(saved,m.pilot_state.validate_snapshot),"isolated save fixture commit")
 save_bytes=FileAccess.get_file_as_bytes(path);backup_bytes=FileAccess.get_file_as_bytes(path+".bak")
 check(not save_bytes.is_empty(),"saved baseline persisted")
func unchanged(reason:String):
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==save_bytes and FileAccess.get_file_as_bytes(path+".bak")==backup_bytes,reason)
func block_ray(point:Vector2):
 var p:Vector3=m.avatar.global_position
 var q:=Vector3(point.x,m.expansion.ground_height(point.x,point.y),point.y)
 var wall:=StaticBody3D.new();wall.name="QAOnlyRecoveryRayBarrier"
 var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new()
 shape.size=Vector3(.20,2.8,1.8);collision.shape=shape;wall.add_child(collision)
 wall.collision_layer=1;wall.collision_mask=0;m.world.add_child(wall)
 wall.global_position=(p+q)*.5+Vector3.UP*1.0
 var direction:=q-p;wall.rotation.y=atan2(-direction.z,direction.x)
 await frames(3)
 return wall
func visible_meshes(n:Node)->int:
 if not is_instance_valid(n):return 0
 var count:=0
 if n is MeshInstance3D and n.is_visible_in_tree():count+=1
 for child in n.get_children():count+=visible_meshes(child)
 return count
func shape_signature(n:Node)->Array:
 var out:Array=[]
 if n is MeshInstance3D and n.is_visible_in_tree():
  check(n.mesh!=null and n.mesh.get_surface_count()>0,"actual visible mesh")
  out.append([str(n.name),n.global_transform.origin,n.global_transform.basis,n.mesh.get_aabb()])
 for child in n.get_children():out.append_array(shape_signature(child))
 return out
func layouts(reason:String):
 var h:Control=m.touch_hud
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,5,980,590)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1]);m.sync_quality_layout();m.refresh_hud();await frames(2)
  check(pair[1].encloses(h.status.get_global_rect()),reason+": status in safe area")
  check(h.status.get_line_count()==h.status.get_visible_line_count(),reason+": all status lines visible")
  check(h.status_panel.encloses(h.status.get_global_rect()),reason+": status in background")
  check(not h.status.get_global_rect().intersects(m.quality.panel.get_global_rect()),reason+": no settings overlap")
  check(not h.status.get_global_rect().intersects(m.phone.open_button.get_global_rect()),reason+": no phone overlap")
  if m.offer_btn.visible:
   check(pair[1].encloses(m.offer_btn.get_global_rect()) and h.button_at(m.offer_btn.get_global_rect().get_center())==m.offer_btn,reason+": touch action reachable")
  print("LAYOUT ",reason," ",pair[0]," ",h.status.get_line_count()," lines ",h.status.text.replace("\n"," | "))
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();m.refresh_hud();await frames(2)
func civic_fixture(p:String)->Dictionary:
 var S=load("res://scripts/synthetic_state.gd");var st=S.new()
 st.enable_local_save(p)
 check(st.civic_activate("oren",S.CIVIC_SOURCE,S.CIVIC_SOURCE,true,true),"fixture civic order")
 check(st.civic_action("oren","collect",S.CIVIC_SOURCE,true),"fixture collect")
 check(st.civic_action("oren","deposit",S.CIVIC_DEPOT,true),"fixture deposit")
 check(st.civic_action("maia","withdraw",S.CIVIC_DEPOT,true),"fixture withdraw")
 check(st.civic_action("maia","repair",S.CIVIC_WORKSHOP,true),"fixture complete")
 check(st.commission_order("maia",S.CIVIC_WORKSHOP,S.CIVIC_WORKSHOP,true,true,true),"fixture commission order")
 check(st.commission_action("maia","foundation",S.COMMISSION_WORK,true,true),"fixture foundation")
 check(st.commission_action("maia","load_roof",S.CIVIC_WORKSHOP,true,true),"fixture roof loaded")
 check(st.commission_action("maia","finish",S.COMMISSION_WORK,true,true),"fixture fully built pavilion")
 check(st.state.credits==160 and st.civic_snapshot().stage=="complete" and st.commission_snapshot().stage=="complete","real valid old ledger fixture")
 return st.state.duplicate(true)
func assert_civic_fixture():
 if mode!="failed":return
 check(m.pilot_state.civic_snapshot().stage=="complete" and m.pilot_state.commission_snapshot().stage=="complete" and m.pilot_state.state.credits==160,"municipal workshop and Mirador stay complete, exact payment")
 check(is_instance_valid(m.civic_workers.commission_site) and m.civic_workers.commission_site.finished and m.civic_workers.commission_site.collision_count==5,"physical completed pavilion unchanged")
func run():
 path="user://v61-recovery-"+str(Time.get_ticks_usec())+".save"
 var fixture:Dictionary=civic_fixture(path) if mode=="failed" else {}
 var initial_fixture_bytes:PackedByteArray=FileAccess.get_file_as_bytes(path) if mode=="failed" else PackedByteArray()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 last=pos();await frames(hz)
 i=m.incursion;r=i.recovery
 if mode=="failed":check(m.pilot_state.state==fixture and FileAccess.get_file_as_bytes(path)==initial_fixture_bytes,"old completed ledgers loaded byte-identical")
 assert_civic_fixture()
 snapshot()
 check(is_instance_valid(r) and r.stage=="idle" and r.repaired==0,"unaffected baseline starts without any forced repair")
 check(visible_meshes(r.root)==0 and visible_meshes(r.carry_root)==0,"no new visible geometry before any consequence")
 check(i.ready_action().is_empty(),"no remote initial action")
 if mode=="success":
  await approach();await join();await tap("Abandonar defensa")
  check(i.phase=="aborted" and r.stage=="idle","voluntary abandon is not failure nor creates damage")
  await join()
  await walk(i.RUNES[0]+Vector2(.8,0));await tap("Sellar eco 1")
  await walk(i.RUNES[1]+Vector2(.75,0));await tap("Sellar eco 2")
  await wait_state(func():return i.phase=="success",12.,"original physical route completes with Izel")
  check(i.completed==1 and r.stage=="idle" and r.repaired==0,"successful defense prevents first damage")
  check(visible_meshes(r.root)==0 and visible_meshes(r.carry_root)==0,"no repairs/art forced after success")
  unchanged("success and voluntary abandon leave save and backup exact")
 elif mode in ["ignored","failed"]:
  if mode=="ignored":
   await wait_state(func():return i.phase=="ignored",60.,"unattended alert naturally ends")
   check(i.attempts==0 and i.completed==0,"remote optional event not accepted")
   check(r.stage=="damaged" and visible_meshes(r.root)==0 and visible_meshes(r.carry_root)==0,"real ignored event creates distant culled aftermath")
   await approach()
  else:
   await approach();await join()
   await wait_state(func():return i.phase=="failed",27.,"accepted defense timeout occurs naturally")
   check(i.attempts==1 and i.completed==0,"no fake success from failed defense")
  check(r.stage=="damaged" and r.repaired==0,"first genuine outcome caused local damage")
  unchanged("initial consequence does not edit persistent ledger/save")
  await walk(Vector2(-11.7,49.0));await walk(Vector2(-17.0,51.1));await walk(r.CACHE+Vector2(0,-.9))
  await wait_state(func():return available("Recoger repuestos"),65.,"physical pickup reachable")
  check(visible_meshes(r.broken_root)>0 and visible_meshes(r.cache_root)>0 and visible_meshes(r.intact_root)==0 and visible_meshes(r.carry_root)==0,"actual broken relay and supply crate; no intact/carried object")
  var damaged_meshes:=shape_signature(r.broken_root)
  check(not damaged_meshes.is_empty(),"damaged physical mesh signature")
  await layouts("damaged relay cache")
  var wall:StaticBody3D=await block_ray(r.CACHE)
  check(not available("Recoger repuestos") and i.interact().is_empty() and r.stage=="damaged","nearby solid wall prevents pickup")
  wall.queue_free();await frames(3);await wait_state(func():return available("Recoger repuestos"),65.,"pickup ray cleared")
  await tap("Recoger repuestos",true)
  check(r.stage=="damaged" and r.repaired==0,"canceled touch cannot collect")
  var p:Vector2=m.offer_btn.get_global_rect().get_center()
  touch(23,p,true);m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT);await frames(2);m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);touch(23,p,false);await frames(3)
  check(r.stage=="damaged","stale touch cannot collect after focus loss")
  await tap_btn(m.phone.open_button);await frames(2)
  check(i.ready_action().is_empty() and i.interact().is_empty() and r.stage=="damaged","phone modal blocks recovery")
  await tap_btn(m.phone.close_button);await frames(2)
  # Explicit synthetic distant phase injection, not a claim of overlapping natural venues.
  var meteor=m.meteorite
  check(meteor.phase=="idle","untouched meteorite baseline")
  meteor.set_physics_process(false);meteor.phase="warning";await frames(3)
  check(not available("Recoger repuestos") and i.interact().is_empty() and r.stage=="damaged" and m.hud.text.to_lower().contains("meteorito"),"synthetic emergency phase blocks recovery but retains priority warning")
  meteor.phase="idle";meteor.set_physics_process(true);await frames(3)
  await wait_state(func():return available("Recoger repuestos"),65.,"pickup after modal and priority event")
  await tap("Recoger repuestos")
  check(r.stage=="carrying" and visible_meshes(r.cache_root)==0 and visible_meshes(r.carry_root)>0,"one actual pickup swaps ground crate for carried physical mesh")
  check(not available("Recoger repuestos") and r.repaired==0,"no duplicate pickup")
  unchanged("physical pickup does not mutate saved ledger")
  await wait_state(func():return available("Devolver repuestos"),65.,"optional return action at cache")
  await tap("Devolver repuestos",true);check(r.stage=="carrying","cancel return retains kit")
  await tap("Devolver repuestos")
  check(r.stage=="damaged" and visible_meshes(r.cache_root)>0 and visible_meshes(r.carry_root)==0,"return restores single crate, no phantom carry")
  await tap("Recoger repuestos")
  check(r.stage=="carrying" and visible_meshes(r.carry_root)>0 and r.repaired==0,"single kit can be picked back up")
  # One full natural event cycle while carrying must neither duplicate kit nor repair without action.
  var ignored_before:int=i.ignored
  await wait_state(func():return i.ignored>ignored_before,65.,"another unaccepted event elapses during carrying")
  check(r.stage=="carrying" and r.repaired==0 and r.damaged==1 and visible_meshes(r.cache_root)==0,"unaccepted rerun cannot duplicate carried kit or stack damage")
  unchanged("repeat event and refused reward leave save exact")
  if mode=="ignored":
   # Enter the original challenge while carrying, approach the physical repair site;
   # active defense must win the interaction priority without discarding the spare parts.
   await walk(Vector2(-17.0,51.1));await walk(Vector2(-11.7,49.0));await walk(i.RALLY+Vector2(0,-.65));await join()
   await walk(Vector2(-15.0,49.8));await walk(Vector2(-17.2,52.0));await walk(r.SITE+Vector2(.9,0))
   check(i.phase=="active" and r.stage=="carrying" and not available("Restaurar baliza") and not i.ready_action().begins_with("recovery_"),"no recovery while defense is active; carried parts retained")
   await walk(Vector2(-17.2,52.0));await walk(Vector2(-15.0,49.8));await walk(i.RALLY+Vector2(0,-.65));await tap("Abandonar defensa")
   check(i.phase=="aborted" and r.stage=="carrying" and r.damaged==1,"optional abandonment preserves existing repair kit")
   await walk(Vector2(-15.0,49.8));await walk(Vector2(-17.2,52.0))
  var carry_before:Vector3=r.carry_root.global_position
  var hero_before:Vector3=m.avatar.global_position
  await walk(r.SITE+Vector2(.9,0))
  check(r.carry_root.global_position.distance_to(carry_before)>1.0 and absf(r.carry_root.global_position.distance_to(carry_before)-m.avatar.global_position.distance_to(hero_before))<.9 and r.carry_root.global_position.distance_to(m.avatar.global_position)<1.3,"physical carried mesh tracks actual player movement")
  await wait_state(func():return available("Restaurar baliza"),65.,"actual physical repair destination")
  await layouts("carry near relay")
  check(r.stage=="carrying" and visible_meshes(r.broken_root)>0 and visible_meshes(r.intact_root)==0,"approach alone never repairs")
  wall=await block_ray(r.SITE)
  check(not available("Restaurar baliza") and i.interact().is_empty() and r.stage=="carrying","opaque barrier stops restoration")
  wall.queue_free();await frames(3);await wait_state(func():return available("Restaurar baliza"),65.,"repair ray cleared")
  await tap("Restaurar baliza",true);check(r.stage=="carrying","canceled restoration never consumes kit")
  await tap("Restaurar baliza")
  check(r.stage=="restored" and r.repaired==1 and r.damaged==1 and visible_meshes(r.intact_root)>0 and visible_meshes(r.broken_root)==0 and visible_meshes(r.carry_root)==0 and visible_meshes(r.cache_root)==0,"actual repair swaps visibly broken relay for intact; kit consumed exactly once")
  var repaired_meshes:=shape_signature(r.intact_root)
  check(repaired_meshes!=damaged_meshes and not repaired_meshes.is_empty(),"physical mesh state signature genuinely changed")
  check(not available("Restaurar baliza") and i.interact().is_empty() and r.repaired==1,"duplicate restoration refused")
  unchanged("restoration does not mutate saved ledger or backup")
  # Leave the area physically and check culling, with no teleport or forced mission.
  await walk(Vector2(-17.0,51.1));await walk(Vector2(-11.7,49.0));await walk(Vector2(-11.7,45.0));await walk(Vector2(0,45.0));await walk(Vector2(0,49.0));await walk(Vector2(15.5,49.0))
  check(visible_meshes(r.root)==0 and visible_meshes(r.carry_root)==0 and r.repaired==1,"far artwork culled; free exploration stays possible; no duplicate repair")
  unchanged("complete optional route preserved save and backup")
  assert_civic_fixture()
 else:check(false,"unknown test mode")
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 m.resident.set_physics_process(false);m.weather.set_process(false);m.weather.apply_phase(0)
 last=pos();await frames(3);i=m.incursion;r=i.recovery
 check(r.stage=="idle" and r.repaired==0 and visible_meshes(r.root)==0,"fresh session explicitly resets temporary recovery")
 unchanged("reload preserves exact previous synthetic save")
 assert_civic_fixture()
 print("PASS V61 independent ",mode," ",hz," Hz ",checks," checks; ",walked," m actual touch; no Android raster/FPS")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
