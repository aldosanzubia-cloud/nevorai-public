extends SceneTree
## Independent city-integrated V44 police station audit. Native input travel in actual main scene.
var m:Node3D
var st:Node3D
var hz:=60
var assertions:=0
var failures:=0
var travelled:=0.0
var space:PhysicsDirectSpaceState3D
var path:=""

func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and args[0] in ["30","60"]:hz=int(args[0])
 Engine.physics_ticks_per_second=hz
 call_deferred("run")

func check(ok:bool,why:String):
 assertions+=1
 if not ok:
  failures+=1
  push_error(why)

func frames(seconds:float):
 for i in range(ceili(seconds*hz)):await physics_frame

func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=72;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)

func drag(p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=72;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)

func ray(a:Vector3,b:Vector3)->Dictionary:
 return space.intersect_ray(PhysicsRayQueryParameters3D.create(st.to_global(a),st.to_global(b),1))

func is_station(hit:Dictionary)->bool:
 return not hit.is_empty() and st.is_ancestor_of(hit.collider)

func count_mesh(mesh:Mesh)->int:
 var total:=0
 for i in range(mesh.get_surface_count()):
  var arr:=mesh.surface_get_arrays(i)
  var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  var n:=idx.size() if not idx.is_empty() else verts.size()
  check(n>0 and n%3==0 and normals.size()==verts.size(),"valid nonempty mesh triangle stream + normals")
  for j in range(verts.size()):
   check(verts[j].is_finite() and normals[j].is_finite() and absf(normals[j].length()-1.)<.01,"finite position/unit normal")
  for j in range(0,n,3):
   var a:=idx[j] if not idx.is_empty() else j
   var b:=idx[j+1] if not idx.is_empty() else j+1
   var c:=idx[j+2] if not idx.is_empty() else j+2
   check(a>=0 and b>=0 and c>=0 and a<verts.size() and b<verts.size() and c<verts.size(),"triangle vertex index valid")
   if a<0 or b<0 or c<0 or a>=verts.size() or b>=verts.size() or c>=verts.size():continue
   var cross:Vector3=(verts[b]-verts[a]).cross(verts[c]-verts[a])
   check(cross.length_squared()>1e-16 and cross.dot(normals[a])<0.0,"nondegenerate clockwise outward triangle")
  total+=n/3
 return total

func geometry():
 check(st.find_children("*","Light3D",true,false).is_empty(),"no new dynamic lights")
 check(st.find_children("*","AnimatableBody3D",true,false).is_empty(),"no moving portal colliders")
 check(st.find_children("*","RigidBody3D",true,false).is_empty(),"no added dynamic physics bodies")
 var statics:=st.find_children("*","StaticBody3D",true,false)
 var colliders:=st.find_children("*","CollisionShape3D",true,false)
 check(not colliders.is_empty(),"nonempty actual static solids")
 for body:StaticBody3D in statics:
  check(body.collision_layer==1,"world collision layer")
 for sh:CollisionShape3D in colliders:
  check(not sh.disabled and is_instance_valid(sh.shape) and sh.global_position.is_finite(),"valid static collision shape")
  if sh.shape is BoxShape3D:
   var s:Vector3=sh.shape.size
   check(minf(s.x,minf(s.y,s.z))>0.0 and s.is_finite(),"positive finite box")
  elif sh.shape is ConvexPolygonShape3D:
   check(sh.shape.points.size()>=6,"solid convex ramp")
  else:
   check(false,"unexpected collision shape "+str(sh.shape))
 var mesh_total:=0
 var surfaces:=0
 var labels:=st.find_children("*","Label3D",true,false)
 for lbl:Label3D in labels:
  check(lbl.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and lbl.billboard==BaseMaterial3D.BILLBOARD_DISABLED,"attached shadowless signage")
 st.set_quality_mode(2)
 for mi:MeshInstance3D in st.find_children("*","MeshInstance3D",true,false):
  check(mi.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no new shadow casters")
  if mi.mesh==null:check(false,"empty mesh");continue
  mesh_total+=count_mesh(mi.mesh)
  surfaces+=mi.mesh.get_surface_count()
  for i in range(mi.mesh.get_surface_count()):
   var mat:Material=mi.mesh.surface_get_material(i)
   check(mat is StandardMaterial3D,"standard mobile material")
   if mat is StandardMaterial3D:
    for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture,mat.metallic_texture]:
     if tex!=null:
      check(tex.resource_path.begins_with("res://assets/scans/"),"only existing CC0 scan material "+tex.resource_path)
 check(mesh_total==3354 and mesh_total==st.triangles_near and surfaces==9 and surfaces==st.surface_count and labels.size()==5,"exact near geometry and labels equals mesh arrays")
 check(colliders.size()==98 and colliders.size()==st.collider_count,"exact actual collision shape children")
 var far_count:int=count_mesh(st.main_mesh_inst.mesh)+count_mesh(st.detail_far_mesh)
 check(far_count==2578 and far_count==st.triangles_far and mesh_total>far_count,"exact far geometry equals actual arrays and reduces geometry")
 print("STATION GEOMETRY near=",mesh_total," far=",far_count," surfaces=",surfaces," labels=",labels.size()," shapes=",colliders.size()," bodies=",statics.size())

func visual_portals():
 # A separate triangle-level check catches decorative barriers that physics
 # probes miss, including the original front trim across the open threshold.
 var segments:Array=[]
 for x:float in [-1.65,-.8,.05]:
  for y:float in [.19,.4,1.0,2.2,2.5]:
   segments.append([Vector3(x,y,4.52),Vector3(x,y,4.02)])
 for z:float in [.05,.7,1.35]:
  for y:float in [.19,.65,1.5,2.5]:
   segments.append([Vector3(1.44,y,z),Vector3(1.94,y,z)])
 var blocked:Array=[]
 for mi:MeshInstance3D in st.find_children("*","MeshInstance3D",true,false):
  for i in range(mi.mesh.get_surface_count()):
   var arr:Array=mi.mesh.surface_get_arrays(i)
   var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
   var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var n:=idx.size() if not idx.is_empty() else v.size()
   for j in range(0,n,3):
    var a:Vector3=st.to_local(mi.to_global(v[idx[j] if not idx.is_empty() else j]))
    var b:Vector3=st.to_local(mi.to_global(v[idx[j+1] if not idx.is_empty() else j+1]))
    var c:Vector3=st.to_local(mi.to_global(v[idx[j+2] if not idx.is_empty() else j+2]))
    for k in range(segments.size()):
     var seg:Array=segments[k]
     if Geometry3D.segment_intersects_triangle(seg[0],seg[1],a,b,c)!=null or Geometry3D.segment_intersects_triangle(seg[1],seg[0],a,b,c)!=null:
      if not k in blocked:blocked.append(k)
 for i in range(segments.size()):
  check(not i in blocked,"decorative mesh does not block actual open aperture "+str(segments[i]))
 print("VISUAL APERTURES ",segments.size()," rays, ",blocked.size()," blocked")

func portal_and_markers():
 # Open front and corridor; visibly solid side wall in no-bay core.
 for y in [.35,.8,1.5,2.45]:
  check(ray(Vector3(-.8,y,4.65),Vector3(-.8,y,3.9)).is_empty(),"main opening clear")
 for y in [.35,1.2,2.45]:
  check(ray(Vector3(1.45,y,.7),Vector3(2.1,y,.7)).is_empty(),"office opening clear")
  if not st.enable_parking_bay:
   check(is_station(ray(Vector3(6.4,y,.7),Vector3(5.7,y,.7))),"unused side aperture is a solid wall")
 check(is_station(ray(Vector3(-6.95,1.4,-2.5),Vector3(-6.1,1.4,-2.5))),"glass window physically solid")
 check(is_station(ray(Vector3(-5.1,1.4,4.7),Vector3(-5.1,1.4,4.0))),"front window physically solid")
 check(is_station(ray(Vector3(-3.0,2.0,0),Vector3(-3.0,4.5,0))),"skylight physically solid")
 var markers:Array=[]
 markers.append_array(st.get_service_points().values())
 markers.append_array(st.get_patrol_points())
 check(markers.size()>=13,"service and patrol markers available")
 var capsule:=CapsuleShape3D.new();capsule.radius=.23;capsule.height=1.65
 for marker:Marker3D in markers:
  var p:=marker.global_position
  var q:=PhysicsShapeQueryParameters3D.new();q.shape=capsule
  q.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.85);q.collision_mask=1
  var hit:Array=space.intersect_shape(q,8)
  check(hit.is_empty(),"marker capsule clearance "+str(marker.name)+" hits "+str(hit.map(func(h):return h.collider.name)))
  var down:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.25,p-Vector3.UP*.30,1))
  check(not down.is_empty() and absf(down.position.y-p.y)<.20,"marker supported by floor or terrain "+str(marker.name))
 if not st.enable_parking_bay:check(st.get_parking_bays().is_empty(),"no markers for omitted bay")
 for p in [Vector3(-.8,.16,1.1),Vector3(-3.65,.16,-.78),Vector3(3.2,.16,.7)]:
  check(st.inside_building(st.to_global(p)) and st.covered(st.to_global(p)),"actual interior volume")
  check(not st.covered(st.to_global(p+Vector3.UP*5.0)),"no invisible shelter on roof")
 for p in [Vector3(-.8,.0,7.8),Vector3(6.5,.16,.7),Vector3(-7,.16,0)]:
  check(not st.inside_building(st.to_global(p)),"exterior excluded from interior")
 check(st.covered(st.to_global(Vector3(-.8,.16,4.9))),"actual portico sheltered")

func lod_check():
 var dummy:=Node3D.new()
 var camera_dummy:=Camera3D.new()
 root.add_child(dummy);root.add_child(camera_dummy)
 camera_dummy.current=false
 dummy.global_position=st.to_global(Vector3(37.,1,0))
 camera_dummy.global_position=st.to_global(Vector3(7.,1,0))
 st.set_quality_mode(0)
 st.set_observer(dummy,camera_dummy)
 check(not st.lod_far_active,"near camera preserves detail even with far actor")
 camera_dummy.global_position=st.to_global(Vector3(40.,1,0))
 await frames(.3)
 check(st.lod_far_active and st.detail_mesh_inst.mesh==st.detail_far_mesh,"far actor and camera select actual far mesh")
 camera_dummy.global_position=st.to_global(Vector3(24.,1,0))
 await frames(.3)
 check(st.lod_far_active,"hysteresis retains far mode within near/far band")
 camera_dummy.global_position=st.to_global(Vector3(22.,1,0))
 await frames(.3)
 check(not st.lod_far_active,"leave threshold returns to near")
 camera_dummy.global_position=st.to_global(Vector3(40.,1,0))
 st.set_quality_mode(2)
 check(not st.lod_far_active,"Alto preserves near at any distance")
 st.set_observer(m.avatar,m.camera)
 dummy.queue_free();camera_dummy.queue_free()
 st.set_quality_mode(1)
 await frames(.25)

func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 touch(p,true)
 check(m.move_id==72,"real native HUD touch joystick activated")
 var prev:=Vector2.ZERO
 var last:Vector3=m.avatar.global_position
 var got:=false
 for i in range(20*hz):
  var l:=st.to_local(m.avatar.global_position)
  var diff:=Vector2(target.x-l.x,target.y-l.z)
  if diff.length()<.10:
   got=true;break
  var d:Vector3=st.global_transform.basis*Vector3(diff.x,0,diff.y).normalized()
  d=d.rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var dist:=diff.length()
  var r:Vector2=Vector2(d.x,d.z)*clampf(10.+dist*45.,12.,70.)*h.scale_ui
  drag(p+r,r-prev);prev=r
  await physics_frame
  var step:=last.distance_to(m.avatar.global_position)
  check(step<.31 and m.recovery_count==0,"continuous true touch motion")
  travelled+=step;last=m.avatar.global_position
 touch(p+prev,false)
 await frames(.35)
 var end:=st.to_local(m.avatar.global_position)
 check(got and m.avatar.is_on_floor() and Vector2(end.x,end.z).distance_to(target)<.30,"grounded touch destination "+str(target)+" actual "+str(end))
 print("REACHED local ",end)

func look_probe():
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.75,.43)
 var baseline_yaw:float=m.yaw
 var t:=InputEventScreenTouch.new();t.index=73;t.position=p;t.pressed=true
 m.get_viewport().push_input(t,true)
 check(m.look_id==73,"actual right touch starts camera gesture")
 var d:=InputEventScreenDrag.new();d.index=73;d.position=p+Vector2(60.,-8.)*h.scale_ui;d.relative=d.position-p
 m.get_viewport().push_input(d,true)
 t.position=d.position;t.pressed=false
 m.get_viewport().push_input(t,true)
 await frames(.4)
 check(absf(m.yaw-baseline_yaw)>.10 and m.look_id==-1,"actual right drag rotates camera and releases")
 var sphere:=SphereShape3D.new();sphere.radius=.075
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,m.camera.global_position);q.collision_mask=1
 check(space.intersect_shape(q,8).is_empty(),"camera remains outside solid world after real touch turn")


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
func old_detail_prefix(mesh:Mesh,surface:int,vertex_count:int)->Array:
 var arr:Array=mesh.surface_get_arrays(surface)
 for i in range(arr.size()):
  if arr[i]!=null:arr[i]=arr[i].slice(0,vertex_count*4 if i==Mesh.ARRAY_TANGENT else vertex_count)
 return arr
func ground_and_context():
 check(m.expansion.east_pocket_enabled and m.expansion.ground_faces==15844,"V43 exact physical area remains")
 for n:String in TERRAIN:
  var b:StaticBody3D=m.expansion.get_node(n)
  check(b.position==Vector3.ZERO and b.collision_layer==1 and b.collision_mask==2,"original static ground transform")
  check(fp(b.get_child(0).shape.get_faces())==TERRAIN[n],"exact six original collider mesh hashes "+n)
 var samples:=PackedFloat64Array()
 for x in range(-48,49):
  for z in range(-42,111):samples.append(m.expansion.ground_height(x*.5,z*.5))
 check(fp(samples)=="ed4ee5b0314f90912e268ca85540335f4f16f0b30088896c06f5b860f365e03e","14,841 legacy ground height samples exact")
 var crater:Dictionary=m.expansion.prepare_meteorite()
 check(not crater.is_empty() and fp(crater.replacement.get_faces())=="4f448bdc782e502b0686d57fe79f9bb54a0cbab0b4f7deb081037b153bcb6099","old crater replacement exact")
 var ctx:Node3D=m.world.get_node("OriginalWorldContext")
 var context_count:=0
 for mi:MeshInstance3D in ctx.find_children("*","MeshInstance3D",true,false):
  context_count+=1
  var context_fp:String=mesh_fp(mi.mesh)
  if str(mi.name)=="Context_earth_1_0":
   var audit:Dictionary=load(get_script().resource_path.get_base_dir().path_join("helpers/v72_earth_legacy_audit.gd")).inspect(mi.mesh)
   check(audit.ok,"V72 earth exact new full hash, channel mapping and old full reconstruction")
   if not audit.ok:return
   context_fp=fp(audit.legacy)
  check(CONTEXT.has(str(mi.name)) and context_fp==CONTEXT[str(mi.name)],"original context geometry exact "+str(mi.name))
 check(context_count==CONTEXT.size(),"all 15 actual context batches retained")
 var h:Node3D=m.world.get_node("AuroraBoundaryLandscape")
 check(h.triangles==2316 and h.get_child_count()==4,"V43 horizon retained")
 st.set_quality_mode(2)
 check(mesh_fp(st.main_mesh_inst.mesh)=="d3e06078a3fa4d88132d7235f1e197a64ccaf9f334e64639e660090f2b10374b","unchanged station core mesh")
 check(fp([old_detail_prefix(st.detail_near_mesh,0,1728),old_detail_prefix(st.detail_near_mesh,1,360)])=="b0562ebdf794583087cfa555c1033430159b886679aef68000f94d8671a20262","all original near detail arrays byte exact before appended crown")
 check(fp(old_detail_prefix(st.detail_far_mesh,0,72))=="8ff2175748082bcf17d7bac056d1dd57c300589df5d15594889c6eaec5c91571" and fp(old_detail_prefix(st.detail_far_mesh,1,36))=="cddf1bbc63dd565644df77f8e02fc18de39fc5f926a28c98b80ac04ebb7872ff","all original far detail arrays byte exact before appended crown")
 var cols:Array=[]
 for col:CollisionShape3D in st.find_children("*","CollisionShape3D",true,false):
  var info:Array=[col.position,col.rotation,col.scale,col.shape.get_class()]
  if col.shape is BoxShape3D:info.append(col.shape.size)
  elif col.shape is ConvexPolygonShape3D:info.append(col.shape.points)
  cols.append(info)
 check(cols.size()==98 and fp(cols)=="fdf473723af062032eef5dc4ab0d05c1fa3c64f17790d1f2466f40ea45b90e38","all original station shapes local byte exact")
func foundation_geometry():
 var f:Node3D=m.police_foundation
 check(is_instance_valid(f) and f.station==st,"station belongs to physical foundation")
 var vertices:=0
 var surfaces:=0
 for n in f.get_children():
  if n is MeshInstance3D:
   vertices+=count_mesh(n.mesh)
   surfaces+=n.mesh.get_surface_count()
   check(n.cast_shadow==0,"foundation adds no dynamic shadow")
 check(vertices==312 and surfaces==2,"actual foundation has 312 triangles, two surfaces")
 var shapes:=0
 for n in f.get_children():
  if n is StaticBody3D:
   for c in n.get_children():
    if c is CollisionShape3D:shapes+=1
 check(shapes==9,"foundation has exactly nine shapes")
 check(f.connector_body.get_child(0).shape.get_faces()==f.connector_faces,"access collider uses visual triangle source")
 var mesh:Mesh=f.get_node("AccessPaving").mesh
 check(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==f.connector_faces,"actual connector render mesh matches collision positions byte-for-byte")
 var max_step:=0.0
 var capsule:=CapsuleShape3D.new();capsule.radius=.23;capsule.height=1.65
 for x in [-2.2,-1.6,-.8,0.,.6]:
  var last_y:=INF
  for j in range(111):
   var z:=lerpf(4.9,10.5,float(j)/110.)
   var hit:=ray(Vector3(x,.9,z),Vector3(x,-1.7,z))
   check(not hit.is_empty(),"dense access support "+str(Vector2(x,z)))
   if hit.is_empty():continue
   var y:float=st.to_local(hit.position).y
   if is_finite(last_y):max_step=maxf(max_step,absf(y-last_y))
   last_y=y
   var q:=PhysicsShapeQueryParameters3D.new();q.shape=capsule;q.collision_mask=1
   q.transform=Transform3D(Basis.IDENTITY,hit.position+Vector3.UP*.87)
   check(space.intersect_shape(q,8).is_empty(),"dense access capsule clearance "+str(Vector2(x,z)))
 check(max_step<.04,"continuous actual collision ramp max adjacent step "+str(max_step))
 print("FOUNDATION actual ",vertices," triangles ",surfaces," surfaces ",shapes," shapes max adjacent step=",max_step," (5 paths, 555 ray/capsule samples)")
 # Independently verify outer physical V43 boundaries remain fixed.
 for v in [Vector3(44,1.,48),Vector3(43,1.,55),Vector3(43,1.,30),Vector3(24,1.,28)]:
  var dir:=Vector3.RIGHT if v.x==44 or v.x==24 else Vector3.BACK
  var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(v-dir*.3,v+dir*.3,1))
  check(not hit.is_empty() and str(hit.collider.name).begins_with("DistrictBoundary"),"unchanged boundary plane "+str(v))

func wp(x:float,z:float)->Vector2:
 var p:Vector3=st.to_local(Vector3(x,0,z))
 return Vector2(p.x,p.z)
func rain_at_visit(expected:bool):
 m.weather.apply_phase(38)
 # update uses real player position; hold the weather at storm level
 m.weather._process(.0)
 check(m.covered_civic_space(m.avatar.global_position)==expected,"main shelter contract")
 check(m.audio.inside_any_shelter(m.avatar.global_position)==expected,"audio physical shelter classification")
 check(m.weather._inside_market==expected,"weather emitter shelter classification")
 check(m.weather._rain.emitting!=expected,"actual rain emission toggled by shelter")
 m.weather.apply_phase(0)
 m.weather._process(.0)
func load_main():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path=path
 root.add_child(m)
 await frames(.7)
 m.weather.set_process(false);m.weather.apply_phase(0)
 st=m.police_station
 space=m.avatar.get_world_3d().direct_space_state
func run():
 path="user://v44-police-city-independent-%d.save"%Time.get_ticks_usec()
 await load_main()
 check(is_instance_valid(st) and m.expansion.east_pocket_enabled,"actual main station integrated only into new region")
 if not is_instance_valid(st):quit(1);return
 check(st.global_position.x>24.0 and st.global_position.x<44.0 and st.global_position.z>30.0 and st.global_position.z<55.0,"station is within the new district")
 check(st.global_transform.basis.z.x<-.999 and absf(st.global_transform.basis.z.z)<.001,"station faces west toward old district")
 print("SITE ",st.global_transform)
 ground_and_context()
 foundation_geometry()
 geometry()
 visual_portals()
 portal_and_markers()
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(saved,m.pilot_state.validate_snapshot),"synthetic initial save committed")
 var bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 await load_main()
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==bytes,"old save reload exact before visit")
 # Walk from the actual main spawn along the old southern promenade, then
 # across the V43 seam to the new physical station frontage.
 m.quality.set_mode(0,false)
 await frames(.5)
 check(st.quality_mode==0 and st.lod_far_active and st.detail_mesh_inst.mesh==st.detail_far_mesh,"Ahorro actual main distant station selects far mesh")
 m.quality.set_mode(2,false)
 await frames(.5)
 check(st.quality_mode==2 and not st.lod_far_active,"Alto actual main distant station restores near mesh")
 m.quality.set_mode(1,false)
 await walk(wp(0, m.avatar.global_position.z))
 await walk(wp(0,43.5))
 await walk(wp(25,43.5))
 await walk(wp(25,st.global_position.z-.8))
 rain_at_visit(false)
 await walk(Vector2(-.8,7.8))
 check(not m.inside_police_station(),"outside station at approach")
 await walk(Vector2(-.8,5.6))
 check(m.covered_civic_space(m.avatar.global_position),"new entry porch is sheltered")
 await walk(Vector2(-.8,1.2))
 m.quality.set_mode(0,false)
 await frames(.35)
 check(st.quality_mode==0 and not st.lod_far_active and st.detail_mesh_inst.mesh==st.detail_near_mesh,"actual nearby station retains detail in Ahorro")
 m.quality.set_mode(1,false)
 check(m.inside_police_station() and m.inside_interior(),"actual main recognizes station interior")
 rain_at_visit(true)
 check(m.region_name().contains("Comisaría"),"main region text identifies station")
 await frames(.5)
 check(absf(m.camera_rig.smoothed_spring_length-2.85)<.06,"lobby indoor camera smoothly shortens")
 for pt:Vector2 in [Vector2(-3.7,1.2),Vector2(-3.65,-.78),Vector2(-.8,-.78),Vector2(-.8,.7),Vector2(3.2,.7),Vector2(3.2,-1.45)]:
  await walk(pt)
 check(m.police_compact_room() and m.region_name().contains("Oficina"),"actual office compact camera region")
 await frames(.5)
 check(absf(m.camera_rig.smoothed_spring_length-1.55)<.06,"office compact camera target")
 await look_probe()
 for pt:Vector2 in [Vector2(3.2,.7),Vector2(-.8,.7),Vector2(-.8,7.8)]:
  await walk(pt)
 check(not m.inside_police_station(),"actual main entry and exit")
 # Walk a clear southern detour around the building to each east boundary,
 # then cross new seam back to the old city.
 await walk(wp(25,49))
 await walk(wp(43.4,49))
 await walk(wp(43.4,53.9))
 await walk(wp(26.0,53.9))
 await walk(wp(26.0,48))
 await walk(wp(0,48))
 check(m.recovery_count==0 and m.avatar.is_on_floor(),"continuous return to original city without recovery")
 var after:Dictionary=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.validate_snapshot(after),"natural autonomous evolved save valid")
 for key:Variant in saved:
  if key not in ["local_market_stock","residents"]:
   check(after.get(key)==saved[key],"unchanged legacy save field "+str(key))
 check(after.keys().size()==saved.keys().size(),"save schema keys retained")
 var resident:Dictionary=after.residents["0-0:street:0"]
 check(resident.goal=="rest" and resident.funds==27 and resident.supply==52 and resident.revision==2 and not resident.met,"legitimate Sair autonomous activity")
 check(is_equal_approx(after.local_market_stock,80.-.01625),"legitimate Sair-only stock change")
 var evolved_bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
 check(evolved_bytes.size()>0,"naturally evolved save persisted")
 root.remove_child(m);m.free()
 await load_main()
 check(m.pilot_state.state==after and FileAccess.get_file_as_bytes(path)==evolved_bytes,"evolved save byte exact on reload")
 print("PASS" if failures==0 else "FAIL"," V44 independent city police ",hz," Hz ",assertions," checks / ",failures," failures; ",travelled," meters actual main touch; integrated=true; no handset FPS")
 quit(1 if failures else 0)
