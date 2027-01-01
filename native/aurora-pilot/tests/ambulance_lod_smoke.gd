extends SceneTree
## V40 shared wheel LOD; exercises actual meshes, not just advertised budgets.
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

func verify_selection(art:Node3D,want_far:bool,label:String)->void:
 check(art.far_active==want_far,label+" state")
 check(art.selected_triangles==(838 if want_far else 1110),label+" triangle report")
 var expected_mesh:ArrayMesh=art.far_wheel_mesh if want_far else art.near_wheel_mesh
 var actual:=0
 var surfaces:=0
 for child in art.get_children():
  if not child is MeshInstance3D:continue
  for surface in range(child.mesh.get_surface_count()):
   var a:Array=child.mesh.surface_get_arrays(surface)
   actual+=int((a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3)
   surfaces+=1
 check(actual==art.selected_triangles and surfaces==9,label+" observed triangle/surface budgets")
 for wheel in art.wheels:
  check(wheel.mesh==expected_mesh,label+" same cached wheel mesh")
  check(absf(angle_difference(wheel.rotation.x,art.wheel_angle))<.0001,label+" preserves synchronized rotation")

func select_at(art:Node3D,d_player:float,d_view:float,mode:int,want_far:bool,label:String)->void:
 var orig:=art.global_position
 art.update_lod(orig+Vector3(d_player,0,0),orig+Vector3(0,d_view,0),mode)
 verify_selection(art,want_far,label)

func run()->void:
 var art:=preload("res://scripts/aurora_ambulance_art.gd").new()
 root.add_child(art)
 art.position=Vector3(3,2,1)
 await process_frame
 check(art.triangle_count==1110 and art.far_triangles==838 and art.surface_count==9,"exact original near and simplified far total")
 check(art.get_child_count()==9,"no extra visible nodes or draw calls")
 check(art.near_wheel_mesh!=art.far_wheel_mesh,"distinct cached mesh resources")
 check(art.near_wheel_mesh.surface_get_material(0)==art.far_wheel_mesh.surface_get_material(0),"material resource reused")
 var near_arrays:=art.near_wheel_mesh.surface_get_arrays(0)
 var far_arrays:=art.far_wheel_mesh.surface_get_arrays(0)
 check(near_arrays[Mesh.ARRAY_VERTEX].size()==540 and far_arrays[Mesh.ARRAY_VERTEX].size()==336,"180 to 112 triangles per wheel")
 var vertices:PackedVector3Array=far_arrays[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=far_arrays[Mesh.ARRAY_NORMAL]
 var colors:PackedColorArray=far_arrays[Mesh.ARRAY_COLOR]
 var low:=Vector3(INF,INF,INF)
 var high:=Vector3(-INF,-INF,-INF)
 for i in range(vertices.size()):
  var v:=vertices[i]
  low=low.min(v);high=high.max(v)
  check(v.is_finite() and colors[i].a==1.0 and normals[i].is_finite(),"finite opaque far vertex data")
  check(absf(normals[i].length()-1.0)<.001,"unit normals")
  check(Vector2(v.y,v.z).length()<=art.WHEEL_RADIUS+.00001,"far tyre retains bounded rolling radius")
 for i in range(0,vertices.size(),3):
  var n:Vector3=(vertices[i+1]-vertices[i]).cross(vertices[i+2]-vertices[i])
  check(n.length_squared()>1e-10 and n.normalized().dot(normals[i])<-.98,"nondegenerate clockwise triangle")
 check(is_equal_approx(low.y,-art.WHEEL_RADIUS) and is_equal_approx(high.y,art.WHEEL_RADIUS) and is_equal_approx(low.z,-art.WHEEL_RADIUS) and is_equal_approx(high.z,art.WHEEL_RADIUS),"far radial silhouette retains cardinal extents")
 var body_meshes:Array[Mesh]=[]
 for child in art.get_children():
  if not child in art.wheels:body_meshes.append(child.mesh)
 var offsets:Array[Vector3]=[]
 for wheel in art.wheels:offsets.append(wheel.position)
 select_at(art,50,50,2,false,"alto always exact near")
 select_at(art,12.99,50,0,false,"ahorro before entry")
 select_at(art,13.0,50,0,true,"ahorro entry inclusive")
 for i in range(12):
  select_at(art,12.99 if i%2==0 else 13.01,50,0,true,"ahorro entry boundary hysteresis")
 select_at(art,10.51,50,0,true,"ahorro above exit")
 select_at(art,50,10.5,0,false,"camera overrides player at ahorro exit")
 select_at(art,50,12.99,0,false,"enter boundary from camera")
 select_at(art,50,13.0,0,true,"camera entry")
 select_at(art,16,50,1,false,"quality change computes new entry")
 select_at(art,18,50,1,true,"equilibrado inclusive entry")
 select_at(art,15.01,50,1,true,"equilibrado above exit")
 select_at(art,15,50,1,false,"equilibrado inclusive exit")
 select_at(art,50,18,1,true,"equilibrado camera entry")
 art.set_emergency_active(true)
 art.set_motion(2.6,.3)
 verify_selection(art,true,"wheel motion at far")
 var angle:float=art.wheel_angle
 var beacon_phase:float=art.beacon_phase
 select_at(art,50,50,2,false,"alto restores near")
 check(is_equal_approx(art.wheel_angle,angle) and is_equal_approx(art.beacon_phase,beacon_phase) and art.active,"LOD does not affect rotation or warning phase")
 art.set_motion(-1.8,.2)
 select_at(art,50,50,0,true,"ahorro far again at reverse motion")
 check(absf(angle_difference(art.wheel_angle,angle+1.8*.2/art.WHEEL_RADIUS))<.0001,"reverse rotation unchanged")
 art.update_lod(Vector3(INF,0,0),Vector3(200,0,0),0)
 verify_selection(art,false,"invalid observation falls back to near")
 art.update_lod(Vector3(200,0,0),Vector3(200,0,0),0)
 verify_selection(art,true,"valid observations recover")
 select_at(art,50,50,-1,false,"invalid preset falls back to near")
 var index:=0
 for child in art.get_children():
  if child in art.wheels:continue
  check(child.mesh==body_meshes[index],"all nonwheel resources retain identity")
  index+=1
 for i in range(art.wheels.size()):
  check(art.wheels[i].position==offsets[i],"all wheel mounts retain identity")
 check(art.get_child_count()==9,"no accumulating child geometry")
 print("PASS V40 ambulance LOD geometry: 1110→838 triangles (9 surfaces each); ",checks," checks / ",failures," failures; no device FPS measurement")
 quit(0 if failures==0 else 1)
