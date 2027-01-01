extends SceneTree
## Standalone validation: finish only, no extra collision, lighting or texture.
var checks:=0
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:
  fails+=1
  push_error(label)
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var bank=m.bank
 var f=bank.branch_host.get_node("BankInteriorFinish")
 var mesh:ArrayMesh=f.art_mesh.mesh
 check(f.get_child_count()==1 and mesh.get_surface_count()==4 and f.surfaces==4,"one batched render node; 4 surfaces")
 check(f.triangles==172,"bounded tri count")
 check(f.find_children("*","CollisionShape3D",true,false).is_empty() and f.find_children("*","Light3D",true,false).is_empty(),"finish presentation only")
 check(bank.collider_count==10 and bank.branch_body.get_child_count()==10 and bank.branch_host.has_node("BankEntryRamp"),"original exact collision count")
 check(bank.structure_triangles==108 and bank.accent_triangles==108,"original structure/accent budget")
 check(f.art_mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no extra shadow caster")
 var aabb:=mesh.get_aabb()
 var lo:=aabb.position
 var hi:=aabb.end
 check(lo.x>=-1.804 and hi.x<=1.5 and lo.z>=-1.651 and hi.z<=1.651,"finish within original visual/roof envelope, thin faces only")
 check(lo.y>=bank.floor_top_y and hi.y<bank.floor_top_y+2.9,"finish height")
 var got_floor:=false
 var got_ceiling:=false
 var total:=0
 for i in range(mesh.get_surface_count()):
  var mat:StandardMaterial3D=mesh.surface_get_material(i)
  if i<2:
   check(mat.normal_enabled and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null,"original texture scan maps")
  else:
   check(mat.albedo_texture==null and mat.roughness_texture==null,"plain matte finish")
  var a:Array=mesh.surface_get_arrays(i)
  var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var nn:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
  var tt:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
  var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
  total+=int(vv.size()/3)
  check(vv.size()%3==0 and nn.size()==vv.size() and tt.size()==vv.size()*4 and uv.size()==vv.size(),"complete vertex streams")
  for j in range(vv.size()):
   var v:Vector3=vv[j]
   var n:Vector3=nn[j]
   var t:=Vector3(tt[j*4],tt[j*4+1],tt[j*4+2])
   check(v.is_finite() and n.is_finite() and uv[j].is_finite() and t.is_finite(),"finite mesh attributes")
   check(absf(n.length()-1.0)<.001 and absf(t.length()-1.0)<.001 and absf(t.dot(n))<.001,"orthonormal tangent frame")
   var dy:float=v.y-bank.floor_top_y
   if n.dot(Vector3.UP)>.999:got_floor=true
   if n.dot(Vector3.DOWN)>.999:got_ceiling=true
   if v.x>-1.48 and v.x<-.52 and absf(v.z)<1.15:
    check(dy<.012 or dy>2.60,"unobstructed public lobby")
   if v.x<-1.479 and absf(v.z)<1.30:
    check(dy<.012 or dy>2.63,"open portal center")
  for j in range(0,vv.size(),3):
   var cross:Vector3=(vv[j+2]-vv[j]).cross(vv[j+1]-vv[j])
   check(cross.length()>0.000001 and cross.normalized().dot(nn[j])>.999,"nondegenerate outward clockwise geometry")
 check(total==f.triangles and got_floor and got_ceiling,"all triangles, floor, ceiling")
 if fails==0:print("PASS bank finish: ",checks," checks; ",total," tris / ",f.surfaces," surfaces, no new physical obstruction")
 quit(1 if fails else 0)
