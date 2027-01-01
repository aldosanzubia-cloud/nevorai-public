extends SceneTree
const EXPECTED={
 "asphalt":[173,178,183,188,193,198,203,208,213],
 "marketpaving":[174,176,179,181,184,186,189,191,194,196,199,201,204,206,209,211,214,216],
 "concretewall":[175,177,180,182,185,187,190,192,195,197,200,202,205,207,210,212,215,217]
}
const W=-8.
const E=-2.65
const N=9.5
const S=14.55
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func check(b:bool,label:String):
 checks+=1
 if not b:
  failures+=1
  push_error(label)

# Independently compute area inside the actual hall parcel. The production
# clipping algorithm never participates in this measurement.
func clipped(points:Array,axis:int,limit:float,sign_:float)->Array:
 var out:=[]
 for j:int in points.size():
  var a:Vector3=points[j]
  var b:Vector3=points[(j+1)%points.size()]
  var inside_a:=sign_*(a[axis]-limit)>=0.
  var inside_b:=sign_*(b[axis]-limit)>=0.
  if inside_a:out.append(a)
  if inside_a!=inside_b:out.append(a+(b-a)*((limit-a[axis])/(b[axis]-a[axis])))
 return out

func inside_area(points:Array)->float:
 for constraint in [[0,W,1.],[0,E,-1.],[2,N,1.],[2,S,-1.]]:
  points=clipped(points,constraint[0],constraint[1],constraint[2])
  if points.size()<3:return 0.
 var result:=0.
 for i in range(1,points.size()-1):
  result+=area(points[0],points[i],points[i+1])
 return result

func area(a:Vector3,b:Vector3,c:Vector3)->float:
 return .5*(b-a).cross(c-a).length()

func weights(q:Vector3,a:Vector3,b:Vector3,c:Vector3)->Vector3:
 var u:=b-a;var v:=c-a;var w:=q-a;var n:=u.cross(v)
 if absf(w.dot(n.normalized()))>.00004:return Vector3(-100.,-100.,-100.)
 # Project for stable precision in the 5.5cm-high curb strips.
 var an:=n.abs()
 var i:=1 if an.x>=an.y and an.x>=an.z else 0
 var j:=1 if an.z>=an.x and an.z>=an.y else 2
 var det:float=u[i]*v[j]-u[j]*v[i]
 if absf(det)<1e-12:return Vector3(-100.,-100.,-100.)
 var s:float=(w[i]*v[j]-w[j]*v[i])/det
 var t:float=(u[i]*w[j]-u[j]*w[i])/det
 return Vector3(1.-s-t,s,t)

func in_triangle(q:Vector3,a:Vector3,b:Vector3,c:Vector3)->bool:
 var w:=weights(q,a,b,c)
 return minf(w.x,minf(w.y,w.z))>=-.00005

func original_earth_tint(v:Vector3,col:Color)->Color:
 var k:=.97+.04*sin(v.x*.24+v.z*.17)+.025*cos(v.z*.31-v.x*.11)
 return Color(clampf(col.r*k,0.,1.),clampf(col.g*k,0.,1.),clampf(col.b*k,0.,1.),col.a)

func run():
 var m=load("res://main.tscn").instantiate()
 var path:="user://v37-hall-context-review-%d.save"%Time.get_ticks_usec()
 m.local_save_test_path=path;root.add_child(m)
 for i in 30:await physics_frame
 var ctx=m.world.get_node("OriginalWorldContext")
 var faces:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 check(ctx.supports_meteorite(),"original meteorite earth remains addressable")
 var earth:PackedVector3Array=ctx.meteorite_earth_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var seen:Dictionary={}
 for p in earth.slice(ctx.meteorite_earth_start,ctx.meteorite_earth_start+6):seen[Vector2(p.x,p.z)]=true
 check(seen.size()==4 and seen.has(Vector2(16,-16)) and seen.has(Vector2(24,-8)),"face116 existing positions exact")
 check(ctx.get_child_count()==15 and m.expansion.legacy_ground_faces==14484 and m.expansion.ground_faces==15844,"unchanged context batch count and physical ground faces")
 var sets:Dictionary=EXPECTED.duplicate(true)
 sets["earth"]=[]
 for id:int in faces.size():
  var f:Dictionary=faces[id]
  # V31 existing authored planter replacements, not a V37 modification.
  if id in range(1234,1239) or id in range(1246,1261):continue
  if f.get("pbrLabMaterial",f.get("material","plain"))=="earth" and f.get("opacity",1.)>.98:sets["earth"].append(id)
 for key:String in sets:
  var node:MeshInstance3D=ctx.get_node("Context_"+key+"_1_0")
  var mat:StandardMaterial3D=node.get_active_material(0)
  check((key=="earth" or (mat.normal_enabled and mat.normal_texture!=null)) and mat.albedo_texture!=null and mat.roughness_texture!=null,"existing PBR maps "+key)
  var arr:Array=node.mesh.surface_get_arrays(0)
  var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var expected:=[]
  var original_area:=0.
  var covered_area:=0.
  for id:int in sets[key]:
   var pv:Array=faces[id].p
   var corners:=[]
   for p in pv:corners.append(Vector3(p[0],p[1],p[2]))
   for j:int in range(1,corners.size()-1):
    var t:=[0,j,j+1]
    var a:Vector3=corners[t[0]];var b:Vector3=corners[t[1]];var c:Vector3=corners[t[2]]
    var aa:=area(a,b,c)
    var removed:=inside_area([a,b,c])
    original_area+=aa;covered_area+=removed
    expected.append([id,a,b,c,aa-removed,0.])
  var retained:=0.
  for i in range(0,verts.size(),3):
   var a:Vector3=verts[i];var b:Vector3=verts[i+1];var c:Vector3=verts[i+2]
   var aa:=area(a,b,c)
   retained+=aa
   check(inside_area([a,b,c])<.00008,"outside-parcel-only actual mesh "+key)
   var matched:=false
   for t in expected:
    if in_triangle(a,t[1],t[2],t[3]) and in_triangle(b,t[1],t[2],t[3]) and in_triangle(c,t[1],t[2],t[3]):
     t[5]+=aa
     if key=="earth":
      var f:Dictionary=faces[t[0]]
      var raw:Color=Color(f.c[0]/255.,f.c[1]/255.,f.c[2]/255.)
      for k:int in 3:
       var w:Vector3=weights(verts[i+k],t[1],t[2],t[3])
       var predicted:Color=original_earth_tint(t[1],raw)*w.x+original_earth_tint(t[2],raw)*w.y+original_earth_tint(t[3],raw)*w.z
       var actual:Color=arr[Mesh.ARRAY_COLOR][i+k]
       check(maxf(absf(predicted.r-actual.r),maxf(absf(predicted.g-actual.g),absf(predicted.b-actual.b)))<.0041,"original earth vertex-tint interpolation "+str(t[0]))
     matched=true
     break
   check(matched,"exact original triangle subset "+key+" "+str([a,b,c]))
  for t in expected:
   check(absf(t[5]-t[4])<.00025,"preserve original face except parcel "+str(t[0])+" got "+str(t[5])+" expected "+str(t[4]))
  check(absf(original_area-covered_area-retained)<.0005,"exact area conservation "+key)
  print("CONTEXT ",key," original=",original_area," cut=",covered_area," retained=",retained," triangles=",verts.size()/3)
  for i in verts.size():
   var v:Vector3=verts[i];var n:Vector3=arr[Mesh.ARRAY_NORMAL][i];var an:=n.abs()
   var uv:Vector2=(Vector2(v.x,v.z) if an.y>=an.x and an.y>=an.z else (Vector2(v.z,v.y) if an.x>an.z else Vector2(v.x,v.y)))/(4.2 if key=="asphalt" else (2.7 if key=="earth" else 1.8))
   if key=="asphalt":uv=uv.rotated(deg_to_rad(18.))
   var tangent:=Vector3.ZERO if key=="earth" else Vector3(arr[Mesh.ARRAY_TANGENT][4*i],arr[Mesh.ARRAY_TANGENT][4*i+1],arr[Mesh.ARRAY_TANGENT][4*i+2])
   check(v.is_finite() and n.is_finite() and tangent.is_finite() and absf(n.dot(tangent))<.0001,"finite orthogonal tangent")
   check(arr[Mesh.ARRAY_TEX_UV][i].distance_to(uv)<.00001 and (key=="earth" or arr[Mesh.ARRAY_COLOR][i].is_equal_approx(Color.WHITE)),"same continuous UV/multiplier")
 print("PASS" if failures==0 else "FAIL"," context review ",checks," assertions ",failures," failures")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0 if failures==0 else 1)
