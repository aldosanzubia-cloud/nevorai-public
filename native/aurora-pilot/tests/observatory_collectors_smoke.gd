extends SceneTree
## V55 roof collectors: geometry budget, exact pair reflection, anchoring to
## the original pitch collider, and unchanged game collision and readout.
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func key(v:Vector3)->String:
 return "%d,%d,%d"%[roundi(v.x*10000),roundi(v.y*10000),roundi(v.z*10000)]
func fp(data:Variant)->String:return var_to_bytes(data).hex_encode().sha256_text()
func run():
 var m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v55_collectors_%s.json"%Time.get_ticks_usec()
 root.add_child(m)
 for i in range(60):await physics_frame
 var o:Node3D=m.observatory
 check(is_instance_valid(o) and o.enabled,"native world observatory alive")
 check(o.triangles==1168+70 and o.surfaces==3 and o.collider_count==11,"exact 70 triangles, same three surfaces and 11 shapes")
 var batch:MeshInstance3D=o.get_node("CivicInstrument")
 var arr:=batch.mesh.surface_get_arrays(0)
 var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
 var colors:PackedColorArray=arr[Mesh.ARRAY_COLOR]
 var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
 var tangent:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT]
 var old_n:=2970
 check(verts.size()==old_n+210 and normals.size()==verts.size() and colors.size()==verts.size() and uv.size()==verts.size() and tangent.size()==verts.size()*4,"only 210 appended valid vertices")
 check(batch.mesh.get_surface_count()==1 and batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one existing shadowless batch")
 var mat:StandardMaterial3D=batch.mesh.surface_get_material(0)
 check(mat!=null and mat.vertex_color_use_as_albedo and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled,"existing opaque painted metal, not an emissive feature")
 var a:Dictionary={};var b:Dictionary={}
 var ymin:=INF;var ymax:=-INF;var zmin:=INF;var zmax:=-INF
 var xmin:=INF;var xmax:=-INF
 for i in range(old_n,verts.size()):
  var p:Vector3=verts[i];var n:Vector3=normals[i]
  check(p.is_finite() and n.is_finite() and uv[i].is_finite(),"finite collector streams")
  check(p.x>=13.85 and p.x<=14.41 and p.y>=3.269 and p.y<=4.431 and absf(p.z-18.8)>=.619 and absf(p.z-18.8)<=1.721,"collector inside rooftop zone outside central ring")
  check(absf(n.length()-1.0)<.005,"unit collector normal")
  var t:=Vector3(tangent[i*4],tangent[i*4+1],tangent[i*4+2])
  check(t.is_finite() and absf(t.length()-1.0)<.01 and absf(t.dot(n))<.02,"orthogonal tangent")
  var k:=key(Vector3(p.x,p.y,absf(p.z-18.8)))
  var set_:Dictionary=a if p.z<18.8 else b
  set_[k]=true
  ymin=minf(ymin,p.y);ymax=maxf(ymax,p.y);zmin=minf(zmin,p.z);zmax=maxf(zmax,p.z);xmin=minf(xmin,p.x);xmax=maxf(xmax,p.x)
 for i in range(old_n,verts.size(),3):
  var cross:Vector3=(verts[i+1]-verts[i]).cross(verts[i+2]-verts[i])
  check(cross.length_squared()>1e-14 and cross.dot(normals[i])<0,"valid finite exterior winding")
 check(a==b,"exact symmetric pair vertex set, no orphan wing")
 check(is_equal_approx(ymax,4.43) and is_equal_approx(ymin,3.27),"measured roof art height")
 check(o.find_children("*","MeshInstance3D",true,false).size()==3,"same three draw batches")
 check(o.find_children("*","CollisionShape3D",true,false).size()==11 and o.find_children("*","Light3D",true,false).is_empty() and o.find_children("*","RigidBody3D",true,false).is_empty(),"no added physics or lights")
 var col_entries:Array=[]
 for c:CollisionShape3D in o.find_children("*","CollisionShape3D",true,false):
  var data:Variant=c.shape.size if c.shape is BoxShape3D else c.shape.get_faces()
  col_entries.append([c.transform,data,c.disabled])
 check(fp(col_entries)=="acb32080bb80b7473a6c90a259cce344adbd78ab6d9ce5fd1163dd16502df7ed","all 11 original physical shapes exact")
 # Mount bases, inner corners, and center intersect the original roof
 # pitch. These props are not added to pedestrian or interior space.
 for side in [-1.0,1.0]:
  for x_ in [13.856,14.13,14.404]:
   for z_ in [.621,1.17,1.719]:
    var q:=PhysicsRayQueryParameters3D.create(o.to_global(Vector3(x_,4.8,18.8+side*z_)),o.to_global(Vector3(x_,3.12,18.8+side*z_)),1)
    var hit:Dictionary=m.avatar.get_world_3d().direct_space_state.intersect_ray(q)
    check(not hit.is_empty() and o.is_ancestor_of(hit.collider),"real roof beneath copper mount")
    var h:float=o.to_local(hit.position).y
    check(h>=3.27 and h<=3.45,"copper mount actually intersects roof pitch")
 print("PASS V55 collectors ",checks," checks; +70 tris, 3 batches, 11 old shapes; local bounds ",Vector3(xmin,ymin,zmin)," to ",Vector3(xmax,ymax,zmax),"; no phone FPS")
 quit()
