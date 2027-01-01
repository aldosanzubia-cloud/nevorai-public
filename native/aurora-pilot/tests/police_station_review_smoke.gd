extends SceneTree
## Independent geometry/raycast/real touch regression for the audited V42 core.
## Walk the actual standalone demonstration's own native touch controls.
## Verify the main world is unchanged and remains separate from the demo.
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
 check(mesh_total==3158 and mesh_total==st.triangles_near and surfaces==9 and surfaces==st.surface_count and labels.size()==5,"exact near geometry and labels equals mesh arrays")
 check(colliders.size()==98 and colliders.size()==st.collider_count,"exact actual collision shape children")
 var far_count:int=count_mesh(st.main_mesh_inst.mesh)+count_mesh(st.detail_far_mesh)
 check(far_count==2498 and far_count==st.triangles_far and mesh_total>far_count,"exact far geometry equals actual arrays and reduces geometry")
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

func run():
 path="user://v42-police-independent-%d.save"%Time.get_ticks_usec()
 # Verify unchanged main project entry, use only a generated save and reload
 # bytes before exercising the separate demonstration scene.
 var main_scene:Node3D=load("res://main.tscn").instantiate()
 main_scene.local_save_test_path=path
 root.add_child(main_scene)
 await frames(.5)
 var main_stations:=main_scene.find_children("AuroraPoliceStation","Node3D",true,false)
 check(main_stations.size()==1 and main_stations[0]==main_scene.police_station,"one validated station installed in the V44 main world")
 var saved:Dictionary=main_scene.pilot_state.state.duplicate(true)
 var save_bytes:=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
 root.remove_child(main_scene);main_scene.free()
 m=load("res://scenes/aurora_police_demo.tscn").instantiate()
 root.add_child(m)
 await frames(.7)
 st=m.station
 check(st.global_position.is_equal_approx(Vector3.ZERO) and not is_instance_valid(main_scene),"standalone demo remains isolated at its own origin")
 space=m.avatar.get_world_3d().direct_space_state
 geometry()
 visual_portals()
 portal_and_markers()
 await lod_check()
 check(m.avatar.is_on_floor() and st.zone_name(m.avatar.global_position).contains("Exterior"),"standalone demo actual spawn grounded")
 for pt:Vector2 in [Vector2(-.8,5.6),Vector2(-.8,1.2),Vector2(-3.7,1.2),Vector2(-3.65,-.78),Vector2(-.8,-.78),Vector2(-.8,.7),Vector2(3.2,.7),Vector2(3.2,-1.45),Vector2(3.2,.7),Vector2(-.8,.7),Vector2(-.8,7.8)]:
  await walk(pt)
  if pt==Vector2(3.2,-1.45):
   check(st.inside_compact_room(m.avatar.global_position),"actual office visit")
   check(m.touch_hud.status.text.contains("Oficina"),"actual HUD office caption")
   await look_probe()
 check(m.walked_inside and m.walked_exit and not st.inside_building(m.avatar.global_position),"actual demo records entry and exit")
 check(not FileAccess.file_exists(path) or FileAccess.get_file_as_bytes(path)==save_bytes,"standalone demo does not alter main save bytes")
 root.remove_child(m);m.free()
 var reload_main:Node3D=load("res://main.tscn").instantiate()
 reload_main.local_save_test_path=path
 root.add_child(reload_main)
 await frames(.2)
 check(reload_main.pilot_state.state==saved,"synthetic original main state survives independent demo session")
 check(not FileAccess.file_exists(path) or FileAccess.get_file_as_bytes(path)==save_bytes,"exact original save bytes survive")
 print("PASS" if failures==0 else "FAIL"," V44 independent standalone police demo ",hz," Hz ",assertions," checks / ",failures," failures; ",travelled," meters real native touch; integrated=false")
 quit(1 if failures else 0)
