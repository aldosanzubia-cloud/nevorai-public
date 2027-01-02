extends SceneTree
## Independent V65 actual touchscreen nursery site, optional irrigation, lifecycle and physical verification.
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
var n
var crossed:=0.0
var geometry_triangles:=0
var geometry_surfaces:=0
var geometry_shapes:=0
var shadow_batches:=0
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
func surface_triangles(mesh:Mesh,j:int)->int:
 var a:=mesh.surface_get_arrays(j)
 if a[Mesh.ARRAY_INDEX]!=null and a[Mesh.ARRAY_INDEX].size()>0:return a[Mesh.ARRAY_INDEX].size()/3
 return a[Mesh.ARRAY_VERTEX].size()/3
func geometry_probe():
 for mi:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  check(mi.mesh!=null and mi.position.is_finite(),"real finite mesh instance")
  if mi.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:shadow_batches+=1
  for j in range(mi.mesh.get_surface_count()):
   geometry_triangles+=surface_triangles(mi.mesh,j);geometry_surfaces+=1
   var a:=mi.mesh.surface_get_arrays(j)
   var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var norms:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
   check(v.size()>0 and v.size()==norms.size(),"actual normal stream")
   for i in range(v.size()):
    check(v[i].is_finite() and norms[i].is_finite() and absf(norms[i].length()-1.0)<.02,"finite normalized vertex normal")
   var mat:Material=mi.get_active_material(j)
   check(mat is StandardMaterial3D and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"compatible opaque surface")
   for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture,mat.metallic_texture]:
    if tex!=null:check(tex.resource_path.begins_with("res://assets/"),"reuse actual local textures")
 for col:CollisionShape3D in n.find_children("*","CollisionShape3D",true,false):
  geometry_shapes+=1
  check(not col.disabled and col.shape!=null and col.position.is_finite(),"finite physical support and wall")
 check(geometry_triangles>0 and geometry_triangles<=5000 and geometry_surfaces<=18 and geometry_shapes>0 and geometry_shapes<=30 and shadow_batches<=1,"bounded local geometry, surfaces, collisions and shadow batches")
 check(n.find_children("*","Light3D",true,false).is_empty() and n.find_children("*","RigidBody3D",true,false).is_empty(),"no dynamic light or separate physics simulation")
 print("NURSERY GEOMETRY ",geometry_triangles," tris / ",geometry_surfaces," surfaces / ",geometry_shapes," shapes")
func ray(a:Vector3,b:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(a,b,1)
 return m.avatar.get_world_3d().direct_space_state.intersect_ray(q)
func is_nursery(hit:Dictionary)->bool:return not hit.is_empty() and n.is_ancestor_of(hit.collider)
func walk_nursery_route():
 await walk_main(Vector2(0,25.96))
 await walk_main(Vector2(0,4.0))
 await walk_main(Vector2(0,-12.0))
 await walk_main(Vector2(-15.2,-11.8))
func leave_nursery_route():
 await walk_main(Vector2(-18.65,-11.8))
 await walk_main(Vector2(-15.2,-11.8))
 await walk_main(Vector2(0,-12.0))
 await walk_main(Vector2(0,4.0))
 await walk_main(Vector2(0,26))
 await walk_main(Vector2(-2,26))
func physical_probe():
 var cap:=CapsuleShape3D.new();cap.radius=.235;cap.height=1.65
 var space:PhysicsDirectSpaceState3D=m.avatar.get_world_3d().direct_space_state
 var max_step:=0.0
 var min_y:=INF
 var max_y:=-INF
 for z in [-12.45,-12.1,-11.8,-11.45,-11.15]:
  var prev:=INF
  for i in range(81):
   var x:=lerpf(-15.05,-18.55,i/80.)
   var hit:=ray(Vector3(x,2.9,z),Vector3(x,-1.0,z))
   check(not hit.is_empty(),"dense actual ramp support")
   if hit.is_empty():continue
   var y:float=hit.position.y
   min_y=minf(min_y,y);max_y=maxf(max_y,y)
   if is_finite(prev):max_step=maxf(max_step,absf(y-prev))
   prev=y
   var q:=PhysicsShapeQueryParameters3D.new();q.shape=cap;q.collision_mask=1;q.transform=Transform3D(Basis.IDENTITY,hit.position+Vector3.UP*.86)
   check(space.intersect_shape(q,4).is_empty(),"dense clear entrance capsule")
 check(max_step<=.05 and max_y-min_y>.3 and absf(max_y-n.FLOOR)<.01,"continuous ramp and floor support")
 for x in [-21.4,-20.6,-19.8,-19.0,-18.5]:
  for z in [-13.55,-12.4,-11.8,-11.2,-9.45]:
   var roof:=ray(Vector3(x,4.0,z),Vector3(x,2.9,z))
   check(is_nursery(roof) and roof.position.y>=n.ROOF_BOTTOM,"actual roof solid above covered point")
   check(n.covered(Vector3(x,n.FLOOR,z)) and not n.covered(Vector3(x,3.5,z)),"coverage only at physical interior under roof")
 # Solid planter side walls at actual bed height, and clear central aisle.
 for x in [-21.2,-20.5,-19.6,-19.0]:
  for z in [-13.08,-9.92]:
   var bed:=ray(Vector3(x,2.3,z),Vector3(x,n.FLOOR-.1,z))
   check(is_nursery(bed) and bed.position.y>1.30,"visible raised bed has physical support")
 for y in [n.FLOOR+.2,n.FLOOR+.9,n.FLOOR+1.6]:
  var aperture:=ray(Vector3(-17.0,y,-11.8),Vector3(-20.2,y,-11.8))
  check(aperture.is_empty(),"central aisle physically traversable")
 print("NURSERY PHYSICAL 405 ramp rays/capsules, max adjacent step ",max_step,"m; roof and planter supports")
func to_valve():
 await walk_main(Vector2(-18.65,-11.8))
 check(n.covered(m.avatar.position) and m.inside_interior() and m.covered_civic_space(m.avatar.position),"actual ramp reached covered interior")
 check(not n.interaction_ready(m.avatar),"entrance cannot irrigate remotely")
 await walk_main(Vector2(-20.5,-11.8))
 await wait_action("Regar vivero")
 check(n.interaction_ready(m.avatar) and m.region_name()=="Interior · Vivero del Alba","physical valve approach and distinct place")
func verify_state(wet:bool,msg:String):
 check(n.watered==wet and n.cycles==int(wet),msg+" exact local irrigation count")
 check(n.dry_art.visible!=wet and n.wet_art.visible==wet,msg+" actual dry/wet mesh visibility")
 check(n.state_label.text==("SEMILLAS · RIEGO COMPLETO" if wet else "SEMILLAS · RIEGO PENDIENTE"),msg+" exact physical state text")
 check(n.dry_art.mesh!=n.wet_art.mesh,msg+" distinct physical mesh state")
func arena_roundtrip(wet:bool, saved:Dictionary):
 var nursery_id:int=n.get_instance_id()
 var dry_id:int=n.dry_art.get_instance_id()
 var wet_id:int=n.wet_art.get_instance_id()
 var col_id:int=n.solid.get_instance_id()
 await leave_nursery_route()
 await wait_action("Entrar a arena")
 var before:Vector3=m.avatar.position
 tap(m.offer_btn,19)
 await wait_mode("arena")
 demo=host.arena;enc=demo.encounter;hud=demo.hud
 await wait_frames(4)
 verify_active_arena("nursery parking")
 verify_state(wet,"parked")
 var parked_weather:float=m.weather.elapsed
 await wait_frames(hz*3)
 verify_state(wet,"after 3 seconds parked")
 check(m.weather.elapsed==parked_weather,"park freezes original world")
 unchanged(saved,"parked world saves untouched")
 tap(hud.btn_return_aurora,19)
 await wait_mode("aurora")
 check(host.aurora==m and m.get_instance_id()==original_id and m.is_inside_tree(),"same Aurora after optional entry")
 check(m.nursery==n and n.get_instance_id()==nursery_id and n.solid.get_instance_id()==col_id and n.dry_art.get_instance_id()==dry_id and n.wet_art.get_instance_id()==wet_id,"exact same nursery/mesh/collision nodes restored")
 check(m.avatar.position.distance_to(before)<.09 and m.move_id<0 and m.touch_move==Vector2.ZERO,"exact original avatar and no stale touch")
 check(map_signature()==initial_inputs and resize_signature()==initial_resize,"existing input map and unique viewport subscriptions preserved")
 verify_state(wet,"returned")
 unchanged(saved,"exact saves after optional arena")
 demo=null;enc=null;hud=null
 # An actual arena return deliberately fences stale input for the next
 # physics transition. Existing V63/V64 tests wait before a fresh drag.
 await wait_frames(hz)
 check(not m.arena_input_locked and not m.arena_transitioning,"host return input fence cleared naturally")
 await walk_main(Vector2(0,26));await walk_main(Vector2(0,4));await walk_main(Vector2(0,-12));await walk_main(Vector2(-15.2,-11.8));await walk_main(Vector2(-18.65,-11.8));await walk_main(Vector2(-20.5,-11.8))
 check(n.covered(m.avatar.position),"physical return to same nursery")
 verify_state(wet,"revisited")
func run():
 path="user://v65-nursery-"+str(Time.get_ticks_usec())+".save"
 var fixture=load("res://scripts/synthetic_state.gd").new();fixture.enable_local_save(path)
 check(fixture.apply_change(fixture.state.duplicate(true)) and fixture.apply_change(fixture.state.duplicate(true)),"valid isolated save and backup")
 var startup:String=ProjectSettings.get_setting("application/run/main_scene")
 check(startup=="res://scenes/aurora_app_shell.tscn","actual release startup")
 host=load(startup).instantiate();host.local_save_test_path=path;root.add_child(host);await wait_mode("aurora")
 m=host.aurora;original_id=m.get_instance_id();initial_inputs=map_signature();initial_resize=resize_signature()
 m.resident.set_physics_process(false);m.weather.set_process(false);m.weather.apply_phase(0)
 await wait_frames(hz)
 n=m.nursery
 var saved:=snapshot_kit()
 check(not saved.primary.is_empty() and not saved.backup.is_empty(),"valid isolated files")
 check(is_instance_valid(n) and n.enabled and n.is_inside_tree() and n.PLOT==Rect2(-22,-14,4,5),"new original site exists in real world")
 verify_state(false,"initial")
 check(not n.interaction_ready(m.avatar) and not av("Regar vivero"),"no remote watering/discovery gate")
 legacy_geometry();geometry_probe();physical_probe()
 await walk_nursery_route()
 check(not n.covered(m.avatar.position) and not n.interaction_ready(m.avatar),"outside roof at actual ramp toe")
 await to_valve()
 verify_state(false,"before")
 # Distinct dry and recovered geometry heights/stream signatures, not only a number or tint.
 check(n.wet_art.mesh.get_aabb().end.y-n.dry_art.mesh.get_aabb().end.y>.18,"actual seedlings recover visibly taller")
 check(n.wet_art.mesh.get_faces()!=n.dry_art.mesh.get_faces(),"actual geometry changes after irrigation")
 # Synthetic storm verifies same roof participates in existing rain/audio/health systems.
 m.weather.apply_phase(38);m.weather._process(0)
 check(not m.weather._rain.emitting and m.audio.inside_any_shelter(m.avatar.position),"roof shares actual rain and audio shelter")
 m.health.player_dose=5.0
 var dose:float=m.health.player_dose
 await wait_frames(hz*2)
 check(m.health.player_dose<dose-.4,"shelter shares health recovery rather than adding a cure")
 m.weather.apply_phase(0);m.weather._process(0)
 m.health.player_dose=0.0
 await wait_frames(3)
 await wait_action("Regar vivero")
 # Temporarily place QA-only solid between the actor and valve, verify proximity and LOS separately.
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
 var col:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(.09,2.6,.7);col.shape=sh;wall.add_child(col)
 m.world.add_child(wall);wall.position=Vector3(-20.9,1.6,-11.8)
 await wait_frames(4)
 check(not n.interaction_ready(m.avatar) and not av("Regar vivero") and not m.interact_primary(),"actual physical ray barrier blocks irrigation")
 verify_state(false,"blocked")
 wall.queue_free();await wait_frames(4);await wait_action("Regar vivero")
 var button_rect:Rect2=m.offer_btn.get_global_rect()
 check(m.touch_hud.safe_rect.encloses(button_rect) and m.touch_hud.button_at(button_rect.get_center())==m.offer_btn,"visible touch action unobstructed")
 tap(m.offer_btn,48,true);await wait_frames(3);verify_state(false,"cancelled touch")
 tap(m.phone.open_button,49);await wait_frames(3)
 check(m.phone.opened and not m.interact_primary() and not av("Regar vivero"),"phone modal blocks action")
 verify_state(false,"phone blocked");tap(m.phone.close_button,49);await wait_frames(3)
 await wait_action("Regar vivero")
 var bp:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(56,bp,true);host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT);await wait_frames(3);host.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN);touch(56,bp,false);await wait_frames(3)
 verify_state(false,"stale touch after focus")
 await wait_action("Regar vivero")
 var met=m.meteorite
 check(met.phase=="idle","meteor baseline")
 met.set_physics_process(false);met.phase="warning";await wait_frames(4)
 check(not av("Regar vivero") and not m.interact_primary(),"priority emergency blocks watering")
 verify_state(false,"warning blocked")
 met.phase="idle";met.set_physics_process(true);await wait_frames(4);await wait_action("Regar vivero")
 if mode=="park":
  await arena_roundtrip(false,saved);await wait_action("Regar vivero")
 tap(m.offer_btn,48);await wait_frames(4)
 verify_state(true,"explicit actual watering")
 check(m.dialogue_label.text.contains("Riego activado") and not n.interaction_ready(m.avatar) and not av("Regar vivero"),"local once-only actual success feedback")
 check(not m.interact_primary() and not n.irrigate(m.avatar),"duplicate cannot mutate")
 unchanged(saved,"watering and shelter do not charge, award, write or alter saves")
 if mode=="park":await arena_roundtrip(true,saved)
 await walk_main(Vector2(-18.65,-11.8));await walk_main(Vector2(-15.2,-11.8))
 check(not n.covered(m.avatar.position) and not m.inside_interior() and not n.interaction_ready(m.avatar),"actual exterior restores ordinary exploration")
 m.weather.apply_phase(38);m.weather._process(0)
 check(m.weather._rain.emitting and not m.audio.inside_any_shelter(m.avatar.position),"exterior resumes weather and audio")
 m.weather.apply_phase(0);m.weather._process(0)
 verify_state(true,"after exit")
 unchanged(saved,"all new local exploration unchanged save/backup/economy")
 print("PASS V65 actual nursery ",mode," ",hz," Hz ",checks," checks; actual player ",walked,"m; ",geometry_triangles," tris/",geometry_surfaces," surfaces/",geometry_shapes," collisions; no phone FPS/raster")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
