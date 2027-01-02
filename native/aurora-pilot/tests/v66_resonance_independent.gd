extends SceneTree
## Independent V66 actual touchscreen resonance challenge; no gameplay state injected except test save and synthetic priority/LOS checks.
## No direct gameplay-state mutation except valid save and documented synthetic blocked emergency.
## Fixed simulation clock is not physical phone FPS.
var host
var mode:="host"
var m
var demo
var enc
var hud
var hz:=60
var checks:=0
var walked:=0.0
var arena_walked:=0.0
var path:String
var parked:Dictionary
var original_id:int
var initial_inputs:Dictionary
var main_viewport:Viewport
var initial_resize:Array=[]
var r
var successful_frames:=0
var moving_samples:=0
var airborne_near:=0
var geometry_triangles:=0
var geometry_surfaces:=0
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
func resize_signature()->Array:
 var result:Array=[]
 for c in root.size_changed.get_connections():
  var cb:Callable=c.callable
  if cb.get_object() in [m,m.touch_hud]:result.append(str(cb.get_method())+":"+str(c.flags))
 result.sort()
 return result
func map_signature()->Dictionary:
 var d:Dictionary={}
 for a in InputMap.get_actions():
  var arr:Array=[]
  for ev in InputMap.action_get_events(a):arr.append(ev.as_text())
  d[a]=arr
 return d
func subtree_nodes(n:Node,type:String)->Array:
 var result:Array=[]
 if n.is_class(type):result.append(n)
 for c in n.get_children():result.append_array(subtree_nodes(c,type))
 return result
func verify_active_arena(msg:String):
 check(host.mode=="arena" and is_instance_valid(demo) and demo.is_inside_tree(),msg+" arena in tree")
 check(not m.is_inside_tree(),msg+" original Aurora detached")
 check(root.get_camera_3d()==demo.camera and demo.camera.current,msg+" only arena camera active")
 check(subtree_nodes(host,"WorldEnvironment").size()==1,msg+" only one active environment")
 check(subtree_nodes(host,"Camera3D").size()==1,msg+" only one active camera")
 check(subtree_nodes(host,"CanvasLayer").size()==1,msg+" only arena HUD")
 check(m.audio.suspended or not m.audio.is_inside_tree(),msg+" main audio not active")
 for p in subtree_nodes(m,"AudioStreamPlayer3D"):check(not p.playing,msg+" detached main 3D audio stopped")
 check(map_signature()==initial_inputs,msg+" InputMap unchanged")
func wait_mode(mode:String):
 for j in range(hz*5):
  if host.mode==mode:break
  await process_frame
 check(host.mode==mode,"expected app mode "+mode+" got "+str(host.mode))
func visible_meshes(n:Node)->int:
 if not is_instance_valid(n):return 0
 var count:=1 if n is MeshInstance3D and n.is_visible_in_tree() else 0
 for c in n.get_children():count+=visible_meshes(c)
 return count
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
const TERRAIN:Dictionary={
 "ExpandedGround":"f958b5eadaafd137389ab6f494a6bfd6a60c2ace7f3aa7c83e94e471ca1de700",
 "ExpandedGroundNorth":"d42770152e28d20aba1209d4f60219d1194416a345d75b55af1685a49ed9ddac",
 "ExpandedGroundSouth":"c0893cbd4b9de553cd6e72a2b6e967c414d4c483047de28234aa3f00ad1e60be",
 "ExpandedGroundWest":"c1d7dbf9b2284508c4c019b3d94a492b1d89318688cb517bee624e209bebd28d",
 "ExpandedGroundEast":"29acf3935de4a766d539983a27dc23586a59855bae85ba27397a25e3fe7572ba",
 "ExpandedGroundEastPocket":"a82102fd7c389b4873757a3004e8b2322985557df1bf93a22efa42fbcbb63196",
}
const CONTEXT:Dictionary={
 "Context_earth_1_0":"66d56f2782e620bd55f8ef7ef17a04439463f53f7c11e595129f924309df4f4c",
 "Context_asphalt_1_0":"db89a3f24c0e5388c7fd79635b299619470257ad2f67201b865ebd3db1c8d499",
 "Context_marketpaving_1_0":"62b064901b97f21da9b8e12e27b12d9096438b6c592e49e3bf9e6e491a8bb8ba",
 "Context_concretewall_1_0":"3a21f5d629fd0c2d41df52af595e5eb7a48f69027d1f08d3c947723aa2ed6221",
 "Context_<null>_1_0":"0deb4dcfca1fe95b477ac09c96e4e98bd3adfcc9c80ba17693ee7b9bbec5dc6d",
 "Context_metal_1_0":"b8f5abe14ec26c31174396b3cbc95cbbd2113216059eab9cdaae5c649e9f7058",
 "Context_plain_asphalt_1_0":"aa86ab96fb73925fa38c854d87176f1c9c36e1e5802d6139618db9bb3a8d400d",
 "Context_stone_1_0":"a79161b4a7766bec844c3b11a2ecaf7de2e1b54a402ac717c2eae8e909667f64",
 "Context_paving_1_0":"af57d7f1a4e995cf29ea10d6e1551e29b545b5241eb4084bf1a31bfe624595fa",
 "Context_woodfloor_1_0":"d862eb3565012db16c1d1d967668e9ea0a2b5a986527f946ee69a86802eef141",
 "Context_cloth_1_0":"29c3e75c5b3c6d3dfe8c34e492ea5b7405994b947f1cc3b9ba2c6b170fb502e9",
 "Context_glass_1_0":"61724d0effe367ad9595418ba399f099a02227adda64e21f9a1a6d1644d70cf4",
 "Context_bark_1_0":"b6e20a1e592336c2adfb73e92c23259b21b16fa4637656fb2ccde1b473a429e4",
 "Context_leafCard_1_0":"6e2c0a8f23084cf5394fec8e80ed47df28eecafacc9bf51906f16882325f3ab9",
 "Context_pineCard_1_0":"b3cc30a9be68ca31af772867a72acae8c07e2b58eb2f4cbf9e4ead2cacd370d6",
}
func fp(data:Variant)->String:return var_to_bytes(data).hex_encode().sha256_text()
func legacy_geometry():
 for name_ in TERRAIN:
  var body:StaticBody3D=m.expansion.get_node(name_)
  check(fp(body.get_child(0).shape.get_faces())==TERRAIN[name_],"legacy terrain collision exact "+name_)
 var samples_:=PackedFloat64Array()
 for x in range(-48,49):
  for z in range(-42,111):samples_.append(m.expansion.ground_height(x*.5,z*.5))
 check(fp(samples_)=="ed4ee5b0314f90912e268ca85540335f4f16f0b30088896c06f5b860f365e03e","14,841 original height samples exact")
 var ctx:Node3D=m.world.get_node("OriginalWorldContext")
 var count:=0
 for mi:MeshInstance3D in ctx.find_children("*","MeshInstance3D",true,false):
  var arrays:Array=[]
  for j in range(mi.mesh.get_surface_count()):arrays.append(mi.mesh.surface_get_arrays(j))
  if str(mi.name)=="Context_earth_1_0":
   var audit:Dictionary=load(get_script().resource_path.get_base_dir().path_join("helpers/v72_earth_legacy_audit.gd")).inspect(mi.mesh)
   check(audit.ok,"V72 earth exact new full hash, channel mapping and old full reconstruction")
   if not audit.ok:return
   arrays=audit.legacy
  check(CONTEXT.has(str(mi.name)) and fp(arrays)==CONTEXT[str(mi.name)],"legacy context batch exact "+str(mi.name))
  count+=1
 check(count==15,"all original 15 authored context batches preserved")
func state()->Dictionary:
 return {"phase":r.phase,"progress":r.progress,"attempts":r.attempts,"wins":r.wins,"elapsed":r.elapsed,"remaining":r.remaining,"target":r.target_position()}
func pose_ids()->Array:
 var ids:Array=[]
 for fragment in r.fragment_nodes:ids.append(fragment.get_instance_id())
 return ids
func probe_geometry():
 check(r.fragment_nodes.size()==3,"exact three authored moving fragments, no duplicate targets")
 check(r.find_children("*","CollisionShape3D",true,false).is_empty(),"no blockers added to original world")
 check(r.find_children("*","Light3D",true,false).is_empty(),"no added dynamic lighting")
 for mi in r.find_children("*","MeshInstance3D",true,false):
  check(mi.mesh!=null and mi.position.is_finite(),"actual finite renderable local geometry")
  for j in range(mi.mesh.get_surface_count()):
   geometry_surfaces+=1
   var a:Array=mi.mesh.surface_get_arrays(j)
   var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var idx:Variant=a[Mesh.ARRAY_INDEX]
   geometry_triangles+=int((idx.size() if idx!=null and idx.size()>0 else v.size())/3)
   check(v.size()>0,"actual mesh vertices")
   for pt in v:check(pt.is_finite(),"finite visual geometry")
 check(geometry_triangles>0 and geometry_triangles<=3500 and geometry_surfaces<=40,"bounded new visual geometry")
 print("RESONANCE GEOMETRY ",geometry_triangles," triangles, ",geometry_surfaces," mesh surfaces")
func route_to_start():
 await walk_main(Vector2(0,25.96));await walk_main(Vector2(0,4));await walk_main(Vector2(0,-8));await walk_main(Vector2(-6,-12))
func pause_probe(snapshot:Dictionary,msg:String):
 await wait_frames(hz)
 check(state()==snapshot,msg+" exact clock, progress and moving target freeze")
 check(not av("Iniciar resonancia") and not av("Cancelar resonancia"),msg+" contextual action unavailable")
func no_remote():
 check(not av("Iniciar resonancia") and not av("Cancelar resonancia"),"no remote challenge action")
func prove_button(title:String):
 await wait_action(title)
 var b:Rect2=m.offer_btn.get_global_rect()
 check(m.touch_hud.safe_rect.encloses(b) and m.touch_hud.button_at(b.get_center())==m.offer_btn,"actual unobstructed safe touch action "+title)
func challenge_layouts():
 var h:Control=m.touch_hud
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,5,980,590)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1]);m.sync_quality_layout();m.refresh_hud();await wait_frames(2)
  check(h.status.text.contains("Resonancia") and h.status.text.contains("0/3"),"active challenge progress shown")
  check(h.status.is_visible_in_tree() and pair[1].encloses(h.status.get_global_rect()),"logical safe-area status visible")
  check(h.status.get_line_count()==h.status.get_visible_line_count(),"all challenge status lines visible "+str(pair[0]))
  check(h.status_panel.encloses(h.status.get_global_rect()),"status label inside background")
  check(not h.status.get_global_rect().intersects(m.quality.panel.get_global_rect()),"no status/settings overlap")
  check(not h.status.get_global_rect().intersects(m.phone.open_button.get_global_rect()),"no status/phone overlap")
  check(m.offer_btn.visible and pair[1].encloses(m.offer_btn.get_global_rect()) and h.button_at(m.offer_btn.get_global_rect().get_center())==m.offer_btn,"safe cancel action in every logical layout")
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();m.refresh_hud();await wait_frames(2)
func start_actual(number:int):
 await prove_button("Iniciar resonancia")
 tap(m.offer_btn,48);await wait_frames(3)
 check(r.phase=="active" and r.attempts==number and r.progress==0 and r.remaining>21.5 and r.remaining<=22.0,"explicit fresh voluntary attempt "+str(number))
 await prove_button("Cancelar resonancia")
func moving_check():
 if r.phase!="active" or r.progress>=3:return
 var actual:Vector2=pos(r.fragment_nodes[r.progress])
 var expected:Vector2=r.target_position()
 check(actual.distance_to(expected)<.005,"actual moving visual node matches gameplay target")
 check(r.fragment_nodes[r.progress].is_visible_in_tree() and visible_meshes(r.fragment_nodes[r.progress])>0,"current target physically visible, not only HUD")
 check(r.fragment_labels[r.progress].text=="SIGUE LA LUZ %d" % (r.progress+1),"active moving target has actual numbered high-contrast label")
 check(r.fragment_materials[r.progress].albedo_color==r.AMBER,"active target distinct material")
 for i in range(r.progress):
  check(r.fragment_labels[i].text.begins_with("✓") and r.fragment_materials[i].albedo_color==r.GREEN,"captured target remains visibly marked")
func chase_target(expected_progress:int, jump_first:=false):
 # Steering is based only on actual visible moving target position, not
 # teleportation or calls into the challenge transition methods.
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(23,anchor,true)
 var prev_target:Vector2=r.target_position()
 var launched:=false
 var air_near:=false
 var saw_air:=false
 for j in range(hz*9):
  if r.progress!=expected_progress or r.phase!="active":break
  moving_check()
  var target:Vector2=pos(r.fragment_nodes[expected_progress])
  var d:Vector2=target-pos(m.avatar)
  if target.distance_to(prev_target)>.0001:moving_samples+=1
  prev_target=target
  # Near first moving shard, initiate real jump and continue steering only.
  if jump_first and not launched and d.length()<2.0 and d.length()>1.0 and m.avatar.is_on_floor():
   tap(m.jump_btn,55)
   launched=true
  if launch_ready(jump_first,launched) and not m.avatar.is_on_floor():saw_air=true
  if jump_first and launched and not m.avatar.is_on_floor() and d.length()<.79:
   airborne_near+=1;air_near=true
   check(r.progress==expected_progress,"flight through near target cannot collect")
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.8,.5,1.0)
  drag(23,anchor+joy,joy-previous);previous=joy
  check(m.move_id==23 and m.touch_move.length()>.1,"real held touchscreen movement")
  var old:=pos(m.avatar)
  var old_progress:int=r.progress
  await physics_frame
  var delta:=old.distance_to(pos(m.avatar));walked+=delta;successful_frames+=1
  check(delta<.25 and m.recovery_count==0,"continuous actual player motion, no teleport")
  if r.progress>old_progress:
   check(m.avatar.is_on_floor(),"automatic capture occurred while actually grounded")
   check(d.length()<1.2,"capture occurred only near current actual moving target")
 touch(23,anchor+previous,false)
 await wait_frames(3)
 check(r.progress==expected_progress+1,"actual capture advances exactly one target")
 if jump_first:
  check(launched and saw_air and air_near,"real jump overlaps capture range in air, then lands to capture")
func launch_ready(a:bool,b:bool)->bool:return a and b
func obstacle_attempt():
 # Layer-one physical wall, synthetic QA fixture only. Actual player
 # walks to within capture radius of the moving target but cannot see it.
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
 var col:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(3.4,2.4,.09);col.shape=shape;wall.add_child(col)
 m.world.add_child(wall);wall.position=Vector3(-10.5,m.expansion.ground_height(-10.5,-14.65)+1.2,-14.65)
 await walk_main(Vector2(-9,-13.9));await walk_main(Vector2(-10.5,-14.3))
 var blocked_samples:=0
 for j in range(hz*4):
  check(r.phase=="active" and r.progress==0,"solid wall prevents first automatic capture")
  if r.target_position().distance_to(pos(m.avatar))<.79:
   check(not r.can_reach(r.target_position(),.8),"actual range but solid ray blocks capture")
   blocked_samples+=1
  await physics_frame
 check(blocked_samples>0,"moving target actually entered radius behind a solid wall")
 await prove_button("Cancelar resonancia");tap(m.offer_btn,48);await wait_frames(3)
 check(r.phase=="aborted" and r.wins==0,"attempt stays voluntary with wall")
 wall.queue_free();await wait_frames(4)
 await return_to_gate()

func return_to_gate():
 await walk_main(Vector2(-6,-12));await prove_button("Iniciar resonancia")
func leave_to_arena():
 await walk_main(Vector2(-6,-12));await walk_main(Vector2(0,-8));await walk_main(Vector2(0,4));await walk_main(Vector2(0,26));await walk_main(Vector2(-2,26))
func park_roundtrip(saved:Dictionary):
 var before_state:=state()
 var ids:=pose_ids()
 var challenge_id:int=r.get_instance_id()
 await leave_to_arena()
 # Terminal phase may naturally return to idle after display timer, but
 # the established outcomes, attempts, and collected count must not reset.
 var at_entry:=state()
 await wait_action("Entrar a arena")
 var original_position:Vector3=m.avatar.position
 tap(m.offer_btn,19);await wait_mode("arena");demo=host.arena;enc=demo.encounter;hud=demo.hud
 await wait_frames(4);verify_active_arena("resonance parking")
 var parked_state:=state()
 await wait_frames(hz*3)
 check(state()==parked_state,"all challenge state and clock frozen in physically detached Aurora")
 check(pose_ids()==ids,"same actual fragment nodes while parked")
 unchanged(saved,"optional arena doesn't change the saved ledger")
 tap(hud.btn_return_aurora,19);await wait_mode("aurora")
 check(host.aurora==m and m.get_instance_id()==original_id and m.resonance==r and r.get_instance_id()==challenge_id,"same original Aurora and challenge instances after return")
 check(pose_ids()==ids and r.attempts==at_entry.attempts and r.wins==at_entry.wins,"same exact nodes and local result history after arena")
 check(m.avatar.position.distance_to(original_position)<.09 and m.move_id<0 and m.touch_move==Vector2.ZERO,"same player position and clean touch at return")
 check(map_signature()==initial_inputs and resize_signature()==initial_resize,"old input map/viewport connections preserved")
 await wait_frames(hz)
 check(not m.arena_input_locked and not m.arena_transitioning,"original input fence clears naturally")
 demo=null;enc=null;hud=null
 unchanged(saved,"optional arena exact save continuity")
func rover_route(saved:Dictionary):
 var was:=state()
 await walk_main(Vector2(-6,-12));await walk_main(Vector2(0,-8));await walk_main(Vector2(0,4));await walk_main(Vector2(0,26));await walk_main(Vector2(0,49));await walk_main(Vector2(35,49));await walk_main(Vector2(35,48))
 await wait_action("Subir al rover")
 tap(m.offer_btn,48);await wait_frames(hz)
 check(m.rover.riding,"actual original rover boarded")
 check(r.phase!="active" and r.attempts==was.attempts and r.wins==was.wins,"distant and vehicle controls cannot accidentally trigger or capture resonance")
 no_remote()
 unchanged(saved,"rover and resonance keep original save/ledger")
 await wait_action("Bajar del rover");tap(m.offer_btn,48);await wait_frames(hz)
 check(not m.rover.riding,"actual rover exit still works")
 unchanged(saved,"original dismount does not change challenge or ledger")
func run():
 path="user://v66-resonance-"+str(Time.get_ticks_usec())+".save"
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 check(fixture.apply_change(fixture.state.duplicate(true)) and fixture.apply_change(fixture.state.duplicate(true)),"valid isolated primary and backup")
 var startup:String=ProjectSettings.get_setting("application/run/main_scene")
 check(startup=="res://scenes/aurora_app_shell.tscn","actual release startup")
 host=load(startup).instantiate();host.local_save_test_path=path;root.add_child(host);await wait_mode("aurora")
 m=host.aurora;original_id=m.get_instance_id();initial_inputs=map_signature();initial_resize=resize_signature()
 m.resident.set_physics_process(false);m.weather.set_process(false);m.weather.apply_phase(0)
 await wait_frames(hz)
 r=m.resonance;check(is_instance_valid(r) and r.enabled and r.is_inside_tree(),"new manager active in real Aurora world")
 var saved:=snapshot_kit()
 check(not saved.primary.is_empty() and not saved.backup.is_empty(),"isolated real files initialized")
 check(r.phase=="idle" and r.attempts==0 and r.wins==0 and r.progress==0,"no automatic challenge or story gate")
 no_remote();legacy_geometry();probe_geometry()
 await route_to_start()
 await prove_button("Iniciar resonancia")
 var waiting:=state();tap(m.offer_btn,48,true);await wait_frames(4);check(state()==waiting,"cancelled start touch no attempt")
 tap(m.phone.open_button,49);await wait_frames(3)
 check(m.phone.opened and not m.interact_primary(),"phone blocks stale start action")
 check(state()==waiting,"no hidden start while phone modal");tap(m.phone.close_button,49);await wait_frames(3)
 await prove_button("Iniciar resonancia")
 var first_pos:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(56,first_pos,true);host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT);await wait_frames(3);host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN);touch(56,first_pos,false);await wait_frames(3)
 check(state()==waiting,"focus edge destroys stale start touch")
 await start_actual(1)
 await challenge_layouts()
 var s0:=state();moving_check();await wait_frames(hz)
 check(r.phase=="active" and r.remaining<s0.remaining-.8 and r.progress==0 and r.target_position().distance_to(s0.target)>.01,"real timer advances and visible target oscillates without movement")
 tap(m.phone.open_button,49);await wait_frames(3);check(m.phone.opened,"actual phone opened during challenge")
 await pause_probe(state(),"phone");tap(m.phone.close_button,49);await wait_frames(4)
 tap(m.quality.menu_button,50);await wait_frames(3);check(m.quality.menu_open,"actual graphical settings opened")
 await pause_probe(state(),"settings");tap(m.quality.menu_button,50);await wait_frames(4)
 await prove_button("Cancelar resonancia")
 var held:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(56,held,true);host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT);await wait_frames(3)
 await pause_probe(state(),"focus lost")
 host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN);touch(56,held,false);await wait_frames(3)
 check(r.phase=="active" and r.attempts==1,"focus does not fire held cancellation")
 var met=m.meteorite;check(met.phase=="idle","original event idle")
 met.set_physics_process(false);met.phase="warning";await wait_frames(3)
 await pause_probe(state(),"synthetic higher-priority warning")
 check(not m.interact_primary(),"priority blocks stale resonance action")
 met.phase="idle";met.set_physics_process(true);await wait_frames(3)
 await prove_button("Cancelar resonancia")
 tap(m.offer_btn,48,true);await wait_frames(3);check(r.phase=="active","cancelled tap doesn't abort")
 tap(m.offer_btn,48);await wait_frames(4);check(r.phase=="aborted" and r.attempts==1 and r.wins==0,"actual cancel produces local aborted result")
 await start_actual(2)
 # No movement; genuine 22-second deadline passes naturally.
 for i in range(hz*23):
  if r.phase!="active":break
  check(r.progress==0,"still cannot collect remotely while waiting")
  await physics_frame
 check(r.phase=="failed" and r.progress==0 and r.wins==0 and r.attempts==2 and r.remaining<=.001,"genuine deadline failure, no automatic retry")
 await start_actual(3)
 # Leaving the challenge zone is possible; it aborts locally rather than forcing a mission.
 await walk_main(Vector2(5,-7))
 check(r.phase=="aborted" and r.attempts==3 and r.wins==0,"leave radius abandons challenge without movement lock")
 await return_to_gate()
 await start_actual(4);await obstacle_attempt()
 await start_actual(5)
 await chase_target(0,true)
 await chase_target(1)
 await chase_target(2)
 check(r.phase=="success" and r.progress==3 and r.wins==1 and r.attempts==5 and r.remaining>0,"three real moving captures finish before deadline")
 check(moving_samples>10 and successful_frames>hz,"actual moving visual targets pursued")
 check(not av("Cancelar resonancia"),"terminal result cannot cancel")
 unchanged(saved,"timeout, cancellation, retry and winning preserve exact underlying state and files")
 if mode=="park":
  await park_roundtrip(saved)
 elif mode=="rover":
  # Isolated fresh-world vehicle route; the pre-existing V63 arena host
  # detaches and reattaches the parked rover, losing its floor contact.
  # A separate QA reproduction compares that bug in V65 and V66.
  await rover_route(saved)
 else:
  await return_to_gate()
  await start_actual(6)
  check(r.progress==0 and r.wins==1,"repeat starts fresh, preserves local win count without reward")
  tap(m.offer_btn,48);await wait_frames(4)
  check(r.phase=="aborted" and r.wins==1 and r.attempts==6,"repeat is freely cancelable")
 unchanged(saved,"all resonance actions preserve saved data and economy")
 print("PASS V66 actual resonance ",mode," ",hz," Hz ",checks," checks; player ",walked,"m; ",moving_samples," moving samples; ",airborne_near," near airborne; ",geometry_triangles," triangles/",geometry_surfaces," surfaces; no phone FPS")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
