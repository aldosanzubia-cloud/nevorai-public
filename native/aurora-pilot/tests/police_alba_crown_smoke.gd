extends SceneTree
## V50 actual scene: original station prefixes preserved, new raised
## faceted crown strictly in the roof region, mounted into old parapet.
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func fp(value:Variant)->String:return var_to_bytes(value).hex_encode().sha256_text()
func old_prefix(mesh:Mesh,surface:int,n:int)->Array:
 var arr:Array=mesh.surface_get_arrays(surface)
 for i in range(arr.size()):
  if arr[i]!=null:arr[i]=arr[i].slice(0,n*4 if i==Mesh.ARRAY_TANGENT else n)
 return arr
func hit_visual(vertices:PackedVector3Array,x:float,y:float)->bool:
 var a:=Vector3(x,y,8.0)
 var b:=Vector3(x,y,3.8)
 for i in range(0,vertices.size(),3):
  if Geometry3D.segment_intersects_triangle(a,b,vertices[i],vertices[i+1],vertices[i+2])!=null or Geometry3D.segment_intersects_triangle(b,a,vertices[i],vertices[i+1],vertices[i+2])!=null:return true
 return false
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var st=m.police_station
 check(is_instance_valid(st) and st.triangles_near==3354 and st.triangles_far==2578 and st.surface_count==9 and st.collider_count==98,"exact new bounded geometry without collider/surface additions")
 var old_core:Array=[]
 for i in range(st.main_mesh_inst.mesh.get_surface_count()):old_core.append(st.main_mesh_inst.mesh.surface_get_arrays(i))
 check(fp(old_core)=="d3e06078a3fa4d88132d7235f1e197a64ccaf9f334e64639e660090f2b10374b","original core completely unchanged")
 var prior_hashes:=[["f4c63e6cf703cb16f696b07a5d181bdaf47da039600cae41f1c769d89fbec312","8efdf2104a4e1486c0ec12ba8966301d72b24575152828b2d447782bf1cefd38"],["8ff2175748082bcf17d7bac056d1dd57c300589df5d15594889c6eaec5c91571","cddf1bbc63dd565644df77f8e02fc18de39fc5f926a28c98b80ac04ebb7872ff"]]
 var prev:=[[1728,360],[72,36]]
 var added:=[[160,36],[68,12]]
 for level in range(2):
  var mesh:Mesh=st.detail_near_mesh if level==0 else st.detail_far_mesh
  var all:=PackedVector3Array()
  var metal:=PackedVector3Array()
  var accent:=PackedVector3Array()
  var min_y:=INF
  var max_y:=-INF
  var depth_min:=INF
  var depth_max:=-INF
  var anchors:=0
  for surface in range(2):
   var n:int=prev[level][surface]
   check(fp(old_prefix(mesh,surface,n))==prior_hashes[level][surface],"every original detail stream stays byte-identical")
   var mat:StandardMaterial3D=mesh.surface_get_material(surface)
   check(mat==st.detail_near_mesh.surface_get_material(surface) and mat==st.detail_far_mesh.surface_get_material(surface),"near/far share original metal and accent material")
   var arr:Array=mesh.surface_get_arrays(surface)
   var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
   var norms:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
   check(verts.size()==n+added[level][surface]*3,"exact appended triangle budget")
   for i in range(n,verts.size(),3):
    var a:Vector3=verts[i];var b:Vector3=verts[i+1];var c:Vector3=verts[i+2]
    var cross:Vector3=(b-a).cross(c-a)
    check(cross.length()>.00001 and absf(norms[i].length()-1.0)<.001 and cross.normalized().dot(norms[i])<-.98,"real nondegenerate faceted triangle with valid clockwise normal")
    for j in range(i,i+3):
     var v:Vector3=verts[j]
     check(v.is_finite() and v.x>=-3.391 and v.x<=1.791 and v.y>=4.379 and v.y<=5.541 and v.z>=3.999 and v.z<=4.701,"all new vertices exclusively in raised parapet envelope")
     if v.y<=4.52 and v.z>=4.07 and v.z<=4.53:anchors+=1
     min_y=minf(min_y,v.y);max_y=maxf(max_y,v.y);depth_min=minf(depth_min,v.z);depth_max=maxf(depth_max,v.z)
     all.append(v)
     if surface==0:metal.append(v)
     else:accent.append(v)
  check(all.size()/3==196 if level==0 else all.size()/3==80,"exact near and far additions")
  check(anchors>20 and min_y<=4.39 and max_y>=5.53 and depth_max-depth_min>.45,"grounded into existing parapet with real depth and silhouette")
  for x:float in [-2.1,.50]:
   check(hit_visual(metal,x,4.95),"both iconic wing facets visible from approach")
  check(hit_visual(accent,-.80,5.05),"blue-green core physically visible between wings")
  check(not hit_visual(all,-.45,3.29),"original canopy lettering not intersected")
  print("V50 crown LOD ",level," appended ",all.size()/3," tris, depth ",depth_min,"..",depth_max,", silhouette top ",max_y,", anchors ",anchors)
 check(st.detail_mesh_inst.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no new shadows")
 check(st.find_children("*","Light3D",true,false).is_empty(),"no dynamic light")
 check(st.get_service_points().size()==8,"all service markers retained")
 print("PASS V50 Alba crown ",checks," actual geometry/material/visibility checks, no handset FPS")
 quit(0)
