extends SceneTree
## Pre-art parcel verification on exact unchanged V72, including legacy
## route margins, all grass roots, non-ground ray grid and actual walk.
const PLOT:=Rect2(11.2,49.9,4.0,4.8)
const RAMP:=Rect2(15.2,51.1,2.6,2.4)
var m
var checks:=0
var errors:=0
var walked:=0.
var min_clear:=INF
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:errors+=1;push_error(msg)
func distance_rect(q:Vector2,r:Rect2)->float:
 var d:=q-r.position
 return Vector2(maxf(0.,maxf(-d.x,d.x-r.size.x)),maxf(0.,maxf(-d.y,d.y-r.size.y))).length()
func clear(q:Vector2)->float:return minf(distance_rect(q,PLOT),distance_rect(q,RAMP))
func route(points:Array,margin:float,label:String):
 if points.size()<2:return
 for i in range(points.size()-1):
  var a:Vector2=points[i];var b:Vector2=points[i+1]
  var steps:int=maxi(1,ceili(a.distance_to(b)/.12))
  for j in range(steps+1):
   var p:=a.lerp(b,float(j)/steps);var d:=clear(p)
   min_clear=minf(min_clear,d-margin)
   check(d>=margin,label+" "+str(p)+" clearance "+str(d))
func visual_check(n:Node):
 if n==m.harvest_house:return
 if n is MeshInstance3D and n.is_visible_in_tree() and n.mesh!=null:
  var path:String=str(n.get_path())
  # Ignore known ground/terrain receivers; physical support checked by ray.
  if not ("Context_earth" in path or "Context_asphalt" in path or "Context_marketpaving" in path or "Context_paving" in path or "Terrain" in path or "Ground" in path or "TrailAndCompass" in path):
   for i in range(n.mesh.get_surface_count()):
    var a:Array=n.mesh.surface_get_arrays(i)
    if a.size()==0 or a[Mesh.ARRAY_VERTEX]==null:continue
    var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var inds:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
    if inds.is_empty():
     inds.resize(vs.size())
     for j in range(inds.size()):inds[j]=j
    for j in range(0,inds.size()-2,3):
     var va:Vector3=n.global_transform*vs[inds[j]];var vb:Vector3=n.global_transform*vs[inds[j+1]];var vc:Vector3=n.global_transform*vs[inds[j+2]]
     # Existing visual geometry not ground, above a sampled terrain height.
     var lo:=Vector2(minf(va.x,minf(vb.x,vc.x)),minf(va.z,minf(vb.z,vc.z)))
     var hi:=Vector2(maxf(va.x,maxf(vb.x,vc.x)),maxf(va.z,maxf(vb.z,vc.z)))
     var r:=Rect2(lo,hi-lo)
     if not (PLOT.grow(.15).intersects(r,true) or RAMP.grow(.15).intersects(r,true)):continue
     if maxf(va.y,maxf(vb.y,vc.y))<.35:continue
     var overlap:=false
     for q in [Vector2(va.x,va.z),Vector2(vb.x,vb.z),Vector2(vc.x,vc.z)]:
      if PLOT.grow(.15).has_point(q) or RAMP.grow(.15).has_point(q):overlap=true
     for e in [[Vector2(va.x,va.z),Vector2(vb.x,vb.z)],[Vector2(vb.x,vb.z),Vector2(vc.x,vc.z)],[Vector2(vc.x,vc.z),Vector2(va.x,va.z)]]:
      for k in range(11):
       if clear(e[0].lerp(e[1],float(k)/10.))<.15:overlap=true
     if overlap:check(false,"legacy visible triangle "+path+" "+str(r))
 for c in n.get_children():visual_check(c)
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(60):await physics_frame
 m.weather.set_process(false);m.weather.apply_phase(0)
 check(is_instance_valid(m.harvest_house) and m.harvest_house.enabled,"new physical house enabled")
 var land=m.world.get_node("AuroraLandscape")
 for i in range(land.route_points.size()):route(land.route_points[i],1.15,"legacy trail "+str(i))
 route([Vector2(-16,3.1),Vector2(-12,2.8),Vector2(-12,-1.2)],.40,"Oren")
 route([Vector2(-12,41.3),Vector2(-16.5,41.3),Vector2(-16.5,2.8),Vector2(-12,2.8),Vector2(-12,-1.2)],.40,"Maia")
 route([Vector2(-16.4,41.3),Vector2(-16.4,3.1)],.40,"civic player walk")
 for n in m.inhabitants.members:
  var pts:Array=n.stations.duplicate();pts.append(pts[0]);route(pts,.55,n.citizen_name)
 for n in m.plaza_life.members:
  var pts:Array=n.route.duplicate();pts.append(pts[0]);route(pts,.55,n.name)
 for w in m.travel_staff:
  var pts:Array=[]
  for p:Vector3 in w.posts:pts.append(Vector2(p.x,p.z))
  route(pts,.55,w.citizen_name)
 for animal in m.luxids:route(animal.path,.55,animal.name)
 # Other live service/civic paths, including all dispatcher branches.
 route([m.resident.HOME,m.resident.BUY_AT],.80,"Sair original market route")
 route([m.emergency.HOME,m.emergency.TURN,m.emergency.CLINIC],.65,"Nara clinic route")
 route([m.emergency.HOME,m.emergency.TURN,m.emergency.SOUTH_TURN,m.emergency.SOUTH],.65,"Nara south route")
 route([Vector2(-1.8,31.5),Vector2(-1.8,37.4),Vector2(-1.8,41.0)],1.65,"ambulance route + turning length")
 if is_instance_valid(m.weather_observer):
  var a:Vector3=m.observatory.to_global(m.weather_observer.POST)
  var b:Vector3=m.observatory.to_global(m.weather_observer.SIDE)
  route([Vector2(a.x,a.z),Vector2(b.x,b.z)],.55,"observer route")
 if is_instance_valid(m.police_officer):
  var points:Array=[]
  for local in [m.police_officer.POST,m.police_officer.SIDE,m.police_officer.CITIZEN]:
   var p:Vector3=m.police_station.to_global(local);points.append(Vector2(p.x,p.z))
  route(points,.55,"police service route")
 route([Vector2(-12.8,47.0),Vector2(-16.0,44.3),Vector2(-20.0,48.0),Vector2(-20.0,51.9)],1.4,"old defense locations")
 route([Vector2(-23.3,49.6),Vector2(-23.3,53.5),Vector2(-22.25,53)],.65,"old recovery route")
 route([Vector2(-12.0,51.0),Vector2(-12.8,53.0),Vector2(-15.2,52.8)],.65,"old support route")
 route([Vector2(-6,-12),Vector2(-10.5,-15),Vector2(-8,-17.5),Vector2(-4.5,-15)],.8,"old resonance route")
 route([Vector2(-12,41.3),Vector2(-8.0,43.2),Vector2(-6.5,46.65),Vector2(-6.5,49.0)],.65,"commission contractor route")
 for p:Vector2 in [Vector2(-3.25,28.85),Vector2(-3.65,23),Vector2(-15,19),Vector2(17,8),Vector2(20,-12),Vector2(14.9,-12),Vector2(-13.5,14),Vector2(15,29),Vector2(-14.1,36.5),Vector2(15,-9),Vector2(-3.8,12.2),Vector2(7.35,13),Vector2(8.65,33.3),Vector2(-2,26)]:
  check(clear(p)>2.0,"legacy mission/resource radius "+str(p))
 var grass=m.world.get_node("AuroraGrassTufts")
 for patch in grass.instance_points:
  for p in patch:check(clear(Vector2(p.x,p.z))>.40,"grass root "+str(p))
 # R2 regression: all historical z49 through corridor, including the east rover reach.
 # This omitted corridor was the R1 blocker. No weakening of prior margins.
 route([Vector2(-11.7,49.0),Vector2(0,49.0),Vector2(15.5,49.0),Vector2(35,49.0)],.65,"historical z49 escort/plaza/incursion/recovery/resonance/rover")
 for x in range(0,36):
  check(not m.harvest_house.covered(Vector3(x,m.expansion.ground_height(x,49.0),49.0)),"old open z49 remains outside new shelter")
 # Combined V75: retain exact V74 flora and V73 transit; check both new habitat spans.
 var grove=m.world.get_node("AuroraHorizonVegetation")
 check(grove.plant_records.size()==27,"all prior plants retained")
 for record in grove.plant_records:
  var box:AABB=record.aabb
  var footprint:=Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
  check(not PLOT.grow(.5).intersects(footprint,true) and not RAMP.grow(.5).intersects(footprint,true),"prior grove bounds outside house")
  check(not Rect2(-15,24,7,10).grow(.8).intersects(footprint,true),"prior grove bounds outside animal reserve")
 route([Vector2(-16.35,-10.4),Vector2(-16.35,1.4)],2.0,"V73 actual civil shuttle strip")
 check(m.velarias.size()==2 and m.harvest_staff.size()==2,"both life additions available")
 for bird in m.velarias:
  check(clear(bird.roost)>bird.radius.length()+.80,"bird bounded habitat outside house")
 # Protected areas beyond route centerlines (fauna field, rover, transit).
 check(not PLOT.grow(.5).intersects(Rect2(-15,24,7,10)) and not RAMP.grow(.5).intersects(Rect2(-15,24,7,10)),"fauna reserve")
 check(not PLOT.grow(.5).intersects(Rect2(-17.4,-10.4,3.2,11.8)) and not RAMP.grow(.5).intersects(Rect2(-17.4,-10.4,3.2,11.8)),"transit reserve")
 check(not PLOT.grow(.5).intersects(Rect2(25.65,31.65,16.70,21.70)),"rover zone")
 var min_h:=INF;var max_h:=-INF;var grid:=0
 for rect:Rect2 in [PLOT.grow(.15),RAMP.grow(.15)]:
  for ix in range(ceili(rect.size.x/.16)+1):
   for iz in range(ceili(rect.size.y/.16)+1):
    var p:Vector2=rect.position+Vector2(ix*rect.size.x/ceili(rect.size.x/.16),iz*rect.size.y/ceili(rect.size.y/.16))
    var h:float=m.expansion.ground_height(p.x,p.y)
    min_h=minf(min_h,h);max_h=maxf(max_h,h)
    var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,7,p.y),Vector3(p.x,-2,p.y),1)
    ray.exclude=[m.harvest_house.solid.get_rid()]
    var result:Dictionary=m.world.get_world_3d().direct_space_state.intersect_ray(ray)
    check(not result.is_empty() and str(result.collider.name).begins_with("ExpandedGround"),"old non-ground collider "+str(p)+" "+str(result.get("collider")))
    if not result.is_empty():check(absf(result.position.y-h)<.07,"matched authored ground "+str(p))
    grid+=1
 print("PRE-ART grid ",grid," ground min/max ",min_h," / ",max_h," minimum route clearance beyond margin ",min_clear)
 visual_check(m.world)
 print("V74 LEGACY CLEARANCE ",checks," checks ",errors," failures; old ray/visual geometry, paths, grass and reserve clear")
 root.remove_child(m);m.free();quit(0 if errors==0 else 1)
