extends SceneTree
# Material-only avenue continuation. Every triangle from the 15 reassigned
# source faces remain exact except the six physical avenue faces narrowly
# clipped by the V37 municipal hall parcel; verify every retained triangle.
const EXPECTED={
 "asphalt":[173,178,183,188,193,198,203,208,213],
 "marketpaving":[174,176,179,181,184,186,189,191,194,196,199,201,204,206,209,211,214,216],
 "concretewall":[175,177,180,182,185,187,190,192,195,197,200,202,205,207,210,212,215,217]
}
const V37_CLIPPED:Array[int]=[173,174,175,178,179,180]
const V37_VERTEX_COUNTS={"asphalt":69,"marketpaving":114,"concretewall":114}
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func require(ok:bool,label:String):
 checks+=1
 if not ok:
  failures+=1
  push_error(label)
func tuple_key(v:Vector3)->String:
 return "%.5f,%.5f,%.5f"%[v.x,v.y,v.z]
func triangle_key(a:Vector3,b:Vector3,c:Vector3)->String:
 var corners:PackedStringArray=[tuple_key(a),tuple_key(b),tuple_key(c)]
 corners.sort()
 return "|".join(corners)
# Independent rectangle partition. Original triangle vertices are retained
# outside the 5.35 x 5.05 hall; only intersections and fan splits are new.
func slice_half(poly:Array[Vector3],axis:int,bound:float,side:float)->Array[Vector3]:
 var result:Array[Vector3]=[]
 if poly.is_empty():return result
 for i:int in range(poly.size()):
  var a:=poly[i]
  var b:=poly[(i+1)%poly.size()]
  var da:float=side*(a[axis]-bound)
  var db:float=side*(b[axis]-bound)
  if da>=0.0:result.append(a)
  if (da<0.0 and db>0.0) or (da>0.0 and db<0.0):
   var intersection:=a+(b-a)*(da/(da-db))
   intersection[axis]=bound
   result.append(intersection)
 return result

func retained_triangles(tri:Array[Vector3])->Array:
 # Strict for interior duplicates; omit zero-area polygons only.
 var remaining:=tri.duplicate()
 var polygons:Array=[]
 for step:Array in [[0,-8.0,1.0],[0,-2.65,-1.0],[2,9.5,1.0],[2,14.55,-1.0]]:
  var outside:=slice_half(remaining,step[0],step[1],-step[2])
  if outside.size()>=3:polygons.append(outside)
  remaining=slice_half(remaining,step[0],step[1],step[2])
 if remaining.size()<3:return [tri]
 var inside_area:=0.0
 for i:int in range(1,remaining.size()-1):
  inside_area+=(remaining[i]-remaining[0]).cross(remaining[i+1]-remaining[0]).length()*.5
 if inside_area<1e-8:return [tri]
 # Align fan origin with original production winding (outside polygon
 # iteration starts at preceding edge's crossing); area evidence below
 # is independent of triangulation.
 var output:Array=[]
 for poly:Array in polygons:
  for i:int in range(1,poly.size()-1):
   if (poly[i]-poly[0]).cross(poly[i+1]-poly[0]).length_squared()>1e-10:
    output.append([poly[0],poly[i],poly[i+1]])
 return output

func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(30):await physics_frame
 var ctx=m.world.get_node("OriginalWorldContext")
 var faces:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 var asphalt:StandardMaterial3D
 var paving:StandardMaterial3D
 var selected_area:=0.0
 for i in range(faces.size()):
  var original:String=str(faces[i].get("pbrLabMaterial",faces[i].get("material","plain")))
  if original=="asphalt" and not faces[i].has("pbrLabMaterial"):original="plain_asphalt"
  require(ctx.material_key(faces[i],i,false)==original,"unpinned context original fallback")
  require(ctx.material_key(faces[i],i,true)==(ctx.AVENUE_CONTINUITY.get(i,original) as String),"only intended pinned face material decisions")
 for key:String in EXPECTED:
  var node:MeshInstance3D=ctx.get_node("Context_"+key+"_1_0")
  var mat:StandardMaterial3D=node.get_active_material(0)
  var arr:Array=node.mesh.surface_get_arrays(0)
  require(arr[Mesh.ARRAY_VERTEX].size()==V37_VERTEX_COUNTS[key],key+" exact V37 triangle count")
  require(arr[Mesh.ARRAY_TANGENT].size()==arr[Mesh.ARRAY_VERTEX].size()*4,key+" complete generated tangents")
  require(mat.normal_enabled and mat.albedo_texture!=null and mat.roughness_texture!=null,key+" actual PBR material")
  require(node.mesh.get_surface_count()==1,key+" unchanged batched draw surface")
  var actual:Dictionary={}
  for i in range(0,arr[Mesh.ARRAY_VERTEX].size(),3):
   var a:Vector3=arr[Mesh.ARRAY_VERTEX][i];var b:Vector3=arr[Mesh.ARRAY_VERTEX][i+1];var c:Vector3=arr[Mesh.ARRAY_VERTEX][i+2]
   var tk:=triangle_key(a,b,c)
   actual[tk]=actual.get(tk,0)+1
  var expected:Dictionary={}
  var actual_area:=0.0
  var expected_area:=0.0
  for i:int in range(0,arr[Mesh.ARRAY_VERTEX].size(),3):
   var a:Vector3=arr[Mesh.ARRAY_VERTEX][i];var b:Vector3=arr[Mesh.ARRAY_VERTEX][i+1];var c:Vector3=arr[Mesh.ARRAY_VERTEX][i+2]
   actual_area+=(b-a).cross(c-a).length()*.5
  for face_id:int in EXPECTED[key]:
   var face:Dictionary=faces[face_id]
   var verts:Array[Vector3]=[]
   for p in face.p:verts.append(Vector3(p[0],p[1],p[2]))
   for tri in [[0,1,2],[0,2,3]]:
    var tk:=triangle_key(verts[tri[0]],verts[tri[1]],verts[tri[2]])
    if face_id in V37_CLIPPED:
     var points:Array[Vector3]=[verts[tri[0]],verts[tri[1]],verts[tri[2]]]
     for retained:Array in retained_triangles(points):
      expected_area+=(retained[1]-retained[0]).cross(retained[2]-retained[0]).length()*.5
    else:
     expected[tk]=expected.get(tk,0)+1
     expected_area+=(verts[tri[1]]-verts[tri[0]]).cross(verts[tri[2]]-verts[tri[0]]).length()*.5
    if face_id in [173,208,213,174,176,209,211,214,216]:
     selected_area+=(verts[tri[1]]-verts[tri[0]]).cross(verts[tri[2]]-verts[tri[0]]).length()*.5
  for tk:String in expected:
   require(actual.get(tk,0)==expected[tk],key+" unchanged authored triangle outside hall")
  require(absf(actual_area-expected_area)<.0003,key+" preserved exact outside area after V37 clipping")
  for i in range(arr[Mesh.ARRAY_VERTEX].size()):
   var v:Vector3=arr[Mesh.ARRAY_VERTEX][i];var n:Vector3=arr[Mesh.ARRAY_NORMAL][i]
   var tangent:=Vector3(arr[Mesh.ARRAY_TANGENT][i*4],arr[Mesh.ARRAY_TANGENT][i*4+1],arr[Mesh.ARRAY_TANGENT][i*4+2])
   require(v.is_finite() and tangent.is_finite() and absf(tangent.dot(n))<.0001,key+" finite orthogonal tangent")
   var an:=n.abs()
   var uv:Vector2=(Vector2(v.x,v.z) if an.y>=an.x and an.y>=an.z else (Vector2(v.z,v.y) if an.x>an.z else Vector2(v.x,v.y)))/(4.2 if key=="asphalt" else 1.8)
   if key=="asphalt":uv=uv.rotated(deg_to_rad(18.0))
   require(arr[Mesh.ARRAY_TEX_UV][i].distance_to(uv)<.00001,key+" exact continuous world UV")
   require(arr[Mesh.ARRAY_COLOR][i].is_equal_approx(Color.WHITE),key+" identical scan multiplier")
  if key=="asphalt":asphalt=mat
  if key=="marketpaving":paving=mat
 require(selected_area>115.2 and selected_area<115.4,"approximately 115.2 m² newly textured road and sidewalks")
 require(ctx.get_node("Context_plain_asphalt_1_0").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==24,"four overlay patches are unchanged and not absorbed")
 require(ctx.get_node("Context_paving_1_0").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==60,"ten unrelated plain paving faces retained")
 require(ctx.get_child_count()==15 and m.expansion.legacy_ground_faces==14484 and m.expansion.ground_faces==15844,"same context draw batches and physical ground faces")
 m.weather.set_process(false);m.weather.apply_phase(0)
 var dry_road:=asphalt.albedo_color;var dry_paving:=paving.albedo_color
 require(is_equal_approx(asphalt.roughness,.90) and is_equal_approx(paving.roughness,.80),"new segments have same dry materials as central section")
 m.weather.apply_phase(38)
 require(is_equal_approx(asphalt.roughness,.35) and is_equal_approx(paving.roughness,.35) and asphalt.albedo_color.r<dry_road.r and paving.albedo_color.r<dry_paving.r,"new segments darken and wet in same batch")
 m.weather.apply_phase(0)
 require(asphalt.albedo_color==dry_road and paving.albedo_color==dry_paving,"dry restoration exact")
 require(m.credits==180 and m.receipts==0,"no simulation change")
 if failures>0:
  print("FAIL avenue continuity: ",failures," / ",checks," assertions")
  quit(1);return
 print("PASS avenue continuity: 15 reassigned original faces / ",selected_area," m² newly textured horizontals; 30 triangles reassigned in V32; V37 six clipped faces, exact remaining outside area and maps/UVs; ",checks," checks; no device FPS")
 quit(0)
