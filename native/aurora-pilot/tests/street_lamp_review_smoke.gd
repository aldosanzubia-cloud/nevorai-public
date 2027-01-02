extends SceneTree
## Independent V41 lamp regression. Baseline captured directly from
## unmodified V40 actual loaded native scene. Exact array streams consist of
## per-triangle positions, normals, UV, colors and tangents. For retained
## hashes we subtract only triangles sourced from original faces 781–864.
const BASELINE:Dictionary={
 "Context_<null>_1_0": ["e8872a337ee55c51c908adf7a82f316d75f79dd5c0fe5ff0a243fe5ff37b20bc","e8872a337ee55c51c908adf7a82f316d75f79dd5c0fe5ff0a243fe5ff37b20bc",247,0],
 "Context_asphalt_1_0": ["7499377a91cf6eac0c26cff3466508abdad6db01a4ef278cbb55892cdeebb938","7499377a91cf6eac0c26cff3466508abdad6db01a4ef278cbb55892cdeebb938",23,0],
 "Context_bark_1_0": ["986804769977158b3dc501d09823812f39ea14a3056299eeaa15f94122843402","986804769977158b3dc501d09823812f39ea14a3056299eeaa15f94122843402",453,0],
 "Context_cloth_1_0": ["048291fe3669da5edc802100bb2125b584d10145114eb187c57e7f45b6e2f18e","048291fe3669da5edc802100bb2125b584d10145114eb187c57e7f45b6e2f18e",58,0],
 "Context_concretewall_1_0": ["8f5a798a3fb29cfd698d897c526ad60c51dbd0d22fbd5a9d77bf6ade22cd7fcc","8f5a798a3fb29cfd698d897c526ad60c51dbd0d22fbd5a9d77bf6ade22cd7fcc",38,0],
 "Context_earth_1_0": ["c7379712438d514e4e20d17ad71bb0b721ca66acb5fa44fc7c9c025347b4d52b","c7379712438d514e4e20d17ad71bb0b721ca66acb5fa44fc7c9c025347b4d52b",411,0],
 "Context_glass_1_0": ["0943a0da23ef042fe2189132d4e53819d5767c44c4015bffe237f9722324bbfb","ac3387f6360d9d67de174818268e1879d7656df48450d778c1e5bec7c680dd7d",66,40],
 "Context_leafCard_1_0": ["d460ffb2878dac3858f399381d2c91c0607476198dda6f4073aa47230f85ffb9","d460ffb2878dac3858f399381d2c91c0607476198dda6f4073aa47230f85ffb9",108,0],
 "Context_marketpaving_1_0": ["fc028623a3c4031f2121828f0786f9468b4b3a78714ec80cda5bd4b7182c0853","fc028623a3c4031f2121828f0786f9468b4b3a78714ec80cda5bd4b7182c0853",38,0],
 "Context_metal_1_0": ["6d2cd33cd7d81176efa44c3237090a138321cad570f0347416fa1b16cb300ee1","973a0ae0b38a03799d779e911615479f35d72b78ddae0e48d14971cf27e18163",299,132],
 "Context_paving_1_0": ["c73f4b3e689b1ecf13f73464cd480b22d00f47700afc5490ed5e6d34fadda5c4","c73f4b3e689b1ecf13f73464cd480b22d00f47700afc5490ed5e6d34fadda5c4",20,0],
 "Context_pineCard_1_0": ["9dd039e164d88fdca9910c348be7cc232e450d14a84ca5b9b8bec051d2fd17d7","9dd039e164d88fdca9910c348be7cc232e450d14a84ca5b9b8bec051d2fd17d7",274,0],
 "Context_plain_asphalt_1_0": ["62744ad98f6bc9f8df0317c5697828be7b7e0bcacc144274d6f3d7154d0d0118","62744ad98f6bc9f8df0317c5697828be7b7e0bcacc144274d6f3d7154d0d0118",8,0],
 "Context_stone_1_0": ["d594300245d9da0777c8255bec866e54ed0a3ed445d323a6a974007c2e8e5c35","d594300245d9da0777c8255bec866e54ed0a3ed445d323a6a974007c2e8e5c35",34,0],
 "Context_woodfloor_1_0": ["0cd526af0e8cbd6f4475e0b6363231ac4e99ccc429ad43fe4e44db87998040fa","0cd526af0e8cbd6f4475e0b6363231ac4e99ccc429ad43fe4e44db87998040fa",2,0],
}
var m
var lamps:Node3D
var n:=0
var failures:=0
var hz:=60
var walked:=0.0
var fallback:=false
var space:PhysicsDirectSpaceState3D
const POLES:=[Vector2(-4.7,15),Vector2(4.7,15),Vector2(-4.7,25),Vector2(4.7,25)]
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and args[0] in ["30","60"]:hz=int(args[0])
 fallback="fallback" in args
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,why:String):
 n+=1
 if not ok:
  failures+=1
  push_error(why)
func frames(seconds:float):
 for i in range(ceili(seconds*hz)):await physics_frame
func key(a:Vector3,b:Vector3,c:Vector3)->String:
 var xs:PackedStringArray=[]
 for p in [a,b,c]:xs.append("%.7f,%.7f,%.7f"%[p.x,p.y,p.z])
 xs.sort()
 return "|".join(xs)
func lamp_triangles()->Dictionary:
 var faces:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 var out:Dictionary={}
 for fi in range(781,865):
  var f:Dictionary=faces[fi]
  var a=Vector3(f.p[0][0],f.p[0][1],f.p[0][2])
  for j in range(1,f.p.size()-1):
   var b=Vector3(f.p[j][0],f.p[j][1],f.p[j][2]);var c=Vector3(f.p[j+1][0],f.p[j+1][1],f.p[j+1][2])
   if (b-a).cross(c-a).length_squared()>=1e-8:
    var k:=key(a,b,c);out[k]=out.get(k,0)+1
 return out
func inspect_context(ctx:Node,retain_lamps:bool,exact:=true):
 var source_lamps:=lamp_triangles()
 var total:=0
 var lamps_seen:=0
 check(ctx.get_child_count()==15 if exact else ctx.get_child_count()>=15,"original context draw batches")
 for mi:MeshInstance3D in ctx.get_children():
  var nm:=String(mi.name)
  var ar:Array=mi.mesh.surface_get_arrays(0)
  if exact and nm=="Context_earth_1_0":
   var audit:Dictionary=load(get_script().resource_path.get_base_dir().path_join("helpers/v72_earth_legacy_audit.gd")).inspect(mi.mesh)
   check(audit.ok,"V72 earth exact new full hash, channels and old full reconstruction")
   if not audit.ok:return
   ar=audit.legacy[0]
  check(ar[Mesh.ARRAY_INDEX]==null,"explicit source triangle streams")
  var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
  var count:=0
  for i in range(0,ar[Mesh.ARRAY_VERTEX].size(),3):
   var k:=key(ar[Mesh.ARRAY_VERTEX][i],ar[Mesh.ARRAY_VERTEX][i+1],ar[Mesh.ARRAY_VERTEX][i+2])
   var triangles:Array=[]
   for j in range(i,i+3):
    triangles.append([ar[Mesh.ARRAY_VERTEX][j],ar[Mesh.ARRAY_NORMAL][j],ar[Mesh.ARRAY_TEX_UV][j],ar[Mesh.ARRAY_COLOR][j],[] if ar[Mesh.ARRAY_TANGENT]==null else Array(ar[Mesh.ARRAY_TANGENT].slice(j*4,j*4+4))])
   h.update(var_to_bytes(triangles));count+=1
   if source_lamps.get(k,0)>0:
    source_lamps[k]-=1;lamps_seen+=1
  total+=count
  if exact:
   check(BASELINE.has(nm),"same batch "+nm)
   if BASELINE.has(nm):
    var row:Array=BASELINE[nm]
    check(count==row[2]+(row[3] if retain_lamps else 0),"actual exact retained geometry count "+nm)
    check(h.finish().hex_encode()==row[0 if retain_lamps else 1],"exact retained triangle vertex attribute stream "+nm)
 check(lamps_seen==(172 if retain_lamps else 0),"exact old lamp triangle subtraction/preservation")
 if exact:check(total==(2251 if retain_lamps else 2079),"exact context total")
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)
func walk(dir:Vector2,target:float,is_x:bool):
 var h:Control=m.touch_hud;var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.*h.scale_ui
 var more:bool=target>(m.avatar.global_position.x if is_x else m.avatar.global_position.z)
 touch(16,p,true);drag(16,p+r,r)
 check(m.move_id==16,"actual touch joystick")
 var got:=false;var slowed:=false
 var last:Vector3=m.avatar.global_position
 for i in range(ceili(15.*hz)):
  await physics_frame
  var step:float=last.distance_to(m.avatar.global_position)
  check(step<.26 and m.recovery_count==0,"continuous touch motion without recovery")
  walked+=step;last=m.avatar.global_position
  var coord:float=last.x if is_x else last.z
  if (coord>=target if more else coord<=target):got=true;break
  if not slowed and absf(target-coord)<.55:
   slowed=true;var prev:=r;r=dir*24.*h.scale_ui;drag(16,p+r,r-prev)
 touch(16,p+r,false);await frames(.35)
 check(got and m.avatar.is_on_floor(),"grounded walk milestone "+str(m.avatar.global_position))
 print("MILESTONE ",m.avatar.global_position)
func walk_x(x:float):
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),x,true)
func walk_z(z:float):
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),z,false)
func pole_rays():
 for p:Vector2 in POLES:
  var result:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x-.4,1.4,p.y),Vector3(p.x+.4,1.4,p.y),1))
  check(not result.is_empty(),"solid unchanged lamp "+str(p))
  if result.is_empty():continue
  var body:StaticBody3D=result.collider
  check(body.global_position.distance_to(Vector3(p.x,1.76,p.y))<.00001 and body.collision_layer==1 and body.collision_mask==2,"original pole collision center and masks")
  var shape:BoxShape3D=body.get_child(0).shape
  check(shape.size.is_equal_approx(Vector3(.14,3.3,.14)),"original exact pole collider")
  for z:float in [p.y-.4,p.y+.4]:
   var clear:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x-.25,1.4,z),Vector3(p.x+.25,1.4,z),1))
   check(clear.is_empty(),"adjacent unblocked ray")
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v41-independent-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 await frames(.8)
 var ctx:Node=m.world.get_node("OriginalWorldContext")
 lamps=m.world.get_node_or_null("AuroraStreetLamps")
 space=m.avatar.get_world_3d().direct_space_state
 pole_rays()
 if fallback:
  check(not is_instance_valid(lamps),"unpinned context retains old lamps without overlapping replacement")
  check(ctx.removed_street_lamp_faces==0,"unpinned source not filtered")
  inspect_context(ctx,true,false)
  print("PASS independent unpinned lamp fallback: ",n," checks / ",failures," failures")
  quit(1 if failures else 0);return
 check(is_instance_valid(lamps) and ctx.removed_street_lamp_faces==84,"four actual authored lamp replacements")
 if not is_instance_valid(lamps):quit(1);return
 inspect_context(ctx,false)
 var fallback_ctx=load("res://scripts/aurora_context.gd").new()
 fallback_ctx.replace_market_interior=true
 fallback_ctx.replace_tower_facade=true
 fallback_ctx.replace_planter_beds=true
 fallback_ctx.replace_north_canopy=true
 fallback_ctx.replace_street_lamps=false
 root.add_child(fallback_ctx)
 check(fallback_ctx.removed_street_lamp_faces==0,"opt-out retains exact original faces")
 inspect_context(fallback_ctx,true)
 fallback_ctx.free()
 check(lamps.get_child_count()==2 and lamps.find_children("*","Light3D",true,false).is_empty() and lamps.find_children("*","CollisionObject3D",true,false).is_empty(),"two batched decorative meshes, no lights or physics")
 var total:=0
 var per_pole:Array[int]=[0,0,0,0]
 var low:Array[float]=[INF,INF,INF,INF]
 for mi:MeshInstance3D in lamps.get_children():
  check(mi.mesh.get_surface_count()==1 and mi.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one surface, no additional shadow casters")
  var ar:Array=mi.mesh.surface_get_arrays(0)
  var mat:StandardMaterial3D=mi.mesh.surface_get_material(0)
  check(mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_texture==null and mat.normal_texture==null,"no transparent overdraw or new textures")
  var verts:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
  check(ar[Mesh.ARRAY_INDEX]==null and verts.size()%3==0 and normals.size()==verts.size(),"explicit triangle streams")
  total+=verts.size()/3
  for i in range(0,verts.size(),3):
   var a:Vector3=mi.transform*verts[i];var b:Vector3=mi.transform*verts[i+1];var c:Vector3=mi.transform*verts[i+2]
   var mid:Vector3=(a+b+c)/3.
   var q:=0
   for j in range(1,4):
    if POLES[j].distance_to(Vector2(mid.x,mid.z))<POLES[q].distance_to(Vector2(mid.x,mid.z)):q=j
   per_pole[q]+=1
   for v:Vector3 in [a,b,c]:
    var rel:=Vector3(v.x-POLES[q].x,v.y,v.z-POLES[q].y)
    low[q]=minf(low[q],v.y)
    check(v.is_finite() and absf(rel.x)<1.0 and absf(rel.z)<.35 and v.y>=.06 and v.y<=3.75,"finite lamp within original local street envelope")
    if v.y<2.5:check(absf(rel.x)<=.071 and absf(rel.z)<=.071,"body-level visual fits original collider")
   var normal:=Vector3(normals[i])
   check(normal.is_finite() and absf(normal.length()-1.)<.001 and (b-a).cross(c-a).dot(normal)<-1e-9,"nondegenerate clockwise mesh winding")
 check(total==lamps.triangles and total==864 and lamps.surfaces==2,"actual compact triangle budget / 2 surfaces")
 for i in range(4):
  check(per_pole[i]==total/4 and low[i]<.13,"each of four poles grounded and same detail")
 m.weather.set_process(false)
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 var save_bytes:=FileAccess.get_file_as_bytes(m.local_save_test_path) if FileAccess.file_exists(m.local_save_test_path) else PackedByteArray()
 var diffuse:StandardMaterial3D=lamps.diffuser_material
 m.weather.apply_phase(0)
 var clear:float=diffuse.emission_energy_multiplier
 m.weather.apply_phase(16)
 var cloud:float=diffuse.emission_energy_multiplier
 m.weather.apply_phase(38)
 var storm:float=diffuse.emission_energy_multiplier
 check(diffuse.emission_enabled and clear>=0.0 and clear<cloud and cloud<storm and storm<=3.0,"existing cloud/storm progressively increases restrained emissive diffuser")
 m.weather.apply_phase(0)
 check(is_equal_approx(clear,diffuse.emission_energy_multiplier),"exact clear restoration")
 check(m.pilot_state.state==saved and (not FileAccess.file_exists(m.local_save_test_path) or FileAccess.get_file_as_bytes(m.local_save_test_path)==save_bytes),"weather/lamp visual not alter simulation or save bytes")
 await walk_z(15.7)
 await walk_x(-3.6)
 await walk_z(21.2)
 await walk_x(-1.2)
 await walk_z(24.7)
 await walk_x(-3.6)
 await walk_z(27.45)
 await walk_x(3.7)
 await walk_z(31.43)
 await walk_x(-2.1)
 check(m.avatar.is_on_floor() and m.recovery_count==0,"all four original poles and two existing painted crossings safe")
 check(m.pilot_state.state.credits==saved.credits and m.pilot_state.state.xp==saved.xp,"lamp walking no awards")
 print("PASS independent V41 lamps: ",hz," Hz, ",n," checks, ",failures," failures; ",total," triangles, ",walked," m actual touch; no handset FPS")
 quit(1 if failures else 0)
