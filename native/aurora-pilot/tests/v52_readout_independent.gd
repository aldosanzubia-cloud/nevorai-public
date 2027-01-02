extends SceneTree
## Independent V52 native touch, physical screen and legacy observatory invariant audit.
var m
var hz:=60
var travelled:=0.0
var count:=0
var samples:=0
var covered_samples:=0
var o:Node3D
var path:String
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 count+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var p:Vector3=m.avatar.position
 await physics_frame
 var q:Vector3=m.avatar.position
 var distance:=Vector2(q.x-p.x,q.z-p.z).length()
 check(distance<.25 and q.y>-1.2 and m.recovery_count==0,"continuous physics; no recovery or teleport")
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
func mesh_fp(mesh:Mesh)->String:
 var arr:Array=[]
 for i in range(mesh.get_surface_count()):arr.append(mesh.surface_get_arrays(i))
 return fp(arr)

func ray_down(x:float,z:float,top:=1.3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(o.to_global(Vector3(x,top,z)),o.to_global(Vector3(x,-2,z)),1)
 return m.avatar.get_world_3d().direct_space_state.intersect_ray(q)
func on_observatory(hit:Dictionary)->bool:
 return not hit.is_empty() and o.is_ancestor_of(hit.collider)
func check_legacy_geometry():
 for name_ in TERRAIN:
  var body:StaticBody3D=m.expansion.get_node(name_)
  check(fp(body.get_child(0).shape.get_faces())==TERRAIN[name_],"legacy terrain hash exact before impact "+name_)
 var samples_:=PackedFloat64Array()
 for x in range(-48,49):
  for z in range(-42,111):samples_.append(m.expansion.ground_height(x*.5,z*.5))
 check(fp(samples_)=="ed4ee5b0314f90912e268ca85540335f4f16f0b30088896c06f5b860f365e03e","14,841 exact old height samples")
 var ctx:Node3D=m.world.get_node("OriginalWorldContext")
 var n:=0
 for mi:MeshInstance3D in ctx.find_children("*","MeshInstance3D",true,false):
  n+=1
  var context_fp:String=mesh_fp(mi.mesh)
  if str(mi.name)=="Context_earth_1_0":
   var audit:Dictionary=load(get_script().resource_path.get_base_dir().path_join("helpers/v72_earth_legacy_audit.gd")).inspect(mi.mesh)
   check(audit.ok,"V72 earth exact new full hash, channel mapping and old full reconstruction")
   if not audit.ok:return
   context_fp=fp(audit.legacy)
  check(CONTEXT.has(str(mi.name)) and context_fp==CONTEXT[str(mi.name)],"legacy context batch exact "+str(mi.name))
 check(n==CONTEXT.size(),"all 15 authored context batches preserved")
func geometry_probe():
 var tris:=0;var surfaces_:=0;var cols:=0
 for mi:MeshInstance3D in o.find_children("*","MeshInstance3D",true,false):
  check(mi.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mi.mesh.get_surface_count()==1,"one opaque shadowless batch")
  for j in range(mi.mesh.get_surface_count()):
   surfaces_+=1
   var mat:Material=mi.mesh.surface_get_material(j)
   check(mat is StandardMaterial3D and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"Compatibility material")
   if mat is StandardMaterial3D:
    for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture,mat.metallic_texture]:
     if tex!=null:check(tex.resource_path.begins_with("res://assets/scans/"),"existing CC0 texture only")
   var arr:=mi.mesh.surface_get_arrays(j)
   var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
   var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV];var tangent:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT]
   tris+=v.size()/3
   check(v.size()==n.size() and uv.size()==v.size() and tangent.size()==v.size()*4,"real mesh UV/normal/tangent streams")
   for i in range(v.size()):
    check(v[i].is_finite() and n[i].is_finite() and absf(n[i].length()-1.)<.005 and uv[i].is_finite(),"finite normal and UV")
    var t:=Vector3(tangent[i*4],tangent[i*4+1],tangent[i*4+2])
    check(t.is_finite() and absf(t.length()-1.)<.01 and absf(t.dot(n[i]))<.02,"finite orthogonal tangent")
   for i in range(0,v.size(),3):
    var a:Vector3=v[i];var b:Vector3=v[i+1];var c:Vector3=v[i+2]
    var cross:Vector3=(b-a).cross(c-a)
    check(cross.length_squared()>1e-14 and cross.dot(n[i])<0,"valid outward winding")
 for col:CollisionShape3D in o.find_children("*","CollisionShape3D",true,false):
  cols+=1
  check(not col.disabled and (col.shape is BoxShape3D or col.shape is ConcavePolygonShape3D),"valid static support")
 check(tris==1168+70 and tris<=1400 and tris==o.triangles and surfaces_==3 and cols==11,"actual 1168 original +70 V55 triangles, 3 surfaces, 11 shapes")
 check(o.find_children("*","Light3D",true,false).is_empty() and o.find_children("*","RigidBody3D",true,false).is_empty(),"no dynamic lights or bodies")
 print("OBSERVATORY ",tris," tris / ",surfaces_," surfaces / ",cols," shapes")
 # Independent dense access ray and capsule probe over five tracks.
 var capsule:=CapsuleShape3D.new();capsule.radius=.235;capsule.height=1.65
 var space:PhysicsDirectSpaceState3D=m.avatar.get_world_3d().direct_space_state
 var max_step:=0.0;var min_y:=INF;var max_y:=-INF
 for z in [18.18,18.48,18.8,19.12,19.42]:
  var prev:=INF
  for i in range(61):
   var x:=lerpf(16.12,o.RAMP.end.x+.15,i/60.0)
   var hit:=ray_down(x,z)
   check(not hit.is_empty(),"dense actual ramp and original terrain support")
   if hit.is_empty():continue
   var y:float=o.to_local(hit.position).y
   min_y=minf(min_y,y);max_y=maxf(max_y,y)
   if is_finite(prev):max_step=maxf(max_step,absf(y-prev))
   prev=y
   var q:=PhysicsShapeQueryParameters3D.new();q.shape=capsule;q.collision_mask=1;q.transform=Transform3D(Basis.IDENTITY,hit.position+Vector3.UP*.86)
   check(space.intersect_shape(q,4).is_empty(),"dense actual clear entrance capsule")
 check(max_step<.045 and min_y>.20 and max_y<.55,"continuous support across ramp lip")
 print("ACCESS 305 ray+capsule pairs; max adjacent step ",max_step,", ground range ",min_y,"..",max_y)
 for x in [13.5,14.0,14.8,15.4,16.1]:
  for z in [17.0,17.8,18.8,19.5,20.5]:
   var hit:=ray_down(x,z,5.0)
   check(on_observatory(hit) and o.to_local(hit.position).y>=3.09 and o.to_local(hit.position).y<=3.42,"physical roof above actual interior")
   check(o.covered(o.to_global(Vector3(x,.53,z))) and not o.covered(o.to_global(Vector3(x,3.5,z))),"inside covered, not roof top")
 # Three horizontal aperture paths at different heights; closed walls elsewhere.
 for z in [18.2,18.8,19.4]:
  for y in [.75,1.4,2.48]:
   var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(o.to_global(Vector3(17.0,y,z)),o.to_global(Vector3(16.15,y,z)),1))
   check(hit.is_empty(),"physical entrance clear")
 for z in [17.25,20.35]:
  var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(o.to_global(Vector3(17,1.4,z)),o.to_global(Vector3(16.1,1.4,z)),1))
  check(on_observatory(hit),"actual side walls solid")
func click_offer():
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(p,true);touch(p,false)
 await frames(3)
func local_walk(x:float,z:float):
 var p:Vector3=o.to_global(Vector3(x,o.FLOOR,z))
 await walk(Vector2(p.x,p.z))
func enter_observatory():
 await walk(Vector2(0,4.0))
 await walk(Vector2(11.2,4.0))
 await local_walk(o.RAMP.end.x+.5,18.8)
 check(not o.covered(m.avatar.position) and not o.interaction_ready(m.avatar),"actual exterior not shelter nor console")
 await local_walk(15.95,18.8)
 check(o.inside(m.avatar.position) and m.inside_interior() and m.covered_civic_space(m.avatar.position),"actual main entrance shelter")
 await local_walk(14.80,18.8)
 check(o.interaction_ready(m.avatar) and m.offer_btn.visible and m.offer_btn.text=="Consultar clima","near visible actual console")
func exit_observatory():
 await local_walk(o.RAMP.end.x+.5,18.8)
 check(not o.covered(m.avatar.position) and not o.interaction_ready(m.avatar),"actual exit no ghost interaction")
 await walk(Vector2(11.2,4.0))
 await walk(Vector2(0,4.0))
func spawn_world():
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 o=m.observatory
 m.weather.set_process(false);m.weather.apply_phase(0)
const OLD_MESHES:Dictionary={
 "MineralPaving":"15f3655fac791e5261627e25fc82661f0849fdc05674e7747e63c89fc76df638",
 "FramedConcrete":"a976a57803b781111f696dd1893b7ff40c5c1a0f7c6337da69046d991097435c",
 "CivicInstrument":"627f405a7f0f79dc3f45d77f9a2b096ce0f7686b9e6153b13292fa9273b802f8",
}
func verify_old_observatory():
 var n:=0
 for mi:MeshInstance3D in o.find_children("*","MeshInstance3D",true,false):
  check(OLD_MESHES.has(str(mi.name)),"only three original mesh batches")
  var arr:Array=mi.mesh.surface_get_arrays(0)
  if mi.name=="CivicInstrument":
   # V55 appends exactly 210 vertices: retain the entire previous stream
   # fingerprints by slicing the original prefix; still verify all new
   # vertices for finite UV/normals/tangents/winding in geometry_probe().
   var old_count:=2970
   check(arr[Mesh.ARRAY_VERTEX].size()==old_count+210,"exact V55 appended triangle delta")
   for channel in range(arr.size()):
    if arr[channel]==null:continue
    var stride:=4 if channel in [Mesh.ARRAY_TANGENT,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS] else 1
    check(arr[channel].size()==(old_count+210)*stride,"exact full stream length")
    arr[channel]=arr[channel].slice(0,old_count*stride)
   var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
   var all_colors:PackedColorArray=arr[Mesh.ARRAY_COLOR]
   arr[Mesh.ARRAY_COLOR]=null
   var other:=PackedColorArray();var panel:=PackedColorArray();var ids:=PackedInt32Array()
   for j in range(vertices.size()):
    var p:=vertices[j];var c:=all_colors[j]
    if p.x>=13.6949 and p.x<=13.7071 and p.y>=1.3699 and p.y<=1.7301 and p.z>=18.2149 and p.z<=19.3851:
     panel.append(c);ids.append(j)
     check(absf(c.r-.018)<.0041 and absf(c.g-.035)<.0041 and absf(c.b-.042)<.0041 and c.a==1.0,"exact dark screen box vertex tint, quantized")
    else:other.append(c)
   check(ids.size()==36 and ids[0]==1566 and ids[-1]==1601,"exact screen-only 36 vertex box range")
   check(fp(other)=="6bf032b08c061238317399fd5ea20db5c86a9fb4d1fb7d18f5cefd30bb3a5f9a","all 2,934 non-screen color vertices byte exact")
   check(fp(panel)!="e47c47b82942e1b28a7730085dcfd8a1e221e60fb7bdb80d05839067aeb78a82","only screen color differs from old")
   print("SCREEN COLOR ",panel[0]," / 36; geometry unaffected; remaining 2934 color vertices byte exact")
  check(fp(arr)==OLD_MESHES[str(mi.name)],"old exact position, index, UV, normal, tangent and original other streams "+str(mi.name))
  check(mi.transform==Transform3D.IDENTITY,"old mesh transform exact")
  n+=1
 check(n==3,"same three batched geometry nodes")
 var col_entries:Array=[]
 for c:CollisionShape3D in o.find_children("*","CollisionShape3D",true,false):
  var data:Variant=c.shape.size if c.shape is BoxShape3D else c.shape.get_faces()
  col_entries.append([c.transform,data,c.disabled])
 check(fp(col_entries)=="acb32080bb80b7473a6c90a259cce344adbd78ab6d9ce5fd1163dd16502df7ed","all 11 previous collision shapes, ramp faces and transforms byte exact")
 check(o.position.distance_to(Vector3(30,-.071,-14.65))<.00001 and absf(o.rotation.y+PI*.5)<.00001,"original world position and orientation")
 var sign:Label3D=o.get_node("ObservatorySign")
 check(sign.text=="OBSERVATORIO · LÚMINA" and sign.position.distance_to(Vector3(16.507,2.825,18.8))<.00001 and absf(sign.rotation.y-PI*.5)<.00001,"old exterior sign intact")
func screen()->Node3D:return o.get_node("ConsoleReadout")
func weather_label()->Label3D:return screen().get_node("WeatherReadout")
func impact_label()->Label3D:return screen().get_node("ImpactReadout")
func settle_screen():
 await frames(ceili(.55*hz))
func screen_labels(weather_:String,impact_:String):
 check(screen().is_visible_in_tree(),"readout visible while physically nearby in the room")
 check(weather_label().text=="CLIMA · "+weather_,"real authoritative weather label "+weather_label().text)
 check(impact_label().text=="METEORITO · "+impact_,"real authoritative meteorite label "+impact_label().text)
func screen_geometry():
 check(o.find_children("*","Label3D",true,false).size()==4,"bounded 3 new physical glyph rows plus original exterior sign")
 var timer:Timer=o.get_node("ConsoleRefresh")
 check(absf(timer.wait_time-.25)<.00001 and not timer.one_shot and timer.process_callback==Timer.TIMER_PROCESS_PHYSICS,"four-Hz physics timer, no per-frame refresh")
 var names:=["ReadoutTitle","WeatherReadout","ImpactReadout"]
 var prior_y:=INF
 for name_ in names:
  var lbl:Label3D=screen().get_node(name_)
  var pos:Vector3=o.to_local(lbl.global_position)
  check(pos.x>13.707 and pos.x<13.735 and absf(pos.z-18.8)<.001 and pos.y>1.37 and pos.y<1.73 and pos.y<prior_y,"label row anchored just above original panel front")
  check(not lbl.no_depth_test and not lbl.fixed_size and lbl.billboard==BaseMaterial3D.BILLBOARD_DISABLED,"physically occludable stable nonbillboard glyphs")
  var font:Font=lbl.font if lbl.font!=null else ThemeDB.fallback_font
  var sz:Vector2=font.get_string_size(lbl.text,HORIZONTAL_ALIGNMENT_LEFT,-1,lbl.font_size)*lbl.pixel_size
  check(sz.is_finite() and sz.x<=1.14 and sz.y<.105 and sz.y>.018,"font measured row fits inside existing panel, readable size "+str(sz))
  prior_y=pos.y
  var panel_luma:=Color(.018,.035,.042).get_luminance()
  var text_luma:=lbl.modulate.srgb_to_linear().get_luminance()
  var ratio:float=(text_luma+.05)/(panel_luma+.05)
  check(ratio>7.0,"nominal palette contrast above 7:1; not phone measured")
  print("LABEL FIT ",name_," ",lbl.text," ",sz," nominal contrast ",ratio)
 check(screen().get_node("ReadoutTitle").text=="LÚMINA · ESTADO LOCAL","original title")
func screen_clear_and_quality():
 await settle_screen()
 screen_labels("DESPEJADO","SIN IMPACTO")
 screen_geometry()
 for mode in [0,1,2]:
  check(m.quality.set_mode(mode,false),"actual quality profile set")
  await settle_screen()
  screen_labels("DESPEJADO","SIN IMPACTO")
 var writes:int=o.readout_updates
 var polls:int=o.readout_samples
 await frames(hz*2)
 check(o.readout_updates==writes,"unchanged real data does not rewrite label")
 check(o.readout_samples-polls>=7 and o.readout_samples-polls<=9,"actual sampling stays at four Hz across two seconds")
func test_weather_variants():
 # Every label comes from original live weather controller; no synthetic name set.
 for t in [16.0,24.0,38.0,64.0,0.0]:
  var prior:=weather_label().text
  var writes:int=o.readout_updates
  m.weather.apply_phase(t)
  var expected:String=m.weather.weather_name.to_upper()
  await settle_screen()
  screen_labels(expected,"SIN IMPACTO")
  if prior!="CLIMA · "+expected:check(o.readout_updates>writes and o.readout_updates<=writes+2,"bounded visual update on changed authority")
  else:check(o.readout_updates==writes,"same data not rewritten")
  screen_geometry()
func run():
 path="user://v52_qa_"+str(Time.get_ticks_usec())+".save"
 await spawn_world()
 check(is_instance_valid(o) and o.enabled,"observatory built in exact main")
 check(not o.interaction_ready(m.avatar),"spawn cannot query remotely")
 await settle_screen()
 check(not screen().is_visible_in_tree(),"no draw of labels far from observatory")
 verify_old_observatory()
 check_legacy_geometry();geometry_probe()
 var initial:Dictionary=m.pilot_state.state.duplicate(true)
 await walk(Vector2(0,m.avatar.position.z))
 await enter_observatory()
 var state:Dictionary=m.pilot_state.state.duplicate(true)
 var bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
 check(m.region_name()=="Interior · Observatorio","actual region name")
 await screen_clear_and_quality()
 await test_weather_variants()
 # At the far inside corner, Ahorro culls text while high profiles display it.
 await local_walk(15.95,20.32)
 check(o.covered(m.avatar.position),"actual distant interior position")
 check(m.quality.set_mode(0,false),"Ahorro profile actual")
 await settle_screen()
 check(not screen().is_visible_in_tree(),"Ahorro distance gate prevents draw in far interior")
 check(m.quality.set_mode(2,false),"Alto profile actual")
 await settle_screen()
 screen_labels("DESPEJADO","SIN IMPACTO")
 await local_walk(14.80,18.8)
 await settle_screen()
 check(o.interaction_ready(m.avatar),"return to console ready")
 await click_offer()
 check(m.dialogue_label.text=="Observatorio · Despejado · Sin impacto registrado","actual clear state read")
 # Physical LOS denial: isolated wall fixture only, no player relocation.
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
 var box:=BoxShape3D.new();box.size=Vector3(.12,1.5,.7)
 var col:=CollisionShape3D.new();col.shape=box;wall.add_child(col)
 m.world.add_child(wall);wall.global_position=o.to_global(Vector3(14.28,1.2,18.8));wall.global_rotation.y=o.global_rotation.y
 await frames(3)
 check(not o.interaction_ready(m.avatar),"actual blocked ray rejects console")
 check(not m.offer_btn.visible or m.offer_btn.text!="Consultar clima","HUD hides blocked interaction")
 wall.free();await frames(3)
 check(o.interaction_ready(m.avatar),"LOS restored")
 m.weather.apply_phase(38);m.weather._process(.0)
 check(not m.weather._rain.emitting and m.audio.inside_any_shelter(m.avatar.position),"actual roof suppresses rain and shares audio")
 m.health.player_dose=5.0
 var dose:float=m.health.player_dose
 await frames(hz*2)
 check(m.health.player_dose<dose-.4,"existing shelter health dose decays")
 await click_offer()
 check(m.dialogue_label.text=="Observatorio · Tormenta eléctrica · Sin impacto registrado","actual storm state read")
 check(m.pilot_state.state==state and FileAccess.get_file_as_bytes(path)==bytes,"read-only status and shelter preserve save")
 m.weather.apply_phase(0);m.weather._process(0)
 await exit_observatory()
 check(not m.inside_interior() and m.recovery_count==0,"exit restored normal world")
 await settle_screen()
 check(not screen().is_visible_in_tree(),"readout hidden outside room despite physical panel distance")
 var hidden_writes:int=o.readout_updates
 m.weather.apply_phase(38.0)
 await settle_screen()
 check(o.readout_updates==hidden_writes and not screen().is_visible_in_tree(),"hidden screen does not rebuild text on changed weather")
 m.weather.apply_phase(0.0)
 # Authentic meteorite activation on existing route, not fake phase assignment.
 await walk(Vector2(0,-12));await walk(Vector2(14.2,-12))
 check(m.meteorite.observation_ready() and m.offer_btn.text=="Observar meteorito","old physical meteorite trigger reachable")
 var before_event:Dictionary=m.pilot_state.state.duplicate(true)
 # Independent observer fixture keeps screen in view while actual avatar triggers
 # the remote event. Only display visibility reference is changed; meteorite
 # advances authentically and the actor never teleports.
 var probe:=Node3D.new();probe.name="QAReadoutObserver";o.add_child(probe)
 probe.global_position=o.to_global(Vector3(14.8,.53,18.8))
 o._readout_actor=probe
 await settle_screen()
 screen_labels("DESPEJADO","SIN IMPACTO")
 await click_offer()
 check(m.meteorite.phase=="warning" and o.read_status(m.weather,m.meteorite).contains("Alerta de meteorito"),"observatory reads actual warning")
 await settle_screen()
 screen_labels("DESPEJADO","ALERTA")
 screen_geometry()
 check(impact_label().modulate==Color("#ffd29a"),"authentic alert amber")
 check(m.pilot_state.state==before_event,"warning read never commits")
 await frames(ceili(hz*4.2))
 check(m.meteorite.phase=="falling" and o.read_status(m.weather,m.meteorite).contains("Meteorito en descenso"),"observatory reads actual falling phase")
 await settle_screen()
 screen_labels("DESPEJADO","EN DESCENSO")
 screen_geometry()
 # Watch real event transition (no fake phase assignment) and sample during impact.
 for i in range(hz*5):
  if m.meteorite.phase=="impact":break
  await step()
 check(m.meteorite.phase=="impact","actual impact transition")
 await settle_screen()
 screen_labels("DESPEJADO","IMPACTO CONFIRMADO")
 screen_geometry()
 await frames(hz*2)
 check(m.meteorite.phase=="complete" and o.read_status(m.weather,m.meteorite).contains("Cráter registrado"),"observatory reads real completed event")
 await settle_screen()
 screen_labels("DESPEJADO","CRÁTER REGISTRADO")
 check(impact_label().modulate==Color("#acdfeb"),"authentic completed crater tint")
 o._readout_actor=m.avatar
 probe.free()
 await settle_screen()
 check(not screen().is_visible_in_tree(),"remote screen hidden with actual driver restored")
 # Return to actual building and query the persisted crater status.
 await walk(Vector2(0,-12));await enter_observatory()
 await settle_screen()
 screen_labels("DESPEJADO","CRÁTER REGISTRADO")
 screen_geometry()
 var evolved:Dictionary=m.pilot_state.state.duplicate(true)
 var evolved_bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
 await click_offer()
 check(m.dialogue_label.text=="Observatorio · Despejado · Cráter registrado","native console sees persisted actual impact")
 check(m.pilot_state.state==evolved and FileAccess.get_file_as_bytes(path)==evolved_bytes,"query does not alter completed save")
 await exit_observatory()
 root.remove_child(m);m.free();await spawn_world()
 check(m.pilot_state.state==evolved and FileAccess.get_file_as_bytes(path)==evolved_bytes,"complete save exact reload")
 check(m.meteorite.phase=="complete" and o.read_status(m.weather,m.meteorite).contains("Cráter registrado"),"real status after reload")
 await settle_screen()
 check(not screen().is_visible_in_tree(),"reload spawn readout hidden")
 await walk(Vector2(0,m.avatar.position.z))
 await enter_observatory()
 await settle_screen()
 screen_labels("DESPEJADO","CRÁTER REGISTRADO")
 check(m.pilot_state.state==evolved and FileAccess.get_file_as_bytes(path)==evolved_bytes,"screen refreshed from real saved impact, no new persistence")
 print("PASS V52 physical screen independent ",hz," Hz ",count," checks; ",travelled," m native simulated touch; no handset FPS")
 quit(0)
