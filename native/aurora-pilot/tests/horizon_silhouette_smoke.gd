extends SceneTree
## Visual-only exact mesh support/footprint/budget gate from the actual scene.
var m
var checks:=0
var supports:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  push_error(msg)
  quit(1)
  assert(ok,msg)
func height_on_bank(vertices:PackedVector3Array,count:int,p:Vector2)->float:
 for k in range(0,count*3,3):
  var a:=Vector2(vertices[k].x,vertices[k].z)
  var b:=Vector2(vertices[k+1].x,vertices[k+1].z)-a
  var c:=Vector2(vertices[k+2].x,vertices[k+2].z)-a
  var den:=b.cross(c)
  if absf(den)<.000001:continue
  var q:=p-a;var u:=q.cross(c)/den;var v:=b.cross(q)/den
  if u>=-.00001 and v>=-.00001 and u+v<=1.00001:
   return vertices[k].y+(vertices[k+1].y-vertices[k].y)*u+(vertices[k+2].y-vertices[k].y)*v
 return -INF
func grounded_footprint(vertices:PackedVector3Array,count:int,start:int,length:int,anchor:Vector3)->void:
 var min_y:=INF
 for j in range(start,start+length):min_y=minf(min_y,vertices[j].y)
 var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
 for j in range(start,start+length):
  var v:=vertices[j]
  if absf(v.y-min_y)<.00001:
   var p:=Vector2(v.x,v.z)
   lo=lo.min(p);hi=hi.max(p)
 check(((lo+hi)*.5).distance_to(Vector2(anchor.x,anchor.z))<.0001,"legacy xz anchor exact")
 for i in range(7):
  for j in range(7):
   var p:=Vector2(lerpf(lo.x,hi.x,float(i)/6.0),lerpf(lo.y,hi.y,float(j)/6.0))
   var ground:=height_on_bank(vertices,count,p)
   check(is_finite(ground) and ground-min_y>=.07 and ground-min_y<2.0,"footprint buried into real triangle bank")
   supports+=1
func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var h=m.get_node("LuminaSlice/AuroraBoundaryLandscape")
 check(m.avatar.is_on_floor() and h.get_child_count()==4 and h.triangles==2216,"actual start and four horizon batches")
 var count:=0
 var tree_count:=0
 var skyline_count:=0
 for side in range(4):
  var mesh:MeshInstance3D=h.get_child(side)
  var bank_count:=200 if side%2==0 else 140
  var expected:=bank_count+324+(120 if side in [1,2] else 0)
  var arr:Array=mesh.mesh.surface_get_arrays(0)
  var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var ns:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  check(mesh.mesh.get_surface_count()==1 and mesh.mesh.surface_get_material(0)==h.material and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and vs.size()==expected*3,"one original opaque batch with exact counts")
  var steps:=20 if side%2==0 else 14
  var idx:=0
  for step in range(steps):
   var a:Vector2=h.perimeter(side,float(step)/steps);var b:Vector2=h.perimeter(side,float(step+1)/steps)
   for r in range(5):
    var pa:Vector3=h.ring(a,r);var pb:Vector3=h.ring(b,r)
    var pc:Vector3=h.ring(b,r+1);var pd:Vector3=h.ring(a,r+1)
    for v in [pa,pb,pc,pa,pc,pd]:
     check(vs[idx].distance_to(v)<.00001,"same bank triangulation")
     idx+=1
  check(idx==bank_count*3,"bank prefix exhausted")
  for i in range(6):
   var start:=(bank_count+i*54)*3
   var anchor:Vector3=h.ring(h.perimeter(side,(float(i)+.6)/6.6),3)
   grounded_footprint(vs,bank_count,start,12*3,anchor)
   tree_count+=1
  if side in [1,2]:
   for i in range(4):
    var start:=(bank_count+324+i*30)*3
    var anchor:Vector3=h.ring(h.perimeter(side,(i+.7)/4.8),4)
    grounded_footprint(vs,bank_count,start,10*3,anchor)
    skyline_count+=1
  for k in range(bank_count*3,vs.size(),3):
   var cross:Vector3=(vs[k+2]-vs[k]).cross(vs[k+1]-vs[k])
   check(cross.length()>.000001 and ns[k].is_finite() and absf(ns[k].length()-1.0)<.001 and cross.normalized().dot(ns[k])>.999,"finite outward normal on real geometry")
  count+=expected
 check(count==2216 and tree_count==24 and skyline_count==8 and supports==1568,"24 rooted crowns/8 rooted stepped roofs; exact surface budget")
 check(h.find_children("*","CollisionShape3D",true,false).is_empty() and h.find_children("*","Light3D",true,false).is_empty(),"no new physics/light")
 print("PASS V26 horizon: ",checks," checks, ",supports," exact bank footprint probes, 2216 triangles/four original surfaces, 680 bank triangles unchanged by formula, no device FPS claim")
 quit(0)
