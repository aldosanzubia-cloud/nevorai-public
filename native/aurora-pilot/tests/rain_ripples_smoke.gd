extends SceneTree
## V47 pool, rendered surface and actual native touch shelter regression.
var m
var weather
var pool
var hz:=60
var checks:=0
var travel:=0.0
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func require(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):
  var before:Vector3=m.avatar.position
  await physics_frame
  travel+=Vector2(m.avatar.position.x-before.x,m.avatar.position.z-before.z).length()
  weather._process(1.0/hz)
  require(m.recovery_count==0 and m.avatar.position.y> -1.2,"actual continuous gameplay")
func stick(dir:Vector2,until:Callable):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var d:Vector2=dir*70.0*h.scale_ui
 var e:=InputEventScreenTouch.new();e.index=17;e.position=p;e.pressed=true;m.get_viewport().push_input(e,true)
 var move:=InputEventScreenDrag.new();move.index=17;move.position=p+d;move.relative=d;m.get_viewport().push_input(move,true)
 require(m.move_id==17 and m.touch_move.length()>.8,"actual joystick event")
 var found:=false
 for i in range(hz*8):
  await frames(1)
  if until.call():found=true;break
 e=InputEventScreenTouch.new();e.index=17;e.position=p+d;e.pressed=false;m.get_viewport().push_input(e,true)
 await frames(ceili(hz*.3))
 require(found and m.avatar.is_on_floor() and m.move_id<0,"physical milestone "+str(m.avatar.position))
func pool_check(mode:int):
 require(pool.multimesh.instance_count==18 and pool.active_count<=6*(mode+1) and pool.multimesh.visible_instance_count==pool.active_count and pool.active_rows.size()==pool.active_count,"one fixed pool bounded per profile")
 var vertices:PackedVector3Array=pool.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 for k in range(pool.active_count):
  var row:Dictionary=pool.active_rows[k]
  var site:Dictionary=pool.sites[row.site]
  # Dummy renderer does not retain the uploaded GPU buffer. Decode the
  # exact packed CPU payload passed to MultiMesh.buffer instead.
  var data:PackedFloat32Array=pool.instance_buffer
  var j:=k*16
  var xf:=Transform3D(Basis(Vector3(data[j],data[j+4],data[j+8]),Vector3(data[j+1],data[j+5],data[j+9]),Vector3(data[j+2],data[j+6],data[j+10])),Vector3(data[j+3],data[j+7],data[j+11]))
  var col:=Color(data[j+12],data[j+13],data[j+14],data[j+15])
  require(row.radius>=.045 and row.radius<=.235 and row.opacity>=0.0 and row.opacity<=.72 and row.center.is_finite(),"bounded ring fade/scale")
  require(xf.origin.distance_to(row.center)<.00001 and absf(col.a-row.opacity)<.005,"exact prepared instance transform/alpha upload")
  for v in vertices:
   var p:Vector3=xf*v
   var relative:=Vector2((p.x-site.center.x)/site.rx,(p.z-site.center.y)/site.rz)
   require(relative.length()<.75,"all ring vertices in solid puddle center")
   require(absf(p.y-(site.y+site.slope*(p.z-site.center.y)+.019))<.00001,"all ring vertices on exact authored wet road slope +19mm")
func run():
 var path:="user://v47_ripples_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await physics_frame
 weather=m.weather
 weather.set_process(false);weather.apply_phase(0)
 pool=weather.ripples
 require(is_instance_valid(pool) and pool.sites.size()==6 and not pool.visible and pool.active_count==0,"six existing puddles, dry pool hidden")
 var mesh:Mesh=pool.multimesh.mesh
 var arr:Array=mesh.surface_get_arrays(0)
 var mat:StandardMaterial3D=mesh.surface_get_material(0)
 require(mesh.get_surface_count()==1 and arr[Mesh.ARRAY_VERTEX].size()==144 and pool.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"48 triangle single shared ring, no shadows")
 require(pool.multimesh.use_colors and mat.vertex_color_use_as_albedo and mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"instance color and feather alpha")
 var clear:=0;var opaque:=0
 for c in arr[Mesh.ARRAY_COLOR]:
  if c.a==0:clear+=1
  elif c.a==1:opaque+=1
 require(clear==72 and opaque==72,"actual inner and outer ring feathers")
 var initial_mesh_id:=mesh.get_instance_id()
 var initial_multi_id:int=pool.multimesh.get_instance_id()
 var credits:int=m.credits
 weather.elapsed=38.0;weather.apply_phase(38.0)
 await frames(30)
 for mode in range(3):
  m.quality.set_mode(mode,false)
  await frames(3)
  require(pool.visible and pool.active_count>0 and pool.last_mode==mode,"real storm near spawn mode "+str(mode))
  pool_check(mode)
 var former:PackedFloat32Array=pool.instance_buffer.duplicate()
 var former_clock:float=pool.clock
 await frames(ceili(hz*.24))
 require(pool.clock>former_clock and pool.instance_buffer!=former,"animated expansion and moving impact time")
 require(mesh.get_instance_id()==initial_mesh_id and pool.multimesh.get_instance_id()==initial_multi_id,"same reused mesh and pool")
 # A physical entry through the market doorway hides local rain and rings.
 await stick(Vector2(0,-1),func():return m.inside_market())
 require(weather._inside_market and not pool.visible and pool.active_count==0 and not weather._rain.visible,"actual indoor market suppresses weather and ripples")
 await stick(Vector2(0,1),func():return m.avatar.position.x<4.8)
 require(not weather._inside_market and pool.visible and pool.active_count>0,"physical exit restores storm rings")
 weather._notification(NOTIFICATION_APPLICATION_PAUSED)
 require(weather.ripples_suspended and not pool.visible,"pause clears pool")
 await frames(3)
 require(not pool.visible and pool.active_count==0,"does not repopulate while paused")
 weather._notification(NOTIFICATION_APPLICATION_RESUMED)
 await frames(3)
 require(pool.visible and pool.active_count>0,"resume restores current storm")
 weather.apply_phase(63.0)
 require(weather._puddles.visible and not pool.visible and pool.active_count==0,"wet drying pavement retains puddles but no impacts")
 weather.apply_phase(0.0)
 require(not weather._puddles.visible and not pool.visible and pool.active_count==0,"clear loop returns exact dry appearance")
 require(m.credits==credits and m.receipts==0,"no player ledger effect")
 print("PASS V47 rain ripple pool ",hz," Hz, ",checks," checks, ",travel," m actual touch; max 864 instanced triangles, no handset FPS")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
