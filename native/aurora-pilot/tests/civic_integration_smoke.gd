extends SceneTree
func _initialize():call_deferred("run")
func require(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(30):await physics_frame
 require(m.civic_buildings.triangle_count==772 and m.civic_buildings.finish_triangles==288 and m.civic_buildings.finish_surfaces==2 and m.civic_buildings.collision_count==26,"actual civic geometry and colliders")
 require(m.civic_workers.members.size()==2 and m.pilot_state.civic_snapshot().stage=="idle","actual two workers; no ledger mutation on load")
 require(m.pilot_state.state.schema_version==3 and not m.pilot_state.state.has("civic"),"legacy untouched until first action")
 for patch in m.world.get_node("AuroraGrassTufts").instance_points:
  for p in patch:
   for id in m.civic_buildings.BOUNDS:
    require(not m.civic_buildings.BOUNDS[id].grow(.30).has_point(Vector2(p.x,p.z)),"grass outside new structures")
 for id in ["depot","workshop"]:
  var spot:Vector2=m.civic_buildings.STATIONS[id]
  var p:=Vector3(spot.x,m.civic_buildings.floor_top(id)+.05,spot.y)
  require(m.civic_buildings.inside_id(p)==id,"true interior station")
  require(m.audio.classify_surface(p)=="interior","roof muffles rain and indoor foley")
  require(m.weather.civic_shelter.call(p),"roof suppresses rain")
 var robot:Node3D=m.inhabitants.members[0]
 var found:=false
 for mesh in robot.find_children("*","MeshInstance3D",true,false):
  var mat=mesh.get_active_material(0)
  if mat is StandardMaterial3D and mat.albedo_color.is_equal_approx(Color("#b2d4cb")):
   require(is_equal_approx(mat.metallic,.9) and is_equal_approx(mat.roughness,.4),"T07 shell exact material")
   found=true
 require(found,"T07 shell actual material")
 print("PASS V16 two buildings and workers; grass reserved, shelter callbacks and T07 material; no phone FPS")
 quit(0)
