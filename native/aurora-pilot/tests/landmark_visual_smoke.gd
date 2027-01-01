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
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var ctx=m.world.get_node("OriginalWorldContext")
 check(ctx.removed_tower_faces==22 and ctx.removed_market_faces==160 and ctx.removed_planter_faces==20 and ctx.removed_north_canopy_faces==6,"only exact source faces replaced")
 var tower=m.world.get_node("AuroraTowerArt")
 var mesh:Mesh=tower.get_node("RecessedGlassAndStone").mesh
 var aabb:=mesh.get_aabb()
 check(mesh.get_surface_count()==4 and tower.closed_panels==2 and tower.recesses==8,"recesses and closed doors")
 check(count_triangles(mesh)==tower.triangles and tower.triangles<=180,"actual bounded triangles")
 check(aabb.position.x>=8.7168 and aabb.end.x<=11.984 and aabb.position.y>=.3964 and aabb.end.y<=6.254,"exact facade bounds")
 var glass:StandardMaterial3D=mesh.surface_get_material(1)
 check(is_equal_approx(glass.roughness,.1) and glass.metallic==0.0 and glass.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"opaque glass material")
 var con:StandardMaterial3D=mesh.surface_get_material(0)
 check(con.normal_enabled and con.albedo_texture!=null and con.roughness>.84,"shared concrete PBR")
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
 print("PASS landmark geometry exact source faces 22, tower triangles=",tower.triangles," tree triangles=",tree.triangles," facade=",aabb," tree=",taabb)
 quit()
