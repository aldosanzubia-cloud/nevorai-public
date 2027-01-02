extends SceneTree
var m
var hall
var checks:=0
var failures:=0
var minimum:=INF
func _initialize():call_deferred("run")
func ck(ok:bool,msg:String):
 checks+=1
 if not ok:failures+=1;push_error(msg)
func local_dist(p:Vector2,rect:Rect2)->float:
 var q:Vector3=hall.to_local(Vector3(p.x,0,p.y))
 var d:=Vector2(q.x,q.z)-rect.position
 return Vector2(maxf(0.,maxf(-d.x,d.x-rect.size.x)),maxf(0.,maxf(-d.y,d.y-rect.size.y))).length()
func clearance(p:Vector2)->float:
 return minf(local_dist(p,hall.PLOT),local_dist(p,hall.RAMP))
func route(points:Array,margin:float,label:String):
 for i in range(points.size()-1):
  var a:Vector2=points[i];var b:Vector2=points[i+1]
  var steps:int=ceili(a.distance_to(b)/.12)
  for j in range(steps+1):
   var p:=a.lerp(b,float(j)/maxi(steps,1))
   var d=clearance(p);minimum=minf(minimum,d-margin)
   ck(d>=margin,label+" at "+str(p)+" margin "+str(d))
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(60):await physics_frame
 hall=m.travel_hall
 if not is_instance_valid(hall):push_error("hall missing");quit(1);return
 var land=m.world.get_node("AuroraLandscape")
 for i in range(land.route_points.size()):route(land.route_points[i],1.15,"whole original trail "+str(i))
 # Original civic route full corridor, source, depot and workshop approach.
 route([Vector2(-16,3.1),Vector2(-12,2.8),Vector2(-12,-1.2)],.40,"Oren")
 route([Vector2(-12,41.3),Vector2(-16.5,41.3),Vector2(-16.5,2.8),Vector2(-12,2.8),Vector2(-12,-1.2)],.40,"Maia")
 route([Vector2(-16.4,41.3),Vector2(-16.4,3.1)],.40,"player civic walk")
 var grass=m.world.get_node("AuroraGrassTufts")
 for patch in grass.instance_points:
  for p in patch:ck(clearance(Vector2(p.x,p.z))>.40,"old grass root clearance "+str(p))
 # Solid volume check across relocated footprint and approach: old non-ground
 # collider must not intersect any sampled vertical ray. Hall RID excluded.
 var grid_count:=0
 for rect in [hall.PLOT,hall.RAMP]:
  for ix in range(ceili(rect.size.x/.18)+1):
   for iz in range(ceili(rect.size.y/.18)+1):
    var q:Vector2=rect.position+Vector2(ix*rect.size.x/ceili(rect.size.x/.18),iz*rect.size.y/ceili(rect.size.y/.18))
    var p:Vector3=hall.to_global(Vector3(q.x,0,q.y))
    var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,7,p.z),Vector3(p.x,-2,p.z),1)
    ray.exclude=[hall.solid.get_rid()]
    var result:Dictionary=m.world.get_world_3d().direct_space_state.intersect_ray(ray)
    ck(not result.is_empty() and str(result.collider.name).begins_with("ExpandedGround"),"legacy solid/ground across new lot "+str(p)+" "+str(result.get("collider")))
    grid_count+=1
 print("V69 CLEARANCE ",checks," checks min legacy route margin ",minimum,"m; old footprint ray grid samples ",grid_count," failures ",failures)
 quit(0 if failures==0 else 1)
