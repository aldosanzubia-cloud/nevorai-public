extends SceneTree
## The parcel is valid only for the authored context hash; this test runs
## in the normal source suite and in an isolated copy whose context.json
## has one trailing whitespace. Never edit the live game assets.
var m
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func triangle_key(a:Vector3,b:Vector3,c:Vector3)->String:
 var points:PackedStringArray=[]
 for p in [a,b,c]:points.append("%.5f,%.5f,%.5f"%[p.x,p.y,p.z])
 points.sort()
 return "|".join(points)
func run()->void:
 var expects_fallback:=OS.get_cmdline_user_args().has("fallback")
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(45):await physics_frame
 check(m.expansion.matched_context!=expects_fallback,"correct hash gate")
 check(is_instance_valid(m.city_hall.desk_body) and is_instance_valid(m.city_hall.officer) and m.city_hall.desk_triangles==72,"old municipal services always instantiated")
 check(is_instance_valid(m.city_hall.municipal_hall)!=expects_fallback,"hall only on known parcel")
 var ctx=m.world.get_node("OriginalWorldContext")
 var original_faces:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 var earth:MeshInstance3D=ctx.get_node("Context_earth_1_0")
 var meshverts:PackedVector3Array=earth.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var triangles:Dictionary={}
 for i in range(0,meshverts.size(),3):
  triangles[triangle_key(meshverts[i],meshverts[i+1],meshverts[i+2])]=true
 # A known original overlapping terrain quad is clipped only when exact.
 var corners:Array[Vector3]=[]
 for p in original_faces[83].p:corners.append(Vector3(p[0],p[1],p[2]))
 check(triangles.has(triangle_key(corners[0],corners[1],corners[2]))==expects_fallback,"original earth triangle one retained only in fallback")
 check(triangles.has(triangle_key(corners[0],corners[2],corners[3]))==expects_fallback,"original earth triangle two retained only in fallback")
 var gy:float=m.expansion.ground_height(-6.5,12.2)
 check(m.covered_civic_space(Vector3(-6.5,gy+.015,12.2))!=expects_fallback,"hall shelter only when structure exists")
 print("PASS hall context ",("fallback" if expects_fallback else "pinned"),": ",checks," checks; existing outdoor desk preserved; no hash mismatch geometry cut or false cover")
 root.remove_child(m);m.free();quit(0)
