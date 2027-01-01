extends SceneTree
var checks:=0
var m
var g
var w
var hz:=60
var max_tip:=0.0
var max_active:=0
var nonzero_samples:=0
var last_state:Dictionary
var save_path:=""
var max_writes:int=0
const POINTS_HASH="6ea0929371aca7aafb544e4d3181e6aea776a634c70fc9a8a14ba51b90285bb7"
const MESH_HASH="7c3a8fa15116a62ca4dbdd143340bd1e0af7c620fbe3820ad2d7d040347c3da3"
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int)->void:
 for i in range(n):await physics_frame
func snapshot_static()->void:
 var arr:Array=g.shared_mesh.surface_get_arrays(0)
 check(str(g.instance_points).sha256_text()==POINTS_HASH,"all 240 CPU placements byte-exact textual fingerprint V53")
 check(str([arr[Mesh.ARRAY_VERTEX],arr[Mesh.ARRAY_NORMAL],arr[Mesh.ARRAY_COLOR],arr[Mesh.ARRAY_TEX_UV]]).sha256_text()==MESH_HASH,"full baseline arrays incl positions normals colors UV unchanged")
 var mat:StandardMaterial3D=g.shared_mesh.surface_get_material(0)
 check(mat.albedo_texture.resource_path=="res://assets/terrain/aurora-grass-cluster.png" and is_equal_approx(mat.roughness,.95) and mat.metallic==0 and is_equal_approx(mat.alpha_scissor_threshold,.42) and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and mat.cull_mode==BaseMaterial3D.CULL_DISABLED and mat.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC and mat.vertex_color_use_as_albedo and mat.vertex_color_is_srgb,"exact material scissor and tint")
 check(g.find_children("*","CollisionObject3D",true,false).is_empty(),"no grass colliders")
 check(g.batches.size()==5 and g.triangle_count==4 and g.shared_mesh.get_surface_count()==1,"original 5 batches 4 tris one surface")
 for i in range(5):
  var b:MultiMeshInstance3D=g.batches[i]
  check(b.multimesh.instance_count==48 and b.multimesh.mesh==g.shared_mesh and b.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"bounded same resources and shadows")
  for j in range(48):
   var p:Vector3=g.instance_points[i][j]
   check(g.eligible(Vector2(p.x,p.z)),"unchanged path exclusions")
   var q=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.6,p-Vector3.UP*.6,1)
   var hit=m.world.get_world_3d().direct_space_state.intersect_ray(q)
   check(not hit.is_empty() and str(hit.collider.name).begins_with("ExpandedGround") and absf(hit.position.y-p.y)<.12,"same ground supports")
func oracle_transforms()->Array:
 # Replicate V53 recorded RNG ordering independently so headless tests can
 # validate transforms sent to MultiMesh despite Dummy renderer readback zeros.
 var rng:=RandomNumberGenerator.new();rng.seed=882014
 var result=[]
 var patches=[Vector2(-11,5),Vector2(9,-10),Vector2(-14,33),Vector2(-6.7,33.3),Vector2(-5,51)]
 for k in range(5):
  var center:Vector2=patches[k]
  var points:Array[Vector2]=[]
  var centers:Array[Vector2]=[]
  for attempt in range(2400):
   var p:=center+Vector2(rng.randf_range(-2.1,2.1),rng.randf_range(-2.1,2.1))
   if k==3 and not(p.x>=-7.58 and p.x<=-6.02 and p.y>=31.92 and p.y<=34.78):continue
   if not g.eligible(p):continue
   var far:=true
   for previous in centers:
    if p.distance_to(previous)<.43:far=false;break
   if not far:continue
   var group:Array[Vector2]=[]
   var r:=rng.randf_range(.105,.17)
   var angle:=rng.randf_range(0,TAU)
   for j in range(4):
    var q:=p+Vector2.from_angle(angle+TAU*float(j)/4.0)*r
    if not g.eligible(q):break
    if k==3 and not(q.x>=-7.8 and q.x<=-5.8 and q.y>=31.7 and q.y<=35.0):break
    group.append(q)
   if group.size()!=4:continue
   centers.append(p);points.append_array(group)
   if points.size()==48:break
  check(points.size()==48,"oracle expected placement count")
  var rr:Array[Transform3D]=[]
  for j in range(points.size()):
   var p:=points[j]
   var scale_:=rng.randf_range(.70,1.19)
   var basis:=Basis(Vector3.UP,rng.randf_range(0,TAU))*Basis.from_scale(Vector3(scale_,scale_,scale_))
   var pos:=Vector3(p.x,g.terrain.ground_height(p.x,p.y)+.012,p.y)
   check(pos.distance_to(g.instance_points[k][j])<.000001,"oracle original point")
   var tr:=Transform3D(basis,pos-g.batches[k].position)
   rr.append(tr)
   var _tint:=rng.randf_range(.84,1.0)
  result.append(rr)
 return result
func inspect_live(baseline:Array,require_rest:bool)->Vector2:
 var peak:=0.0
 var active:=0
 for k in range(5):
  var b:MultiMeshInstance3D=g.batches[k]
  var count:int=b.multimesh.visible_instance_count
  for j in range(48):
   var rest:Transform3D=g.rest_transforms[k][j]
   var original:Transform3D=baseline[k][j]
   var actual:Transform3D=g.current_transforms[k][j]
   check(rest.is_equal_approx(original),"cached V53 rest exact within representation")
   check(actual.origin==rest.origin and actual.basis.x==rest.basis.x and actual.basis.z==rest.basis.z and actual.basis.y.y==rest.basis.y.y,"wind keeps roots and horizontal basis and vertical scale exact")
   check(is_equal_approx(actual.basis.determinant(),rest.basis.determinant()),"volume determinant preserved; no rigid rotation of root")
   var q:Vector3=actual.basis.y-rest.basis.y
   var tip:=q.length()*.31
   check(is_finite(tip) and tip<=.31*.54*1.19+.00001,"bounded displacement and finite")
   for v in [Vector3(-.175,0,0),Vector3(.175,0,0),Vector3(-.175,.31,0),Vector3(.175,.31,0),Vector3(0,0,-.175),Vector3(0,0,.175),Vector3(0,.31,-.175),Vector3(0,.31,.175)]:
    var transformed:Vector3=actual*v
    check(b.multimesh.custom_aabb.grow(.00001).has_point(transformed),"wind-deformed mesh within conservative custom bounding box")
    if v.y==0.0:check(transformed.is_equal_approx(rest*v),"all four card bottom edge extremities anchored")
   if tip>.000001:
    active+=1
    check(g.near_flags[k] and j<count,"no far LOD or hidden instance updates")
    var dir:Vector3=w._rain.direction
    check(Vector2(q.x,q.z).dot(Vector2(dir.x,dir.z))>=-.0001,"deformation in actual rain heading")
    # CPU mirror only: headless engine cannot read back GPU transform buffer.
    if DisplayServer.get_name()!="headless":
     check(actual.is_equal_approx(b.multimesh.get_instance_transform(j)),"graphical driver MultiMesh transform matches CPU mirror")
   if require_rest:
    check(tip<=.000001,"inactive (dry/far/background) restores unbent root transform")
   peak=maxf(peak,tip)
 max_tip=maxf(max_tip,peak)
 max_active=maxi(max_active,active)
 if active>0:nonzero_samples+=1
 return Vector2(peak,active)
func run()->void:
 var arg=OS.get_cmdline_user_args()
 if arg.size()>0:hz=int(arg[0])
 m=load("res://main.tscn").instantiate()
 save_path="user://v54-qa-"+str(Time.get_ticks_usec())+".save"
 m.local_save_test_path=save_path
 root.add_child(m)
 await frames(hz)
 g=m.world.get_node("AuroraGrassTufts")
 w=m.weather
 snapshot_static()
 var baseline=oracle_transforms()
 w.set_process(false)
 g.set_process(false)
 last_state=m.pilot_state.state.duplicate(true)
 var save_bytes=FileAccess.get_file_as_bytes(save_path)
 # Set avatar local position in test fixture, not an actual travel claim.
 m.avatar.position=Vector3(-11,m.avatar.position.y,5)
 g.apply_mode()
 for mode in range(3):
  m.quality.set_mode(mode,false)
  g.apply_mode()
  check(g.near_flags[0],"explicit controlled near fixture")
  for phase in [0.0,16.0,24.5,36.0,54.0,72.0]:
   w.apply_phase(phase)
   var strength:float=w.rain_strength
   var expected:Vector2=Vector2(w._rain.direction.x,w._rain.direction.z).normalized()*lerpf(.04,.54,strength)
   check(w.foliage_wind().distance_to(expected)<.000001,"wind derived from actual weather and emitter heading")
   var peak:=0.0
   var writes_before:int=g.wind_writes
   var updates_before:int=g.wind_updates
   for n in range(hz*2):
    g.update_wind(1.0/hz)
    if g.wind_updates>updates_before and (n%maxi(1,hz/10)==0 or n==hz*2-1):
     var sample=inspect_live(baseline,false)
     peak=maxf(peak,sample.x)
   print("QUALITY ",mode," PHASE ",phase," RAIN ",strength," TIP ",peak," WRITES ",g.wind_writes-writes_before," UPDATES ",g.wind_updates-updates_before)
   var tick_budget:int=[10,15,20][mode]*2+2
   check(g.wind_updates-updates_before<=tick_budget and g.wind_updates-updates_before>=tick_budget-4,"bounded per-mode tick rate")
   check(g.wind_writes-writes_before<=tick_budget*5*g.NEAR_COUNTS[mode]+240,"bounded write rate")
   if phase==36.0:check(peak>.01,"storm deformation visibly nonzero")
   if phase==0.0 or phase==72.0:check(peak>.002 and peak<.015,"dry gentle breeze")
  # Long-frame clamp: 10 seconds of interrupted presentation cannot catch up
  # with a burst; a single call may only issue one bounded near pass.
  var trap:int=g.wind_updates
  g.update_wind(10.0)
  check(g.wind_updates-trap<=1,"no catch-up ticks in one long frame")
  # Pause/resume and clear while paused: no per-tick work.
  w.apply_phase(36.0)
  for i in range(hz):g.update_wind(1.0/hz)
  check(inspect_live(baseline,false).x>.01,"storm before lifecycle test")
  g.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
  var wp:int=g.wind_writes
  var up:int=g.wind_updates
  for i in range(hz):g.update_wind(1.0/hz)
  check(g.wind_writes==wp and g.wind_updates==up,"suspended no active writes or ticks")
  g.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
  var wp2:int=g.wind_writes
  var up2:int=g.wind_updates
  paused=true
  for i in range(hz):g.update_wind(1.0/hz)
  check(g.wind_writes==wp2 and g.wind_updates==up2,"paused scene tree no active writes or ticks")
  paused=false
  var original_dir:Vector3=w._rain.direction
  w._rain.direction=Vector3.DOWN
  check(w.foliage_wind()==Vector2.ZERO,"no horizontal direction => no wind")
  for i in range(hz):g.update_wind(1.0/hz)
  inspect_live(baseline,true)
  w._rain.direction=original_dir
 # Explicit downgrade while suspended: no renderer mutations while paused,
 # then next tick must clear hidden transforms and obey the low count.
 w.apply_phase(36.0)
 m.quality.set_mode(2,false)
 g.apply_mode()
 for i in range(hz):g.update_wind(1.0/hz)
 check(inspect_live(baseline,false).y>=48,"high profile animates all 48 near cards")
 g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 var before_low:int=g.wind_writes
 m.quality.set_mode(0,false)
 g.apply_mode()
 for i in range(hz):g.update_wind(1.0/hz)
 check(g.wind_writes==before_low,"no renderer mutations during suspended profile downgrade")
 g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 for i in range(hz):g.update_wind(1.0/hz)
 check(g.batches[0].multimesh.visible_instance_count==12,"downgrade restores low count")
 for j in range(12,48):
  check(g.current_transforms[0][j].is_equal_approx(baseline[0][j]),"previously near but now hidden restored")
 inspect_live(baseline,false)
 # No climate node: restore only by explicit state contract; absent climate
 # must never start a fabricated wind stream.
 var climate:Node=g.climate
 g.climate=null
 var no_w:int=g.wind_writes
 var no_u:int=g.wind_updates
 for i in range(hz):g.update_wind(1.0/hz)
 check(no_w==g.wind_writes and no_u==g.wind_updates,"missing source is fail-closed")
 g.climate=climate
 # Far departure, storm again: previous bent patches restore without moving origin.
 w.apply_phase(36.0)
 m.avatar.position=Vector3(12,m.avatar.position.y,-15)
 g.apply_mode()
 for i in range(hz):g.update_wind(1.0/hz)
 check(not g.near_flags[0],"original patch no longer near")
 for j in range(48):
  check(g.current_transforms[0][j].is_equal_approx(baseline[0][j]),"departed patch fully reset")
 snapshot_static()
 check(m.pilot_state.state==last_state and FileAccess.get_file_as_bytes(save_path)==save_bytes,"visual wind operations never touch state or save bytes")
 print("PASS independent wind ",hz,"Hz ",checks," checks, max tip ",max_tip,"m / max active ",max_active," / nonzero samples ",nonzero_samples,"; no GPU/FPS claim")
 quit(0)
