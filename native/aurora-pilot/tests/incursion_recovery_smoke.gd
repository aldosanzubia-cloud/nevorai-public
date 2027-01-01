extends SceneTree
var m
var i
var hz:=60
var checks:=0
var walked:=0.0
var last:=Vector2.ZERO
func _initialize():
 var a:=OS.get_cmdline_user_args()
 if a.size()>0:hz=clampi(int(a[0]),30,60)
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
  check(distance<.25 and m.recovery_count==0,"physical actual player step")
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
 check(reached and m.avatar.is_on_floor() and pos().distance_to(target)<.35,"physical target "+str(target)+" got "+str(pos()))
func tap(title:String,cancelled:=false):
 check(m.offer_btn.visible and not m.offer_btn.disabled and m.offer_btn.text==title,"correct contextual button "+title+" got "+m.offer_btn.text)
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(22,p,true);await frames(1);touch(22,p,false,cancelled);await frames(2)
func wait_phase(phase:String,seconds:float):
 for k in range(ceili(seconds*hz)):
  if i.phase==phase:return
  await frames(1)
 check(i.phase==phase,"phase "+phase)
func meshes(n:Node,visible_only:bool=false)->Vector2i:
 var result:=Vector2i.ZERO
 if n is MeshInstance3D and n.mesh and (not visible_only or n.is_visible_in_tree()):
  for slot in range(n.mesh.get_surface_count()):
   var a:Array=n.mesh.surface_get_arrays(slot)
   var count:int=a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size()
   result+=Vector2i(count/3,1)
 for child in n.get_children():result+=meshes(child,visible_only)
 return result
func layouts():
 var h:Control=m.touch_hud
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,5,980,590)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1]);m.sync_quality_layout();m.refresh_hud()
  await frames(1)
  check(h.defense_status_mode and h.status_panel.encloses(h.status.get_global_rect()),"actual restoration HUD fits safe rect "+str(pair[0]))
  check(h.status.get_visible_line_count()==h.status.get_line_count(),"all restoration lines readable "+str(pair[0]))
  for button in [m.phone.open_button,m.offer_btn,m.jump_btn,m.talk_btn,m.quality.panel]:
   if button.is_visible_in_tree():check(not button.get_global_rect().intersects(h.status.get_global_rect()),"status does not obscure "+button.name)
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();m.refresh_hud()
 await frames(2)
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v61-recovery-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 last=pos();await frames(hz)
 i=m.incursion
 var r=i.recovery
 var snapshot:Dictionary=m.pilot_state.state.duplicate(true)
 check(r.stage=="idle" and not is_instance_valid(r.root),"no resource or mesh until an actual consequence")
 await wait_phase("ignored",60)
 check(r.stage=="damaged" and r.damaged==1 and r.repaired==0,"unattended actual warning leaves one local damaged relay")
 check(is_instance_valid(r.root) and not r.root.visible,"distant geometry culled")
 check(r.broken_root.visible and r.cache_root.visible and not r.intact_root.visible and not r.carry_root.visible,"actual damaged and uncollected kit state")
 var fixed_budget:=meshes(r)
 check(fixed_budget.x<=720 and fixed_budget.y<=22,"bounded actual mesh triangles and surfaces "+str(fixed_budget))
 check(i.interact().is_empty(),"no remote activation")
 await walk(Vector2(0,25.96))
 await walk(Vector2(0,40))
 await walk(Vector2(0,49))
 await walk(Vector2(-11.7,49))
 await walk(Vector2(-17.7,52.65))
 check(r.stage=="damaged" and r.root.visible,"player physically visits damage site")
 await layouts()
 await tap("Recoger repuestos",true)
 check(r.stage=="damaged" and r.cache_root.visible,"cancel does not collect")
 await tap("Recoger repuestos")
 check(r.stage=="carrying" and not r.cache_root.visible and r.carry_root.visible and not r.intact_root.visible,"only one real spare kit and visible carry")
 check(meshes(r.carry_root,true).x>0,"actual carried mesh")
 await layouts()
 await tap("Devolver repuestos")
 check(r.stage=="damaged" and r.cache_root.visible and not r.carry_root.visible,"return spare optional")
 await tap("Recoger repuestos")
 await walk(Vector2(-20.4,53.0))
 check(r.stage=="carrying" and r.broken_root.visible,"no automatic restoration on approach")
 var before:=meshes(r.broken_root,true)
 await tap("Restaurar baliza",true)
 check(r.stage=="carrying" and r.repaired==0,"canceled restore does not mutate world")
 await tap("Restaurar baliza")
 check(r.stage=="restored" and r.repaired==1 and r.damaged==1,"one explicit physical restoration")
 check(r.intact_root.visible and not r.broken_root.visible and not r.cache_root.visible and not r.carry_root.visible,"actual new geometry and used kit hidden")
 var after:=meshes(r.intact_root,true)
 check(before.x>0 and after.x>0 and before!=after,"geometry changes visibly before/after")
 check(i.ready_action().is_empty() and r.interact("recovery_repair").is_empty(),"cannot repeat completion")
 await layouts()
 check(m.pilot_state.state==snapshot and m.recovery_count==0,"no ledger/save side effect or movement recovery")
 print("PASS V61 actual reconstruction ",checks," checks, ",walked," m touch, mesh budget ",fixed_budget," damaged ",before," restored ",after," no handset FPS")
 quit(0)
