extends SceneTree
var m
var walked:=0.0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)
func frames(n:int):
 for i in range(n):await physics_frame
func walk(dir:Vector2,stop:Callable):
 var h:Control=m.touch_hud;var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82);var r:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+r,r);check(m.move_id==12,"touch joystick")
 var got:=false
 var last:Vector3=m.avatar.position
 for i in range(900):
  await physics_frame
  var step:=last.distance_to(m.avatar.position);check(step<.25 and m.recovery_count==0,"continuous movement")
  walked+=step;last=m.avatar.position
  if stop.call():got=true;break
 touch(12,p+r,false);await frames(15)
 check(got and m.avatar.is_on_floor(),"milestone "+str(m.avatar.position))
func walk_x(x:float):
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x)
func walk_z(z:float):
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z)
func check_point(p:Vector3,faces:Array):
 var f:Array
 if p.z>=27.079 and p.z<=27.851:f=faces[193].p
 elif p.z>=31.049 and p.z<=31.801:f=faces[198].p
 else:check(false,"marking outside intended crossing");return
 var a:=Vector3(f[0][0],f[0][1],f[0][2]);var d:=Vector3(f[3][0],f[3][1],f[3][2])
 var t:float=(p.z-a.z)/(d.z-a.z)
 var left:=lerpf(a.x,d.x,t);var expected:=lerpf(a.y,d.y,t)+.005
 check(absf(p.y-expected)<.00001 and p.x>=left+.43 and p.x<=left+6.37,"exact visual road support and inset")
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m);await frames(45)
 var x=m.world.get_node("AuroraPedestrianCrossings")
 check(x.crossing_count==2 and x.triangles==288 and x.markings.mesh.get_surface_count()==1,"bounded two painted crossings")
 check(x.markings.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and x.find_children("*","CollisionObject3D",true,false).is_empty() and x.find_children("*","Light3D",true,false).is_empty(),"visual only, no physics, light/shadow")
 var a:Array=x.markings.mesh.surface_get_arrays(0)
 var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
 var faces:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 check(verts.size()==864 and normals.size()==864 and tangents.size()==3456,"full mesh normals + tangents")
 for i in range(verts.size()):
  check_point(verts[i],faces)
  check(verts[i].is_finite() and normals[i].is_finite() and absf(normals[i].length()-1)<.00001,"finite unit normals")
 for i in range(0,verts.size(),3):
  var v:Vector3=(verts[i+1]-verts[i]).cross(verts[i+2]-verts[i])
  check(v.length()>.000001 and v.dot(normals[i])<0,"nondegenerate oriented paint")
  check_point((verts[i]+verts[i+1]+verts[i+2])/3.0,faces)
 for i in tangents:check(is_finite(i),"finite tangent")
 var mat:StandardMaterial3D=x.material
 check(mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled and mat.vertex_color_use_as_albedo,"opaque worn paint")
 check(mat.normal_texture.resource_path=="res://assets/scans/asphalt_02-normal.png" and mat.roughness_texture.resource_path=="res://assets/scans/asphalt_02-rough.jpg" and mat.normal_texture.get_image().is_compressed(),"reused compressed road microdetail")
 m.weather.set_process(false);m.weather.apply_phase(0.0);x.sync_wetness()
 check(mat.albedo_color==Color.WHITE and is_equal_approx(mat.roughness,.86),"exact dry finish")
 var dry:Color=mat.albedo_color
 m.weather.apply_phase(38.0);x.sync_wetness()
 check(mat.albedo_color.r<dry.r and is_equal_approx(mat.roughness,.48) and m.weather.wetness==1.0,"wet paint responds only to existing weather")
 m.weather.apply_phase(0.0);x.sync_wetness()
 check(mat.albedo_color==dry and is_equal_approx(mat.roughness,.86),"dry return")
 var old_state:Dictionary=m.pilot_state.state.duplicate(true)
 # Real touch traversal across both crossings via road, then physical clinic
 # entry. No teleport and no new contact or state mutation from paint.
 await walk_z(27.45);await walk_x(-2.1)
 await walk_z(31.43);await walk_x(3.7)
 await walk_z(33.3);await walk_x(8.5)
 check(m.inside_clinic() and m.recovery_count==0 and m.avatar.is_on_floor(),"old clinic ramp still accessible")
 check(m.pilot_state.state.credits==old_state.credits and m.pilot_state.state.xp==old_state.xp and m.pilot_state.state.revision==old_state.revision,"crossing never rewards or changes player ledger")
 print("PASS V24 crossings 288 tris / 1 surface; exact visual road support, old physics, wet/dry restoration; actual touch route ",walked," m")
 quit(0)
