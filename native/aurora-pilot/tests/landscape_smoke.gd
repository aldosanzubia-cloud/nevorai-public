extends SceneTree
func check(v:bool,msg:String)->void:
 if not v:
  push_error(msg);quit(1);assert(v,msg)
func _initialize()->void:call_deferred("run")
func run()->void:
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(30):await physics_frame
 var landscape=m.world.get_node("AuroraLandscape")
 check(landscape!=null,"landscape present from real entry scene")
 var mesh=landscape.get_node("AuroraTrailAndCompass")
 check(mesh.mesh.get_surface_count()==2,"opaque stone and artwork batched surfaces")
 check(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no extra shadow pass")
 check(landscape.find_children("*","CollisionObject3D",true,false).is_empty(),"no new collisions")
 check(landscape.route_points.size()==6 and landscape.route_length>120.0,"actual connected district route lengths")
 check(landscape.triangle_count<1800,"mobile base geometry cap")
 var maximum_error:=0.0
 var misses:=0
 for v:Vector3 in landscape.samples:
  check(v.x>=-24 and v.x<=24 and v.z>=-21 and v.z<=55,"paths inside map")
  check(not(v.x>-8 and v.x<14.5 and v.z>13 and v.z<39),"old core clear")
  var q=PhysicsRayQueryParameters3D.create(v+Vector3.UP*.8,v-Vector3.UP*.8,1)
  var hits=m.world.get_world_3d().direct_space_state.intersect_ray(q)
  if hits.is_empty():misses+=1;continue
  var body=hits.collider
  # Only compare ground, not existing bench/furniture.
  if not str(body.name).begins_with("ExpandedGround"):continue
  maximum_error=maxf(maximum_error,absf(v.y-hits.position.y))
 check(misses==0 and maximum_error<.12,"path conforms to physical ground")
 print("PASS landscape: ",landscape.route_length," m centerline, ",landscape.triangle_count," base triangles, one mesh/two surfaces, ",landscape.samples.size()," vertex samples. Maximum physical ground offset ",maximum_error," m. No collisions, all outside old core.")
 quit(0)
