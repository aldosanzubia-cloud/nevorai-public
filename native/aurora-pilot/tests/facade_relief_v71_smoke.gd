extends SceneTree
## V71: strict visual-only mount audit + real opening path on native touch.
var m
var checks:=0
var walked:=0.0
var hz:=60
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=21;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func step():
 var previous:Vector3=m.avatar.position
 await physics_frame
 var d:=Vector2(m.avatar.position.x-previous.x,m.avatar.position.z-previous.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2 and d<.24,"continuous route")
 walked+=d
func frames(n:int):
 for i in range(n):await step()
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*35):
  var delta:=target-Vector2(m.avatar.position.x,m.avatar.position.z)
  if delta.length()<.11:found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:Vector2=Vector2(local.x,local.z).normalized()*70.*h.scale_ui*clampf(delta.length()*1.75,.40,1.)
  drag(p+joy,joy-previous);previous=joy
  check(m.move_id==21 and m.touch_move.length()>.12,"real touch movement")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"walk milestone "+str(target))
func run():
 var path:="user://v71_facade_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var art:Node3D=m.world.get_node_or_null("AuroraFacadeReliefV71")
 check(is_instance_valid(art) and art.mounted and art.triangles==730 and art.surfaces==5 and art.get_child_count()==2,"bounded five-surface facade geometry")
 check(art.find_children("*","CollisionObject3D",true,false).is_empty() and art.find_children("*","Light3D",true,false).is_empty(),"no new collision or lights")
 var count:=0
 for node in art.get_children():
  check(node is MeshInstance3D and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no shadow pass")
  var market:bool=node.name=="MarketArchitecturalRelief"
  for i in range(node.mesh.get_surface_count()):
   var a:Array=node.mesh.surface_get_arrays(i)
   var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
   var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
   var mat:StandardMaterial3D=node.get_active_material(i)
   check(mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled and mat.vertex_color_use_as_albedo and mat.vertex_color_is_srgb,"opaque and bounded")
   if mat.albedo_texture!=null:
    check(mat.albedo_texture.resource_path in [art.MINERAL_MAP,art.WOOD_MAP] and mat.normal_texture.resource_path in [art.MINERAL_NORMAL,art.WOOD_NORMAL] and mat.roughness_texture.resource_path in [art.MINERAL_ROUGH,art.WOOD_ROUGH],"existing licensed scans only")
    check(mat.albedo_texture.get_image().is_compressed() and mat.normal_texture.get_image().is_compressed(),"existing VRAM compressed")
    var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
    check(tangents.size()==vertices.size()*4,"complete tangent channel")
    for t in tangents:check(is_finite(t),"finite tangent")
   check(vertices.size()==normals.size() and vertices.size()==uv.size() and vertices.size()%3==0,"all vertex channels")
   for k in range(vertices.size()):
    var v:=vertices[k]
    check(v.is_finite() and normals[k].is_finite() and uv[k].is_finite(),"finite vertex")
    # Each point is either a facade wing outside the doorway/window or
    # a shallow cladding at the existing south-facing wall. No ground
    # or street occupation, and no extension beyond 35mm of old shell.
    if market:
     var front:bool=v.x>=5.366 and v.x<=5.400 and (v.z>=22.919 and v.z<=24.181 or v.z>=27.179 and v.z<=27.681)
     var side:bool=v.z>=28.220 and v.z<=28.256 and v.x>=5.948 and v.x<=11.451
     check(front or side,"market mounting envelope; door clear")
     if front:check(v.y>=.419 and (v.y<=.821 or v.y>=2.429 and v.y<=2.591),"market window clear")
    else:
     var front:bool=v.x>=5.817 and v.x<=5.850 and (v.z>=30.774 and v.z<=31.826 or v.z>=34.774 and v.z<=35.826)
     var side:bool=v.z>=36.320 and v.z<=36.356 and v.x>=6.179 and v.x<=12.621
     check(front or side,"clinic mounting envelope; door clear")
     if front:check(v.y>=.549 and (v.y<=1.171 or v.y>=2.319 and v.y<=2.701),"clinic window clear")
   for k in range(0,vertices.size(),3):
    var n:Vector3=(vertices[k+1]-vertices[k]).cross(vertices[k+2]-vertices[k])
    check(n.length()>.0000001 and n.dot(normals[k])<0,"nondegenerate clockwise triangle")
   count+=vertices.size()/3
 check(count==730,"exact 730 triangles")
 var start:Dictionary=m.pilot_state.state.duplicate(true)
 var saved:=FileAccess.get_file_as_bytes(path)
 # Starting player sees market straight ahead. Enter the physical market,
 # exit and traverse original avenue past the clinic with actual touch.
 m.weather.set_process(false);m.weather.apply_phase(0)
 await walk(Vector2(4.42,25.96))
 await walk(Vector2(7.25,25.96))
 check(m.inside_market(),"market physical doorway intact")
 await walk(Vector2(3.1,25.96))
 await walk(Vector2(1.5,27.2))
 await walk(Vector2(1.5,30.0))
 await walk(Vector2(1.5,33.3))
 await walk(Vector2(4.55,33.3))
 check(not m.inside_market(),"old street traversed")
 await walk(Vector2(1.5,33.3))
 var end:Dictionary=m.pilot_state.state.duplicate(true)
 var changed:Array=[]
 for k in start:
  if start[k]!=end.get(k):changed.append(k)
 print("STATE_DIFF ",changed," ",JSON.stringify(end))
 check(start.credits==end.credits and start.xp==end.xp and start.gear==end.gear and start.resources==end.resources,"no player balance/inventory changes")
 print("STATE_SHA ",JSON.stringify(end).sha256_text()," SAVE_SHA ",FileAccess.get_file_as_bytes(path).hex_encode().sha256_text())
 print("PASS V71 facade ",hz," Hz ",checks," checks; ",walked," m; 730 triangles / 5 opaque surfaces, 0 new collisions/lights/shadow")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
