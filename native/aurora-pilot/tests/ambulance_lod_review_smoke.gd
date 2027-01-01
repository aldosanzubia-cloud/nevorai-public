extends SceneTree
## Independent presentation-only LOD review of real native scene. Baseline
## fingerprint generated against unmodified V39, not the candidate.
const EXPECTED_NEAR:Dictionary={
 "AmbulanceBeacon0": "fd4f88d22885409a744af525a27875f2eef57024a37cf5dd313840b311acd914",
 "AmbulanceBeacon1": "c74f83fe33981a94a6f492cd3a3adbf167033711f4888caa405495ce68e17b28",
 "AmbulanceGlass": "f0649733290ee083aaf56921bbab163b0f1cfaf8c95dbaf58e571d397073fa3b",
 "AmbulancePaint": "06f79efd11cdc4b814728411a1000e0b4d7c8212b00b3210c92ff6f9e90d507a",
 "AmbulanceTrim": "c1a55fd4bd143a63ff39d99d42407e4744f41ab8b2492a5aba01398c2ba2fd36",
 "Wheel0": "9484b0c671fb91950c29ae6809b1be06608452d68eed034135b026c2701ccbf9",
 "Wheel1": "131f34f38732b44dd4cb6ca7fbb33a70ef0b296ee36c570f68a055ea2b75210f",
 "Wheel2": "ebdaa7b7ffce072b53a5f59e2c16dab6e8225e790ea7ce7a306efef82648c947",
 "Wheel3": "9cd8d0e71622a31f47cfc90e9b3a2f013d8b74003fa05e5e90e56d029b635457"
}
var checks:=0
var failures:=0
var m
var van
var art
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and args[0] in ["30","60"]:Engine.physics_ticks_per_second=int(args[0])
 call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:
  failures+=1
  push_error(label)
func fingerprint(mi:MeshInstance3D)->String:
 var h:=HashingContext.new()
 h.start(HashingContext.HASH_SHA256)
 h.update(var_to_bytes(mi.position))
 h.update(var_to_bytes(mi.cast_shadow))
 for i in range(mi.mesh.get_surface_count()):
  h.update(var_to_bytes(mi.mesh.surface_get_arrays(i)))
  var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
  h.update(var_to_bytes([mat.albedo_color,mat.vertex_color_use_as_albedo,mat.roughness,mat.metallic,mat.metallic_specular,mat.transparency,mat.emission_enabled,mat.emission,mat.albedo_texture==null,mat.normal_texture==null]))
 return h.finish().hex_encode()
func fingerprints()->Dictionary:
 var out:Dictionary={}
 for node in art.get_children():
  if node is MeshInstance3D:out[node.name]=fingerprint(node)
 return out
func triangles(mi:MeshInstance3D)->int:
 var n:=0
 for i in range(mi.mesh.get_surface_count()):
  var a:=mi.mesh.surface_get_arrays(i)
  n+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
 return n
func frame_wait(n:int):
 for i in range(n):await physics_frame
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v40-independent-lod-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 await frame_wait(20)
 van=m.emergency.ambulance;art=van.art
 m.quality.set_mode(2,false)
 await frame_wait(3)
 check(fingerprints()==EXPECTED_NEAR,"exact nine V39 part mesh/material/position hashes")
 check(van.model_triangles==1110 and van.model_surfaces==9,"unchanged public near contract")
 var near_mesh:Mesh=art.wheels[0].mesh
 var mounts:Array=[]
 for wheel in art.wheels:mounts.append(wheel.position)
 var initial_shape:Shape3D=van.get_child(0).shape
 var initial_pose:Transform3D=van.global_transform
 var initial_audio:AudioStream=art.siren.stream
 var state:Dictionary=m.pilot_state.state.duplicate(true)
 var save_bytes:PackedByteArray=FileAccess.get_file_as_bytes(m.local_save_test_path) if FileAccess.file_exists(m.local_save_test_path) else PackedByteArray()
 # Exact synthetic observers test both sides of both hysteresis bands.
 var center:Vector3=art.global_position
 var distant:Vector3=center+Vector3(0,0,24)
 for band in [[0,13.0,10.5],[1,18.0,15.0]]:
  var mode:int=band[0]
  var enter:float=band[1]
  var leave:float=band[2]
  art.update_lod(center,center,mode)
  check(not art.far_active,"near start")
  art.update_lod(center+Vector3(enter-.1,0,0),distant,mode)
  check(not art.far_active,"below enter threshold retains near")
  art.update_lod(center+Vector3(enter+.1,0,0),distant,mode)
  check(art.far_active,"enter far")
  var fp_far:=fingerprints()
  for key in EXPECTED_NEAR:
   if not key.begins_with("Wheel"):check(fp_far[key]==EXPECTED_NEAR[key],"exact unchanged non-wheel geometry "+key)
  var count:=0
  for node in art.get_children():
   if node is MeshInstance3D:count+=triangles(node)
  check(count==838 and art.selected_triangles==838 and art.far_triangles==838,"measured far triangles 838")
  check(art.get_child_count()==10,"no extra draw instance or sound")
  for wheel in art.wheels:
   check(wheel.mesh==art.far_wheel_mesh and wheel.mesh!=near_mesh,"one shared far mesh")
   check(triangles(wheel)==112 and wheel.mesh.get_surface_count()==1,"112 tris and one surface / distant wheel")
   var verts:PackedVector3Array=wheel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
   var normals:PackedVector3Array=wheel.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
   var colors:PackedColorArray=wheel.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
   var bounds:AABB=wheel.mesh.get_aabb()
   var max_radius:=0.0
   for i in range(verts.size()):
    var v:Vector3=verts[i]
    max_radius=maxf(max_radius,Vector2(v.y,v.z).length())
    check(v.is_finite() and normals[i].is_finite() and absf(normals[i].length()-1)<.001 and colors[i].a==1.0,"finite far triangle stream")
   for i in range(0,verts.size(),3):
    var n:Vector3=(verts[i+1]-verts[i]).cross(verts[i+2]-verts[i])
    check(n.length_squared()>1e-10 and n.normalized().dot(normals[i])<-.98,"outward winding")
   check(absf(max_radius-.225)<.00001 and absf(bounds.size.y-.45)<.00001 and absf(bounds.size.z-.45)<.00001,"v39 outer tire radius and cardinal silhouette")
   var mat:StandardMaterial3D=wheel.mesh.surface_get_material(0)
   check(mat==near_mesh.surface_get_material(0) and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_texture==null,"identical shared opaque wheel material")
  for i in range(100):
   var d:=lerpf(leave+.1,enter-.1,float(i%7)/6.0)
   art.update_lod(center+Vector3(d,0,0),distant,mode)
   check(art.far_active,"hysteresis retains far across band")
  # Camera closer than avatar MUST preserve detail, even if camera is
  # closer in 3D height only.
  art.update_lod(distant,center+Vector3(0,leave-.1,0),mode)
  check(not art.far_active,"camera near exits far")
  for i in range(100):
   var d:=lerpf(leave+.1,enter-.1,float(i%7)/6.0)
   art.update_lod(distant,center+Vector3(0,d,0),mode)
   check(not art.far_active,"near remains near across band")
  art.update_lod(distant,distant,mode)
  check(art.far_active,"both far")
  art.set_motion(1.8,.1)
  var angle:float=art.wheel_angle
  for i in range(4):
   check(absf(angle_difference(art.wheels[i].rotation.x,angle))<.0001 and art.wheels[i].position==mounts[i],"continuous local wheel motion and original mount")
  art.update_lod(center,distant,mode)
  for i in range(4):
   check(art.wheels[i].mesh==near_mesh and absf(angle_difference(art.wheels[i].rotation.x,angle))<.0001,"near reinstates original mesh without wheel-angle reset")
  check(fingerprints()==EXPECTED_NEAR,"round-trip exact V39 near hashes")
 art.update_lod(distant,distant,0)
 art.update_lod(center+Vector3(16,0,0),distant,1)
 check(not art.far_active,"switch Ahorro to Equilibrado re-evaluates entry threshold")
 art.update_lod(distant,distant,1)
 art.update_lod(distant,distant,2)
 check(not art.far_active,"Alto retains full detail")
 art.update_lod(distant,distant,0)
 art.update_lod(Vector3(NAN,0,0),distant,0)
 check(not art.far_active,"invalid observer fails safely to near")
 art.update_lod(distant,distant,0)
 art.update_lod(distant,distant,-1)
 check(not art.far_active,"invalid quality fails safely to near")
 check(van.get_child(0).shape==initial_shape and initial_shape.size==Vector3(1.22,1.6,2.64) and van.collision_layer==4 and van.collision_mask==7 and van.global_transform==initial_pose,"same original collision and idle pose")
 check(art.siren.stream==initial_audio and art.siren.max_distance==19.0 and not art.siren_active,"same idle siren")
 check(m.pilot_state.state==state and (not FileAccess.file_exists(m.local_save_test_path) or FileAccess.get_file_as_bytes(m.local_save_test_path)==save_bytes),"LOD operations did not alter saved state")
 # Real main scene: move player to actual valid ground, no manual LOD call.
 m.quality.set_mode(0,false)
 await place(Vector2(0,4))
 check(art.far_active and art.selected_triangles==838,"actual scene automatically selects far when player and camera distant")
 m.quality.set_mode(2,false)
 await frame_wait(3)
 check(not art.far_active and art.selected_triangles==1110,"actual quality change restores detail")
 m.quality.set_mode(1,false)
 await frame_wait(3)
 check(art.far_active,"actual scene selects balanced far")
 await place(Vector2(0,35))
 check(not art.far_active and fingerprints()==EXPECTED_NEAR,"actual scene walking proximity restores original geometry")
 # Force a distant response and real obstacle while the low-detail
 # mesh is selected. No dispatch code is called for selecting LOD.
 await place(Vector2(2.7,31.5))
 var block:=StaticBody3D.new()
 block.collision_layer=1;block.collision_mask=0
 var blocker:=CollisionShape3D.new()
 var blocker_box:=BoxShape3D.new()
 blocker_box.size=Vector3(1.1,1.8,.16)
 blocker.shape=blocker_box;block.add_child(blocker)
 block.position=Vector3(-1.8,m.expansion.ground_height(-1.8,34.5)+.9,34.5)
 m.world.add_child(block)
 await frame_wait(2)
 check(m.emergency.dispatch().contains("recibida"),"accepted actual medic dispatch")
 m.quality.set_mode(0,false)
 m.avatar.velocity=Vector3.ZERO
 m.avatar.global_position=Vector3(0,m.expansion.ground_height(0,4)+.12,4)
 var far_motion:=0
 var blocked:=false
 var prev_van:Vector3=van.global_position
 var prev_angle:float=art.wheel_angle
 for i in range(Engine.physics_ticks_per_second*5):
  await physics_frame
  var delta:Vector3=van.global_position-prev_van
  var step:float=Vector3(delta.x,0,delta.z).dot(-van.global_transform.basis.z)
  if art.far_active and absf(step)>.001:
   far_motion+=1
   check(absf(angle_difference(prev_angle-step/.225,art.wheel_angle))<.002,"actual moving distant wheels rotate with travel")
   if far_motion>1:check(art.siren_active,"moving distant ambulance still signals siren")
  if art.far_active and van.blocked_time>.4:
   blocked=true
   check(not art.siren_active and absf(step)<.0001 and van.position.z>35.82,"distant real obstacle stops motion and siren")
  prev_van=van.global_position;prev_angle=art.wheel_angle
  if blocked:break
 check(far_motion>5 and blocked,"far LOD actually tested in moving and obstructed states")
 block.queue_free()
 var reached:=false
 for i in range(Engine.physics_ticks_per_second*6):
  await physics_frame
  if van.phase=="waiting":
   reached=true;break
 await frame_wait(3)
 check(reached and art.far_active and not art.siren_active and van.horizontal().distance_to(van.CLINIC)<.002,"distant van resumes and reaches original stop")
 check(m.emergency.cancel().contains("cancelado"),"cancel accepted")
 var returned:=false
 for i in range(Engine.physics_ticks_per_second*10):
  await physics_frame
  if van.phase=="idle":
   returned=true;break
 check(returned and van.horizontal().distance_to(van.HOME)<.002 and not art.siren_active,"distant van returns to unchanged home")
 print("PASS independent ambulance LOD review: ",Engine.physics_ticks_per_second," Hz, ",checks," assertions, ",failures," failures; 1110 -> 838 exact visible triangles, no handset FPS")
 quit(1 if failures else 0)
func place(p:Vector2):
 m.avatar.velocity=Vector3.ZERO
 m.avatar.global_position=Vector3(p.x,m.expansion.ground_height(p.x,p.y)+.12,p.y)
 await frame_wait(30)
 check(m.avatar.is_on_floor(),"fixture valid grounded player")
