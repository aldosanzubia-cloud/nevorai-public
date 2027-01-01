extends SceneTree
## Exact grounded curb geometry, existing physics and original tree support.
var m
var checks:=0
var supports:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func bounds(vs:PackedVector3Array,start:int,count:int)->AABB:
 var b:=AABB(vs[start],Vector3.ZERO)
 for i in range(start,start+count):b=b.expand(vs[i])
 return b
func read_bounds(vs:PackedVector3Array,start:int,count:int,p:Vector2,base:float,top:float,h:Vector2)->void:
 var b:=bounds(vs,start,count)
 check(b.position.distance_to(Vector3(p.x-h.x,base,p.y-h.y))<.0001 and b.end.distance_to(Vector3(p.x+h.x,top,p.y+h.y))<.0001,"exact emitted geometry footprint and vertical range")
func check_triangles(arr:Array,n:int,normal_mapped:=false)->void:
 var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
 var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
 check(vertices.size()==3*n and normals.size()==vertices.size(),"exact triangle array")
 for k in range(0,vertices.size(),3):
  var out:Vector3=(vertices[k+2]-vertices[k]).cross(vertices[k+1]-vertices[k])
  check(out.length()>.000001 and normals[k].is_finite() and absf(normals[k].length()-1.0)<.001 and normals[k].dot(out.normalized())>.98,"finite correctly wound normal")
 if normal_mapped:
  check(uv.size()==vertices.size() and arr[Mesh.ARRAY_TANGENT].size()==4*vertices.size(),"PBR UV/tangent arrays exact")
  for k in range(vertices.size()):
   var t:=Vector3(arr[Mesh.ARRAY_TANGENT][k*4],arr[Mesh.ARRAY_TANGENT][k*4+1],arr[Mesh.ARRAY_TANGENT][k*4+2])
   check(t.is_finite() and absf(t.length()-1.0)<.001 and absf(t.dot(normals[k]))<.001,"finite metric material tangent")
func run():
 m=load("res://main.tscn").instantiate();m.local_save_test_path="user://qa_planter_"+str(Time.get_ticks_usec())+".save";root.add_child(m)
 for i in range(30):await physics_frame
 var ctx=m.world.get_node("OriginalWorldContext")
 check(m.avatar.is_on_floor() and FileAccess.get_sha256("res://assets/context.json")==ctx.MARKET_CONTEXT_SHA and ctx.removed_planter_faces==20,"actual world entry, exact context allowlist")
 check(ctx.meteorite_earth_start==714 and ctx.meteorite_earth_vertices==1233 and ctx.supports_meteorite(),"V37 earth clipping faces 71/83 adds exactly 18 vertices before crater; unchanged six crater slab corners")
 var b=m.world.get_node("AuroraPlanterBeds")
 var curb:MeshInstance3D=b.get_node("GroundedPlanterCurbs")
 var soil:MeshInstance3D=b.get_node("InsetPlanterSoil")
 check(b.triangles==144 and b.stone_triangles==128 and b.soil_triangles==16 and b.get_child_count()==2,"four beds two batches")
 check(b.find_children("*","CollisionShape3D",true,false).is_empty() and b.find_children("*","Light3D",true,false).is_empty(),"no new collision or light")
 for node in [curb,soil]:
  check(node.mesh.get_surface_count()==1 and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one opaque nonshadow batch")
  check(node.mesh.surface_get_material(0).transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"no alpha overdraw")
 var a:Array=curb.mesh.surface_get_arrays(0);var dirt:Array=soil.mesh.surface_get_arrays(0)
 check_triangles(a,128,true);check_triangles(dirt,16)
 var ground_space=m.world.get_world_3d().direct_space_state
 for i in range(4):
  var row:Dictionary=b.beds[i]
  var p:Vector2=row.center
  var top:float=m.expansion.ground_height(p.x,p.y)+.28
  var collider:StaticBody3D
  for n in m.world.find_children("*","StaticBody3D",true,false):
   var o:Vector3=n.global_position
   if Vector2(o.x,o.z).distance_to(p)>.0001 or n.get_child_count()!=1:continue
   var shape=n.get_child(0)
   if shape is CollisionShape3D and shape.shape is BoxShape3D and shape.shape.size.distance_to(Vector3(1.56,.28,1.40))<.0001:collider=n;break
  check(is_instance_valid(collider) and absf(collider.position.y+.14-top)<.00001 and absf(row.top-top)<.00001 and absf(row.soil-top+.02)<.00001,"existing collider footprint and cap exact")
  read_bounds(a[Mesh.ARRAY_VERTEX],i*96,96,p,row.base,top,Vector2(.78,.70))
  read_bounds(dirt[Mesh.ARRAY_VERTEX],i*12,12,p,row.soil,row.soil,Vector2(.64,.56))
  for ix in range(9):
   for iz in range(9):
    var x:=p.x+lerpf(-.78,.78,float(ix)/8.0)
    var z:=p.y+lerpf(-.70,.70,float(iz)/8.0)
    var ray:=PhysicsRayQueryParameters3D.create(Vector3(x,top+.4,z),Vector3(x,row.base-.4,z),1)
    ray.exclude=[collider.get_rid()]
    var hit:Dictionary=ground_space.intersect_ray(ray)
    check(not hit.is_empty() and String(hit.collider.name).begins_with("ExpandedGround"),"actual terrain support")
    check(row.base<=hit.position.y-.009 and hit.position.y-row.base<.12,"grounded lower wall no visual floating")
    supports+=1
 var t=m.world.get_node("AuroraNorthernTree")
 var tree:MeshInstance3D=t.get_node("RootedTrunkAndForks")
 var vs:PackedVector3Array=tree.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 check(t.triangles==260 and vs.size()==780 and tree.mesh.get_surface_count()==1,"old trunk and one surface with added buried collar and roots")
 check(absf(t.root_y-(m.expansion.ground_height(-6.5,7)+.25))<.00001 and t.trunk_top.distance_to(Vector3(-6.94,4.15,8.31))<.00001,"old anchor and canopy connection")
 var soil_y:float=b.beds[0].soil
 var collar:=bounds(vs,80*3,20*3)
 check(collar.position.y<soil_y-.05 and collar.end.y>soil_y,"matching collar bridges original tilted ring into soil")
 for i in range(4):
  var r:=bounds(vs,(164+i*24)*3,24*3)
  check(r.position.y<soil_y-.01 and r.end.y>soil_y+.01 and r.position.x>=-7.14 and r.end.x<=-5.86 and r.position.z>=6.44 and r.end.z<=7.56,"root fully inside existing soil, buried end")
 check(m.pilot_state.state.credits==180 and m.pilot_state.state.xp==0 and not m.pilot_state.state.has("meteorite"),"no state change at visual entry")
 print("PASS V29 planter ",checks," checks, ",supports," actual support rays, 144 planter tris and 260 tree tris, unchanged physical footprints, no FPS claim")
 quit(0)
