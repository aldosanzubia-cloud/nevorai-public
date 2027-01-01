extends SceneTree
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 if not ok:push_error(label);quit(1);assert(ok,label)
func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(30):await physics_frame
 m.quality.set_mode(1,false)
 var h=m.world.get_node("AuroraBoundaryLandscape")
 check(h.triangles==2316 and h.forest_count==24 and h.city_count==8 and h.get_child_count()==4,"exact four visual horizon sectors")
 var observed:=0
 for sector in h.get_children():
  check(sector is MeshInstance3D and sector.mesh.get_surface_count()==1 and sector.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and sector.get_child_count()==0,"visual-only one surface sector")
  observed+=sector.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()/3
 check(observed==2316,"actual triangle budget")
 for row in [["West",Vector3(-24,1,17),Vector3(.14,4,76.14),Vector3(-22,2.8,17),Vector3(-26,2.8,17)],["East",Vector3(24,1,4.5),Vector3(.14,4,51.14),Vector3(22,2.8,17),Vector3(26,2.8,17)],["North",Vector3(0,1,-21),Vector3(48.14,4,.14),Vector3(0,2.8,-19),Vector3(0,2.8,-23)],["South",Vector3(0,1,55),Vector3(48.14,4,.14),Vector3(0,2.8,53),Vector3(0,2.8,57)],["PocketNorth",Vector3(34,1,30),Vector3(20.14,4,.14),Vector3(34,2.8,32),Vector3(34,2.8,28)],["PocketEast",Vector3(44,1,42.5),Vector3(.14,4,25.14),Vector3(42,2.8,42.5),Vector3(46,2.8,42.5)],["PocketSouth",Vector3(34,1,55),Vector3(20.14,4,.14),Vector3(34,2.8,53),Vector3(34,2.8,57)]]:
  var wall=m.world.get_node("DistrictBoundary"+row[0])
  check(wall is StaticBody3D and wall.position.is_equal_approx(row[1]) and wall.get_child_count()==1 and wall.get_child(0).shape.size.is_equal_approx(row[2]) and wall.collision_layer==1 and wall.collision_mask==2,"exact expanded perimeter collisions, opaque meshes removed")
  var hit=m.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(row[3],row[4],1))
  print("ray ",row[0],": ",hit.get("collider")," expected ",wall)
  check(hit.get("collider")==wall,"real physics ray hits expected boundary")
 var opening=m.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(22,2.8,42),Vector3(26,2.8,42),1))
 check(opening.is_empty(),"old east seam open at z42")
 check(m.expansion.legacy_ground_faces==14484 and m.expansion.ground_faces==15844,"old terrain budget and pocket preserved")
 var w=m.weather
 w.set_process(false);w.apply_phase(0)
 check(w.puddle_count==6 and not w._puddles.visible,"six dry hidden puddles")
 var rain=w._rain
 check(rain.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==12 and rain.particle_flag_align_y and rain.direction.y<-.9 and rain.direction.x>.2,"actual slanted tapered 4 triangle emitter")
 check(is_equal_approx(rain.scale_amount_min,.68) and is_equal_approx(rain.scale_amount_max,1.32),"actual variable precipitation scale")
 check(rain.amount==240 and rain.fixed_fps==24,"Equilibrado capped emission")
 var wmesh=w._puddles.mesh.surface_get_arrays(0)
 check(wmesh[Mesh.ARRAY_VERTEX].size()==648 and wmesh[Mesh.ARRAY_COLOR].size()==648 and w._puddles.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"216 triangles, single puddle mesh")
 var fade:=0
 for c in wmesh[Mesh.ARRAY_COLOR]:
  if c.a==0.0:fade+=1
 check(fade>200,"feathered edges not hard circles")
 var faces=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 for j in range(6):
  var face=faces[[178,183,188,193,198,203][j]].p
  var a:Vector3=Vector3(face[0][0],face[0][1],face[0][2]);var b:Vector3=Vector3(face[3][0],face[3][1],face[3][2])
  for k in range(j*108,(j+1)*108):
   var v:Vector3=wmesh[Mesh.ARRAY_VERTEX][k]
   var t:float=(v.z-a.z)/(b.z-a.z)
   var left:=lerpf(a.x,b.x,t);var right:=left+6.8
   check(t>=0.0 and t<=1.0 and v.x>=left and v.x<=right and absf(v.y-(lerpf(a.y,b.y,t)+.008))<.000001,"puddle exactly hugs real authored road plane, never over edge")
 check(not w._soil_surface.is_empty(),"real soil material targeted")
 var soil=w._soil_surface
 w.apply_phase(38)
 check(is_equal_approx(w._rain_material.albedo_color.a,.30) and rain.visible and w._puddles.visible,"visible peak storm rain and puddles")
 for row in w._surfaces:
  check(is_equal_approx(row.mat.roughness,.35) and is_equal_approx(row.mat.metallic_specular,.50) and row.mat.albedo_color.r<row.dry_color.r*.54,"wet road targets")
 check(is_equal_approx(soil.mat.roughness,.76) and soil.mat.albedo_color.r<soil.dry_color.r*.70,"wet soil targets")
 w.apply_phase(63)
 check(not rain.emitting and w._puddles.visible,"puddles temporarily persist after rain")
 w.apply_phase(0)
 check(not w._puddles.visible and is_equal_approx(soil.mat.roughness,soil.dry_rough) and soil.mat.albedo_color==soil.dry_color and is_equal_approx(soil.mat.metallic_specular,soil.dry_spec),"exact original dry soil restored")
 for row in w._surfaces:
  check(is_equal_approx(row.mat.roughness,row.dry_rough) and row.mat.albedo_color==row.dry_color and is_equal_approx(row.mat.metallic_specular,row.dry_spec),"exact original dry pavement restored")
 print("PASS four horizon batches 2316 tris/24 trees/8 skyline shapes, seven physical perimeter rays plus open seam, 15844 ground faces; rain 4 tri at actual 240 cap/24Hz, six feathered puddles 216 tris, exact dry restoration; no FPS claim")
 quit(0)
