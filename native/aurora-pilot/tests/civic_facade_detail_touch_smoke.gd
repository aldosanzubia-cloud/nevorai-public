extends SceneTree
## Actual app shell and touch-driven route at 30/60 Hz. No phone measurements.
var host
var m
var hz:=60
var checks:=0
var walked:=0.0
var detail:Node3D
var path:="user://civic_detail_"+str(Time.get_ticks_usec())+".save"
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var previous:Vector3=m.avatar.position
 await physics_frame
 var d:=Vector2(m.avatar.position.x-previous.x,m.avatar.position.z-previous.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2 and d<.24,"continuous touch travel, no recovery")
 walked+=d
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool,index:=21):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=pressed;root.push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;root.push_input(e,true)
func tap(b:Button,transition:=false):
 check(b.visible and not b.disabled,"visible enabled touch button "+b.text)
 var p:=b.get_global_rect().get_center()
 touch(p,true,22);await physics_frame;touch(p,false,22)
 if transition:await physics_frame
 else:await frames(3)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*18):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var magnitude:=clampf(delta.length()*1.75,.40,1.0)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*magnitude
  drag(p+d,d-previous);previous=d
  check(m.move_id==21 and m.touch_move.length()>.12,"screen joystick captured")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"walk milestone "+str(target)+" actual "+str(m.avatar.position))

func inspect_mesh(part:MeshInstance3D,expected_tri:int,expected_surfaces:int):
 var total:=0
 check(part.mesh.get_surface_count()==expected_surfaces and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"separate exact opaque batches, no new shadow")
 for i in range(part.mesh.get_surface_count()):
  var a:Array=part.mesh.surface_get_arrays(i)
  var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
  var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
  var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
  var mat:StandardMaterial3D=part.get_active_material(i)
  check(verts.size()==normals.size() and verts.size()==colors.size() and verts.size()==uv.size() and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"explicit smooth normals, PBR UV and no alpha")
  total+=verts.size()/3
  for j in range(0,verts.size(),3):
   var cross:Vector3=(verts[j+1]-verts[j]).cross(verts[j+2]-verts[j])
   check(cross.length()>.00000001 and cross.dot(normals[j]+normals[j+1]+normals[j+2])<0.0,"nondegenerate outward beveled triangle")
  if mat==detail.stone:
   check(mat.normal_enabled and mat.albedo_texture==preload("res://assets/scans/concrete_wall_009-color.jpg") and mat.normal_texture==preload("res://assets/scans/concrete_wall_009-normal.png") and mat.roughness_texture==preload("res://assets/scans/concrete_wall_009-rough.jpg"),"reuse exact existing PBR resources")
  else:
   check(mat==detail.metal and mat.albedo_texture==null and is_equal_approx(mat.metallic,.18),"original restrained opaque metal")
 check(total==expected_tri,"exact independent triangle budget "+str(total))
func verify_attachment(part:MeshInstance3D,bank_side:bool,floor_y:float):
 # Actual authored vertex positions must stay a thin attached skin on the
 # exact shell. Portals and real window panes retain their entire openings.
 for j in range(part.mesh.get_surface_count()):
  var vertices:PackedVector3Array=part.mesh.surface_get_arrays(j)[Mesh.ARRAY_VERTEX]
  for p:Vector3 in vertices:
   if bank_side:
    var gap:=INF
    for x:float in [-1.80,-1.48,1.48]:gap=minf(gap,absf(p.x-x))
    for z:float in [-1.72,-1.57,1.57,1.72]:gap=minf(gap,absf(p.z-z))
    check(gap<=.058 and p.y>=floor_y+.09 and p.y<=floor_y+2.84,"bank actual relief attached to validated exterior planes")
    check(not (p.x< -1.46 and absf(p.z)<1.30 and p.y<floor_y+2.64),"actual bank west aperture unchanged")
   else:
    var gap:=INF
    for x:float in [-8.,-2.65]:gap=minf(gap,absf(p.x-x))
    for z:float in [9.50,14.55]:gap=minf(gap,absf(p.z-z))
    check(gap<=.058 and p.y>=.46 and p.y<=3.44,"hall actual thin attached masonry, no detached surface")
    check(not (p.x> -2.67 and p.z>10.85 and p.z<13.75 and p.y<2.78),"actual municipal door aperture unchanged")
    if (p.z<9.56 or p.z>14.49) and p.y>1.16 and p.y<2.54:
     check(not ((p.x> -7.22 and p.x< -5.38) or (p.x> -4.91 and p.x< -3.07)),"actual transparent panes remain clear")
func snapshot()->Array:
 return [m.pilot_state.state.duplicate(true),FileAccess.get_file_as_bytes(path),FileAccess.get_file_as_bytes(path+".bak")]
func same(old:Array,msg:String):
 check(old==snapshot(),msg)
func quality_cycle(expected:int):
 await tap(m.quality.menu_button);check(m.quality.menu_open,"actual settings drawer")
 await tap(m.quality.quality_button);check(m.quality.current_mode==expected,"actual quality touch")
 await tap(m.quality.menu_button);check(not m.quality.menu_open,"close settings")
 await frames(hz/2)
func run():
 var fixture=load("res://scripts/synthetic_state.gd").new()
 fixture.enable_local_save(path)
 check(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID,fixture.ECHO_POINT,true,true),"valid old state fixture")
 check(fixture.resident_purchase(fixture.SAIR_ID,fixture.MARKET_POINT,true) and fixture.resident_returned(fixture.SAIR_ID,fixture.HOME_POINT,true),"old resident transaction completed")
 host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();host.local_save_test_path=path;root.add_child(host)
 m=host.aurora;await frames(hz)
 detail=m.world.get_node_or_null("AuroraCivicFacadeDetail")
 check(host.mode=="aurora" and is_instance_valid(detail) and detail.mounted,"actual app startup and both facades")
 check(detail.triangles==2190 and detail.primary_triangles==1510 and detail.fine_triangles==680 and detail.surfaces==6,"exact new geometry only")
 check(detail.find_children("*","CollisionObject3D",true,false).is_empty() and detail.find_children("*","Light3D",true,false).is_empty(),"zero new collider/light")
 inspect_mesh(detail.bank_primary,780,2);inspect_mesh(detail.bank_fine,400,1)
 inspect_mesh(detail.hall_primary,730,2);inspect_mesh(detail.hall_fine,280,1)
 for b in [detail.bank_primary,detail.bank_fine]:verify_attachment(b,true,m.bank.floor_top_y)
 for h in [detail.hall_primary,detail.hall_fine]:verify_attachment(h,false,0.0)
 check(not detail.bank_fine.visible and not detail.hall_fine.visible and m.quality.current_mode==1,"default far fine hidden")
 check(detail.shell_matches(m.bank,m.city_hall.municipal_hall),"actual verified original bank/hall shells")
 m.weather.set_process(false);m.weather.apply_phase(0.0)
 var old:=snapshot()
 await walk(Vector2(3.8,13.0))
 await walk(Vector2(4.9,13.0))
 await frames(hz/2)
 check(detail.bank_fine.visible and not m.inside_bank(),"actual nearby detail on clear outside approach")
 await quality_cycle(2);check(detail.bank_fine.visible and detail.hall_fine.visible,"high nearby fine detail both buildings")
 await quality_cycle(0)
 check(not detail.bank_fine.visible and not detail.hall_fine.visible and detail.bank_primary.visible and detail.hall_primary.visible,"Ahorro keeps primary opaque details, hides fine")
 await quality_cycle(1)
 await walk(Vector2(6.20,13.0))
 check(m.inside_bank() and m.bank.branch_ready() and m.bank.talk_ready(),"real open bank portal still playable")
 same(old,"bank entry and visual LOD do not transact or modify save")
 await walk(Vector2(3.8,13.0))
 await walk(Vector2(-1.8,12.24))
 await frames(hz/2)
 check(detail.hall_fine.visible and m.city_hall.municipal_hall.automatic_door.opening==1.0,"actual municipal doorway clear, near detail")
 await walk(Vector2(-3.10,12.24))
 check(m.inside_city_hall(),"actual full native municipal entry remains")
 await walk(Vector2(-1.60,12.24))
 check(not m.inside_city_hall(),"actual exit remains")
 await walk(Vector2(0,18.5));await walk(Vector2(0,26.0));await frames(hz)
 check(not detail.bank_fine.visible and not detail.hall_fine.visible,"distant detail returns to bounded coarse")
 same(old,"walking and quality leave saved gameplay byte exact")
 # Off-screen test-only mutations reject unsupported attachment shells;
 # no player position/collider changes and original visuals restored.
 var mesh:Mesh=m.bank.structure_mesh.mesh
 m.bank.structure_mesh.mesh=BoxMesh.new()
 check(not detail.shell_matches(m.bank,m.city_hall.municipal_hall),"fallback bank visual rejected")
 var rejected=preload("res://scripts/aurora_civic_facade_detail.gd").new()
 check(not rejected.setup(m.bank,m.city_hall.municipal_hall,m.avatar,m.quality) and rejected.get_child_count()==0,"fallback refuses actual attachment setup")
 rejected.free()
 m.bank.structure_mesh.mesh=mesh
 var b:Vector3=m.bank.branch_host.position
 m.bank.branch_host.position.x+=.02
 check(not detail.shell_matches(m.bank,m.city_hall.municipal_hall),"changed placement rejected")
 rejected=preload("res://scripts/aurora_civic_facade_detail.gd").new()
 check(not rejected.setup(m.bank,m.city_hall.municipal_hall,m.avatar,m.quality) and rejected.get_child_count()==0,"changed placement refuses actual attachment setup")
 rejected.free()
 m.bank.branch_host.position=b
 check(detail.shell_matches(m.bank,m.city_hall.municipal_hall),"exact shell restored")
 same(old,"test-only visual guard leaves gameplay save unchanged")
 print("PASS civic close facade ",hz,"Hz ",checks," checks, ",walked,"m actual touch; primary ",detail.primary_triangles," / 4 surfaces, fine ",detail.fine_triangles," / 2 surfaces; zero collision/light, saved game unchanged")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
