extends SceneTree
## Independent V42 preservation and V43 physical expansion proof.
const OLD_HASH:Dictionary={
 "ExpandedGround":"f958b5eadaafd137389ab6f494a6bfd6a60c2ace7f3aa7c83e94e471ca1de700",
 "ExpandedGroundNorth":"d42770152e28d20aba1209d4f60219d1194416a345d75b55af1685a49ed9ddac",
 "ExpandedGroundSouth":"c0893cbd4b9de553cd6e72a2b6e967c414d4c483047de28234aa3f00ad1e60be",
 "ExpandedGroundWest":"c1d7dbf9b2284508c4c019b3d94a492b1d89318688cb517bee624e209bebd28d",
 "ExpandedGroundEast":"29acf3935de4a766d539983a27dc23586a59855bae85ba27397a25e3fe7572ba",
}
const OLD_HEIGHT:="ed4ee5b0314f90912e268ca85540335f4f16f0b30088896c06f5b860f365e03e"
const OLD_CRATER:="4f448bdc782e502b0686d57fe79f9bb54a0cbab0b4f7deb081037b153bcb6099"
var m:Node3D
var checks:=0
var failures:=0
var hz:=60
var traveled:=0.0
var probes:=0
var path:=""
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and args[0] in ["30","60"]:hz=int(args[0])
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  failures+=1
  push_error(msg)
func frames(n:int):
 for i in range(n):await physics_frame
func fingerprint(data:Variant)->String:
 return var_to_bytes(data).hex_encode().sha256_text()
func seam(f:PackedVector3Array,lo:float,hi:float)->Array:
 var unique:Dictionary={}
 for v:Vector3 in f:
  if v.x==24.0 and v.z>=lo-.000001 and v.z<=hi+.000001:unique[Vector2(v.z,v.y)]=true
 var result:=unique.keys()
 result.sort()
 return result
func ray(a:Vector3,b:Vector3)->Dictionary:
 return m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))
# Preserve V43's 1911 original collision probes even where new civic floors/roof now
# occupy the airspace; test the underlying pocket separately from station collisions.
func terrain_ray(a:Vector3,b:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(a,b,1)
 var excluded:Array[RID]=[]
 if is_instance_valid(m.police_foundation):
  for body:Node in m.police_foundation.find_children("*","StaticBody3D",true,false):excluded.append(body.get_rid())
 q.exclude=excluded
 return m.get_world_3d().direct_space_state.intersect_ray(q)
func name_hit(a:Vector3,b:Vector3)->String:
 var r:=ray(a,b)
 return "" if r.is_empty() else str(r.collider.name)
func clip_polygon(p:Array,axis:int,limit:float,sign_:float)->Array:
 var out:Array=[]
 if p.is_empty():return out
 for i in range(p.size()):
  var a:Vector2=p[i];var b:Vector2=p[(i+1)%p.size()]
  var da:float=sign_*(a[axis]-limit);var db:float=sign_*(b[axis]-limit)
  if da>=0:out.append(a)
  if (da>=0)!=(db>=0):out.append(a.lerp(b,da/(da-db)))
 return out
func covered_area(a:Vector3,b:Vector3,c:Vector3)->float:
 var p:Array=[Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)]
 for limit in [[0,23.7,1.0],[0,43.7,-1.0],[1,30.3,1.0],[1,54.7,-1.0]]:
  p=clip_polygon(p,limit[0],limit[1],limit[2])
 if p.size()<3:return 0.0
 var area:=0.0
 for i in range(1,p.size()-1):
  area+=absf((p[i]-p[0]).cross(p[i+1]-p[0]))*.5
 return area
func structural():
 var expansion=m.expansion
 check(expansion.matched_context and expansion.core_ground_faces==4680 and expansion.legacy_ground_faces==14484 and expansion.ground_faces==15844,"legacy and new ground exact face counts")
 for n:String in OLD_HASH:
  var b:StaticBody3D=expansion.get_node(n)
  check(b.position==Vector3.ZERO and b.collision_layer==1 and b.collision_mask==2,"old transform and physical layer "+n)
  var col:CollisionShape3D=b.get_child(0)
  check(col.position==Vector3.ZERO and col.shape.backface_collision and fingerprint(col.shape.get_faces())==OLD_HASH[n],"byte exact old ground "+n)
 var samples:=PackedFloat64Array()
 for x in range(-48,49):
  for z in range(-42,111):samples.append(expansion.ground_height(x*.5,z*.5))
 check(samples.size()==14841 and fingerprint(samples)==OLD_HEIGHT,"14,841 old half-meter terrain samples exactly unchanged")
 var crater:Dictionary=expansion.prepare_meteorite()
 check(not crater.is_empty() and fingerprint(crater.replacement.get_faces())==OLD_CRATER,"old meteorite shape exact")
 var pocket:StaticBody3D=expansion.get_node("ExpandedGroundEastPocket")
 var shape:ConcavePolygonShape3D=pocket.get_child(0).shape
 var f:PackedVector3Array=shape.get_faces()
 check(pocket.position==Vector3.ZERO and pocket.collision_layer==1 and pocket.collision_mask==2 and shape.backface_collision and f.size()==4080,"new actual 1360-triangle walkable collider")
 var old_e:PackedVector3Array=expansion.get_node("ExpandedGroundEast").get_child(0).shape.get_faces()
 var old_s:PackedVector3Array=expansion.get_node("ExpandedGroundSouth").get_child(0).shape.get_faces()
 check(seam(f,30.,39.)==seam(old_e,30.,39.) and seam(f,30.,39.).size()==19,"old east edge 19 half-meter vertices exact")
 check(seam(f,39.,55.)==seam(old_s,39.,55.) and seam(f,39.,55.).size()==17,"old south edge 17 meter vertices exact")
 var mn:=Vector3(INF,INF,INF);var mx:=Vector3(-INF,-INF,-INF);var area:=0.0
 for i in range(0,f.size(),3):
  var a:Vector3=f[i];var b:Vector3=f[i+1];var c:Vector3=f[i+2]
  for v in [a,b,c]:
   check(v.is_finite() and v.x>=24.0 and v.x<=44.0 and v.z>=30.0 and v.z<=55.0,"finite vertex in pocket")
   mn=mn.min(v);mx=mx.max(v)
  var normal:Vector3=(c-a).cross(b-a).normalized()
  check(normal.y>.95,"every pocket triangle gentle upward slope")
  area+=absf(Vector2(b.x-a.x,b.z-a.z).cross(Vector2(c.x-a.x,c.z-a.z)))*.5
 check(mn.x==24.0 and mx.x==44.0 and mn.z==30.0 and mx.z==55.0 and is_equal_approx(area,500.),"exact new projected 500m2")
 print("POCKET range ",mn," .. ",mx," area ",area)
 # Vertical physical probes, sampled interior, seam strips and new corners.
 for x in range(49,88):
  for z in range(61,110):
   var p:=Vector2(x*.5,z*.5)
   var hit:=terrain_ray(Vector3(p.x,2.5,p.y),Vector3(p.x,-2.,p.y))
   check(not hit.is_empty() and hit.collider==pocket,"unbroken new physical floor "+str(p))
   probes+=1
   if not hit.is_empty():check(absf(hit.position.y-expansion.ground_height(p.x,p.y))<.06,"physical vs authored height "+str(p))
 for z in range(61,110):
  for x in [23.98,24.0,24.02]:
   var hit:=ray(Vector3(x,2.5,z*.5),Vector3(x,-2.,z*.5))
   check(not hit.is_empty() and str(hit.collider.name).begins_with("ExpandedGround"),"vertical seam support")
 # Physical rays prove openings and closed perimeter despite hidden boxes.
 for z in range(-20,30):
  check(name_hit(Vector3(23.7,1.5,z),Vector3(24.3,1.5,z))=="DistrictBoundaryEast","old east wall unchanged below opening")
 for z in range(31,55):
  check(name_hit(Vector3(23.7,1.5,z),Vector3(24.3,1.5,z))=="","unblocked old east seam")
  check(name_hit(Vector3(43.7,1.5,z),Vector3(44.3,1.5,z))=="DistrictBoundaryPocketEast","new east wall continuous")
 for x in range(25,44):
  check(name_hit(Vector3(x,1.5,30.3),Vector3(x,1.5,29.7))=="DistrictBoundaryPocketNorth","new north wall continuous")
  check(name_hit(Vector3(x,1.5,54.7),Vector3(x,1.5,55.3))=="DistrictBoundaryPocketSouth","new south wall continuous")
 check(m.world.get_node("DistrictBoundaryWest").position==Vector3(-24,1,17) and m.world.get_node("DistrictBoundaryWest").get_child(0).shape.size.is_equal_approx(Vector3(.14,4,76.14)),"exact west wall")
 check(m.world.get_node("DistrictBoundaryNorth").position==Vector3(0,1,-21) and m.world.get_node("DistrictBoundaryNorth").get_child(0).shape.size.is_equal_approx(Vector3(48.14,4,.14)),"exact north wall")
 check(m.world.get_node("DistrictBoundarySouth").position==Vector3(0,1,55) and m.world.get_node("DistrictBoundarySouth").get_child(0).shape.size.is_equal_approx(Vector3(48.14,4,.14)),"exact old south wall")
 var horizon:Node3D=m.world.get_node("AuroraBoundaryLandscape")
 check(horizon.find_children("*","CollisionShape3D",true,false).is_empty() and horizon.find_children("*","Light3D",true,false).is_empty(),"horizon presentation only")
 var overlap:=0.0
 for mi:MeshInstance3D in horizon.find_children("*","MeshInstance3D",true,false):
  check(mi.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no new horizon shadows")
  for i in range(mi.mesh.get_surface_count()):
   var arr:Array=mi.mesh.surface_get_arrays(i)
   var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
   var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var size:=idx.size() if not idx.is_empty() else vs.size()
   for j in range(0,size,3):
    var a:Vector3=mi.global_transform*vs[idx[j] if not idx.is_empty() else j]
    var b:Vector3=mi.global_transform*vs[idx[j+1] if not idx.is_empty() else j+1]
    var c:Vector3=mi.global_transform*vs[idx[j+2] if not idx.is_empty() else j+2]
    overlap+=covered_area(a,b,c)
 check(overlap<.00001,"no horizon triangles overlap traversable pocket or seam interior: "+str(overlap))
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func walk(axis:int,target:float):
 var start:Vector3=m.avatar.position
 if absf(start[axis]-target)<.2:return
 var sign_:float=signf(target-start[axis])
 var dir:=Vector2(0,-sign_) if axis==0 else Vector2(sign_,0)
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var delta:Vector2=dir*70.0*h.scale_ui
 touch(72,p,true);drag(72,p+delta,delta)
 check(m.move_id==72 and m.touch_move.length()>.8,"actual touch joystick")
 var got:=false
 for i in range(hz*20):
  var prev:Vector3=m.avatar.position
  await physics_frame
  var now:Vector3=m.avatar.position
  var d:=prev.distance_to(now)
  traveled+=d
  check(d<.25 and now.y>-.9 and m.recovery_count==0,"continuous walk, no recovery")
  if sign_*(now[axis]-target)>=0.0:got=true;break
 touch(72,p+delta,false);await frames(ceili(hz*.2))
 print("MILESTONE ",m.avatar.position)
 check(got and m.avatar.is_on_floor() and m.move_id<0,"grounded milestone "+str(target))
func load_world():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path=path
 root.add_child(m);await frames(hz)
 m.weather.set_process(false);m.weather.apply_phase(0)
func run():
 path="user://v43-independent-"+str(Time.get_ticks_usec())+".save"
 await load_world()
 structural()
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(saved,m.pilot_state.validate_snapshot),"synthetic old save written before route")
 var bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
 check(bytes.size()>0,"existing save fixture")
 m.free()
 await load_world()
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==bytes,"load-only legacy save byte identical")
 await walk(0,0.0)
 await walk(2,49.0)
 await walk(0,43.5)
 await walk(2,53.6)
 await walk(0,26.0)
 await walk(2,33.0)
 await walk(0,24.6)
 await walk(2,49.0)
 await walk(0,0.0)
 check(m.recovery_count==0 and m.avatar.is_on_floor(),"round trip real main controls")
 check(m.pilot_state.state.schema_version==saved.schema_version and m.pilot_state.state.credits==saved.credits and m.pilot_state.state.xp==saved.xp,"exploration has no reward or schema change")
 # The old Sair NPC still trades and rests autonomously during the route.
 # That transaction is expected; the expansion must not mutate any other key.
 var after:Dictionary=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.validate_snapshot(after),"natural evolved save semantically valid")
 for key:Variant in saved:
  if key not in ["local_market_stock","residents"]:check(after.get(key)==saved[key],"unchanged legacy state field "+str(key))
 check(after.keys().size()==saved.keys().size(),"no new save schema keys")
 var resident:Dictionary=after.residents["0-0:street:0"]
 check(resident.goal=="rest" and resident.funds==27 and resident.supply==52 and resident.revision==2 and not resident.met,"old Sair autonomous trade and rest complete")
 check(is_equal_approx(after.local_market_stock,80.-.01625),"natural Sair-only stock change")
 var final_bytes:=FileAccess.get_file_as_bytes(path)
 check(final_bytes.size()>0,"evolved state persisted")
 m.free()
 await load_world()
 check(m.pilot_state.state==after and FileAccess.get_file_as_bytes(path)==final_bytes,"evolved legacy save byte exact on reload")
 check(fingerprint(m.expansion.get_node("ExpandedGroundNorth").get_child(0).shape.get_faces())==OLD_HASH.ExpandedGroundNorth,"old north before impact")
 var crater:Dictionary=m.expansion.prepare_meteorite()
 check(not crater.is_empty() and m.expansion.install_meteorite(crater),"existing meteorite physical install")
 await frames(2)
 check(fingerprint(m.expansion.get_node("ExpandedGroundNorth").get_child(0).shape.get_faces())==OLD_CRATER,"old crater actual installed mesh byte exact")
 check(m.expansion.get_node("ExpandedGroundEastPocket").get_child(0).shape.get_faces().size()==4080,"new pocket unmodified by crater")
 print("PASS independent V43 east pocket: ",hz," Hz, ",checks," checks, ",failures," failures; ",traveled," m actual main touch; ",probes," floor rays; no handset FPS")
 quit(1 if failures else 0)
