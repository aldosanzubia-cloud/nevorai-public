extends SceneTree
var checks:=0
var errors:=0
func _initialize():call_deferred("run")
func check(v:bool,msg:String)->void:
 checks+=1
 if not v:errors+=1;push_error(msg)
func run():
 var rates:=[30,60]
 for wild in [false,true]:
  var a=load("res://scripts/aurora_luxid_art.gd").new();root.add_child(a);a.setup(wild)
  check(a.legacy_triangles==1724 and a.detail_triangles==3496,"exact legacy/close budgets")
  var minarea:=INF;var mindot:=INF;var bad:=0;var vertices:=0;var memory:=0
  for mesh in a.detail_meshes:
   var arr:Array=mesh.surface_get_arrays(0);var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
   var ns:PackedVector3Array=arr[Mesh.ARRAY_NORMAL];var cs:PackedColorArray=arr[Mesh.ARRAY_COLOR]
   var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
   vertices+=vs.size();memory+=vs.size()*40+idx.size()*4
   check(vs.size()==ns.size() and vs.size()==cs.size(),"actual mesh attributes")
   for i in range(vs.size()):check(vs[i].is_finite() and ns[i].is_finite() and absf(ns[i].length()-1.)<.002 and cs[i].a==1.,"finite opaque smooth data")
   for i in range(0,idx.size(),3):
    var x:int=idx[i];var y:int=idx[i+1];var z:int=idx[i+2]
    var cross:Vector3=(vs[y]-vs[x]).cross(vs[z]-vs[x])
    minarea=minf(minarea,cross.length())
    if cross.dot(ns[x]+ns[y]+ns[z])>=0.:bad+=1
    mindot=minf(mindot,-cross.dot(ns[x]+ns[y]+ns[z]))
   check(mesh.surface_get_material(0)==a.material and a.material.transparency==0,"same legacy material opaque")
  print("geometry wild=",wild," verts=",vertices," CPU memory upper ",memory," cross min=",minarea," outward wrong ",bad," mindot=",mindot)
  check(bad==0 and minarea>1e-7,"nondegenerate clockwise all actual triangles")
  for rate in rates:
   var worst_ground:=INF;var max_ground:=0.;var max_step:=0.;var ray_count:=0
   a.update_lod(Vector3.ZERO,Vector3.ZERO,2)
   check(a.detail_active and a.triangles==3496,"close Alto actual")
   for speed:float in [0.,.7,1.35,2.55,0.]:
    var prev:Array[float]=[]
    for i in range(rate*2):
     a.animate(1./rate,speed,false,false)
     for j in range(4):
      var part:MeshInstance3D=a.legs[j];var v:PackedVector3Array=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
      var lo:=INF
      for p in v:lo=minf(lo,(part.transform*p).y)
      ray_count+=v.size()
      worst_ground=minf(worst_ground,lo);max_ground=maxf(max_ground,lo)
      if prev.size()==4:max_step=maxf(max_step,absf(lo-prev[j]))
      if prev.size()!=4:continue
      prev[j]=lo
     if prev.size()!=4:
      for j in range(4):
       var lo:=INF
       for p:Vector3 in a.legs[j].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:lo=minf(lo,(a.legs[j].transform*p).y)
       prev.append(lo)
   print("pose wild=",wild," rate=",rate," samples=",ray_count," min local y ",worst_ground," max=",max_ground," frame step=",max_step)
   check(worst_ground>.009 and max_ground<.087,"actual close foot support local plane")
   a.update_lod(Vector3(8,0,0),Vector3(8,0,0),2);check(a.detail_active,"near retained hysteresis")
   a.update_lod(Vector3(10,0,0),Vector3(10,0,0),2);check(not a.detail_active and a.triangles==1724,"far exact")
   a.update_lod(Vector3(8,0,0),Vector3(8,0,0),2);check(not a.detail_active,"far retained hysteresis")
   a.update_lod(Vector3.ZERO,Vector3.ZERO,2);check(a.detail_active,"near enter")
   a.update_lod(Vector3.ZERO,Vector3.ZERO,0);check(not a.detail_active and a.triangles==1724,"Ahorro exact")
   a.update_lod(Vector3.ZERO,Vector3.ZERO,1);check(not a.detail_active,"Equilibrado exact")
  root.remove_child(a);a.free()
 print("RESULT checks=",checks," errors=",errors);quit(1 if errors else 0)
