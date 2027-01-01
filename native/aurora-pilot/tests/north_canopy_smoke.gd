extends SceneTree
## Actual visual mesh, view-dependent LOD and physical touch approach.
var m
var checks:=0
var walked:=0.0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r;m.get_viewport().push_input(e,true)
func walk(dir:Vector2,stop:Callable):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var d:Vector2=dir*70.0*h.scale_ui
 touch(15,p,true);drag(15,p+d,d)
 check(m.move_id==15 and m.touch_move.length()>.8,"actual touch controls")
 var reached:=false
 for i in range(1100):
  var from:Vector3=m.avatar.position
  await physics_frame
  var delta:float=from.distance_to(m.avatar.position)
  check(delta<.25 and m.recovery_count==0,"continuous old path")
  walked+=delta
  if stop.call():reached=true;break
 touch(15,p+d,false);await frames(15)
 check(reached and m.avatar.is_on_floor(),"reached physical path marker")
func walk_x(x:float):
 if absf(m.avatar.position.x-x)<.2:return
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x)
func walk_z(z:float):
 if absf(m.avatar.position.z-z)<.2:return
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z)
func triangle_area(mesh:Mesh)->float:
 var a:Array=mesh.surface_get_arrays(0)
 var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
 var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
 var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
 var n:int=vs.size() if ids.is_empty() else ids.size()
 check(n%3==0 and ns.size()==vs.size(),"real mesh array count")
 var area:=0.0
 for i in range(0,n,3):
  var ia:int=i if ids.is_empty() else ids[i]
  var ib:int=i+1 if ids.is_empty() else ids[i+1]
  var ic:int=i+2 if ids.is_empty() else ids[i+2]
  var cross:Vector3=(vs[ic]-vs[ia]).cross(vs[ib]-vs[ia])
  check(cross.length()>1e-7 and ns[ia].is_finite() and absf(ns[ia].length()-1.0)<.001 and cross.normalized().dot(ns[ia])>.90,"finite real mesh normal and winding")
  if not uv.is_empty():check(uv[ia].is_finite() and uv[ia].x>=-.00001 and uv[ia].x<=1.00001 and uv[ia].y>=-.00001 and uv[ia].y<=1.00001,"card UV")
  area+=cross.length()*.5
 return area
func stem_attachments(mesh:Mesh,n:Node3D,near:bool)->void:
 var a:Array=mesh.surface_get_arrays(0)
 var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
 var target:=Vector2(.5,.85)
 var cards:int=24 if near else 12
 for card in range(cards):
  var tip:Vector3=n.LOBES[int(card/2) if near else card][1]
  var found:=false
  for i in range(card*12,card*12+12,3):
   var va:=uv[i];var b:=uv[i+1]-va;var c:=uv[i+2]-va
   var denom:=b.cross(c)
   if absf(denom)<.000001:continue
   var p:=target-va
   var u:=p.cross(c)/denom;var v:=b.cross(p)/denom
   if u<-.00001 or v<-.00001 or u+v>1.00001:continue
   var actual:=vs[i]+(vs[i+1]-vs[i])*u+(vs[i+2]-vs[i])*v
   check(actual.distance_to(tip)<.0001,"actual opaque-stem UV barycentric point contacts twig tip")
   found=true
  check(found,"stem exists in actual UV triangles")

func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://qa_north_canopy_"+str(Time.get_ticks_usec())+".save"
 root.add_child(m);await frames(40)
 var ctx=m.world.get_node("OriginalWorldContext")
 var n=m.north_canopy
 check(is_instance_valid(n) and n.name=="AuroraNorthCanopy" and ctx.removed_north_canopy_faces==6 and ctx.removed_planter_faces==20,"exact allowlist replacement after valid build")
 check(FileAccess.get_sha256("res://assets/context.json")==ctx.MARKET_CONTEXT_SHA,"pinned context untouched")
 check(n.find_children("*","MeshInstance3D",true,false).size()==2 and n.find_children("*","CollisionShape3D",true,false).is_empty() and n.find_children("*","Light3D",true,false).is_empty(),"two live mesh batches, no new physics/light")
 var near:Mesh=n.near_mesh;var far:Mesh=n.far_mesh;var twig:Mesh=n.twigs.mesh
 var mat:StandardMaterial3D=near.surface_get_material(0)
 check(near.get_surface_count()==1 and far.get_surface_count()==1 and twig.get_surface_count()==1 and far.surface_get_material(0)==mat,"single shared foliage surface for both LODs")
 check(mat.albedo_texture.resource_path=="res://assets/scans/branch-v28.png" and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and is_equal_approx(mat.alpha_scissor_threshold,.35),"original scissored texture; no blended layers")
 check(n.twigs.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and n.foliage.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no new shadow pass")
 var near_area:=triangle_area(near);var far_area:=triangle_area(far)
 triangle_area(twig)
 check(near_area<=22.90 and far_area>0 and far_area<near_area and absf(near_area-n.near_card_area)<.001 and absf(far_area-n.far_card_area)<.001,"actual leaf card geometry area ≤ original legacy six cards")
 check(n.twig_triangles+n.near_triangles<=300 and n.far_triangles<n.near_triangles,"bounded LOD triangle budget")
 stem_attachments(near,n,true);stem_attachments(far,n,false)
 var invalid=preload("res://scripts/aurora_north_canopy.gd").new()
 check(not m._north_canopy_usable(invalid),"unbuilt replacement rejects allowlist deletion")
 invalid.free()
 # Actual same scene camera/player LOD switching: camera near is sufficient,
 # entry-return hysteresis maintained in three profiles.
 for mode in range(3):
  var limits:Vector2=[Vector2(10,8),Vector2(14,11),Vector2(20,16)][mode]
  var c:=Vector3(-6.5,1.0,7.0)
  var out:=c+Vector3.RIGHT*(limits.x+1)
  var middle:=c+Vector3.RIGHT*((limits.x+limits.y)*.5)
  m.update_north_canopy(out,out,mode);check(n.foliage.mesh==far,"far beyond exit threshold")
  m.update_north_canopy(out,middle,mode);check(n.foliage.mesh==far,"far persists inside hysteresis band")
  m.update_north_canopy(out,c,mode);check(n.foliage.mesh==near,"actual nearer camera restores detail")
  m.update_north_canopy(middle,out,mode);check(n.foliage.mesh==near,"near persists inside hysteresis band")
 # User-shaped physical touch path from actual world entry to the landmark.
 m.quality.set_mode(0,false);await frames(15)
 check(n.foliage.mesh==far,"entry far on Ahorro")
 await walk_x(0)
 await walk_z(7)
 await walk_x(-5.2)
 check(n.foliage.mesh==near,"physical touch approach restores near crown")
 for mode in [1,2,0]:
  m.quality.set_mode(mode,false);await frames(10);check(n.foliage.mesh==near,"near crown preserved in each quality at approach")
 await walk_x(0)
 await walk_z(32)
 check(n.foliage.mesh==far,"physical departure returns far crown")
 check(m.pilot_state.state.credits==180 and m.pilot_state.state.xp==0 and not m.pilot_state.state.has("meteorite"),"no game/economy state changes")
 print("PASS V30 canopy ",checks," checks, ",walked,"m physical touch, ",n.twig_triangles," twig tris, near/far ",n.near_triangles,"/",n.far_triangles," leaf tris, area ",near_area,"/",far_area," m2, no device FPS")
 quit(0)
