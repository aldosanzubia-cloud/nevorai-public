extends SceneTree
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func count_triangles(mesh:Mesh)->int:
 var count:=0
 for i in range(mesh.get_surface_count()):
  var ar:=mesh.surface_get_arrays(i)
  count+=ar[Mesh.ARRAY_VERTEX].size()/3
 return count
var detail_checks:=0
func detail(ok:bool,msg:String):
 detail_checks+=1
 check(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var ctx=m.world.get_node("OriginalWorldContext")
 check(ctx.removed_tower_faces==22 and ctx.removed_market_faces==160 and ctx.removed_planter_faces==20 and ctx.removed_north_canopy_faces==6,"only exact source faces replaced")
 var tower=m.world.get_node("AuroraTowerArt")
 var mesh:Mesh=tower.get_node("RecessedGlassAndStone").mesh
 var aabb:=mesh.get_aabb()
 check(mesh.get_surface_count()==4 and tower.closed_panels==4 and tower.recesses==16 and tower.wrapped_faces==16 and tower.foundation_segments==32,"sixteen true recesses, closed panels, wrapped shell, grounded skirt")
 check(count_triangles(mesh)==tower.triangles and tower.triangles==576,"actual bounded triangles")
 check(aabb.position.x>=8.7168 and aabb.end.x<=11.984 and aabb.position.y>=.0887 and aabb.position.y<=.0890 and aabb.end.y<=6.254 and aabb.position.z>=7.8299 and aabb.end.z<=8.4116,"wrapped and grounded original facade footprint")
 var glass:StandardMaterial3D=mesh.surface_get_material(1)
 check(is_equal_approx(glass.roughness,.16) and glass.vertex_color_use_as_albedo and glass.metallic==0.0 and glass.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"opaque glass material")
 var con:StandardMaterial3D=mesh.surface_get_material(0)
 check(con.normal_enabled and con.albedo_texture!=null and con.roughness>.84 and con.roughness_texture!=null and con.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,"shared concrete PBR")
 var counts:=[296,64,92,124]
 var unique_tints:Dictionary={}
 var grounded:=0
 var rear:=0
 for surface_i:int in range(mesh.get_surface_count()):
  var arr:Array=mesh.surface_get_arrays(surface_i)
  var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
  var tangent:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT]
  detail(v.size()==counts[surface_i]*3 and n.size()==v.size() and uv.size()==v.size(),"exact shared surface budget and streams")
  for i in range(v.size()):
   var norm:Vector3=n[i]
   var a:=norm.abs()
   var expected:Vector2=(Vector2(v[i].x,v[i].z) if a.y>=a.x and a.y>=a.z else (Vector2(v[i].z,v[i].y) if a.x>a.z else Vector2(v[i].x,v[i].y)))/1.8
   detail(v[i].is_finite() and norm.is_finite() and absf(norm.length()-1)<.0001 and uv[i].is_finite() and uv[i].distance_to(expected)<.0001,"finite, projected authored UV and unit normal")
   if i%3==0:
    var winding:Vector3=(v[i+2]-v[i]).cross(v[i+1]-v[i]).normalized()
    detail(winding.dot(norm)>.999,"clockwise outward face normal")
   if surface_i==0:
    var t:=Vector3(tangent[i*4],tangent[i*4+1],tangent[i*4+2])
    detail(t.is_finite() and absf(t.length()-1)<.001 and absf(t.dot(norm))<.001,"concrete normal-map tangent orthogonal")
    if v[i].y<.3964:
     grounded+=1
     detail(absf(v[i].y-(m.expansion.ground_height(v[i].x,v[i].z)-.015))<.0001,"skirt actually anchored at terrain")
   if surface_i==1:
    unique_tints[arr[Mesh.ARRAY_COLOR][i]]=true
    if absf(v[i].z-7.83)<.0001:rear+=1
 detail(grounded==tower.foundation_segments*3,"exact grounded lower vertices")
 detail(rear==96 and unique_tints.size()>=8,"both front and rear distinct glazed tone geometry")

 check(tower.find_children("*","CollisionShape3D",true,false).size()==0,"not enterable/no new collision")
 var collider=m.world.get_node("NorthernGlassMonument")
 check(collider.position.distance_to(Vector3(10.35,3.33,8.13))<.0001 and collider.get_child(0).shape.size.distance_to(Vector3(3.3,5.86,.64))<.0001,"original solid collider preserved")
 var tree=m.world.get_node("AuroraNorthernTree")
 var tree_mesh:Mesh=tree.get_node("RootedTrunkAndForks").mesh
 var taabb:=tree_mesh.get_aabb()
 check(count_triangles(tree_mesh)==tree.triangles and tree.triangles==260,"bounded trunk geometry")
 check(taabb.position.y<tree.root_y+.01 and taabb.end.y>4.2 and tree.trunk_top.distance_to(Vector3(-6.94,4.15,8.31))<.01,"root connected to canopy")
 check(is_equal_approx(tree.root_y,m.expansion.ground_height(-6.5,7)+.25),"embedded in original planter")
 check(tree.find_children("*","CollisionShape3D",true,false).size()==0,"no new tree collider")
 var original=glass.albedo_color
 var sky=m.district_environment.sky.sky_material
 sky.sky_horizon_color=Color(.1,.2,.3)
 tower._update_glass_tint()
 check(glass.albedo_color!=original,"weather horizon tint changes")
 var independent=preload("res://scripts/aurora_tower_art.gd").new()
 root.add_child(independent);independent.setup(m.district_environment)
 detail(independent.triangles==512 and independent.foundation_segments==0 and independent.get_child_count()==1,"without a validated ground input no fabricated foundation")
 root.remove_child(independent);independent.free()
 print("PASS V35 details checks ",detail_checks)
 print("PASS landmark geometry exact source faces 22, tower triangles=",tower.triangles," tree triangles=",tree.triangles," facade=",aabb," tree=",taabb)
 quit()
