extends SceneTree
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func sample(g,patch:int,expected:int)->float:
 var max_bend:=0.0
 var mm:MultiMesh=g.batches[patch].multimesh
 var box:=mm.custom_aabb.grow(.0001)
 var points:PackedVector3Array=g.shared_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 for i in range(mm.instance_count):
  var r:Transform3D=g.rest_transforms[patch][i]
  var t:Transform3D=g.current_transforms[patch][i]
  check(r.origin==t.origin and r.basis.x==t.basis.x and r.basis.z==t.basis.z and r.basis.y.y==t.basis.y.y,"exact root, horizontal axes, vertical height")
  var d:=t.basis.y-r.basis.y
  check(d.length()<=g.MAX_WIND_LEAN*r.basis.y.length()+.00001,"bounded bend")
  if i>=expected:
   check(r==t,"untouched/restored outside near visible budget")
  else:
   check(d.length()>0.0,"visible near tuft bent")
   check(Vector2(d.x,d.z).normalized().dot(g.last_wind.normalized())>.99999,"same direction as weather")
  for p in points:
   var a:=r*p
   var b:=t*p
   check(box.has_point(b),"animated card within conservative culling bound")
   if p.y==0.0:check(a==b,"exact base vertices")
   else:max_bend=maxf(max_bend,a.distance_to(b))
  if DisplayServer.get_name()!="headless":
   check(mm.get_instance_transform(i).is_equal_approx(t),"actual rendered-server instance buffer readback")
 return max_bend
func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for _i in range(25):await physics_frame
 var g=m.world.get_node("AuroraGrassTufts")
 var w=m.weather
 g.set_process(false);w.set_process(false)
 check(g.climate==w and g.batches.size()==5 and g.triangle_count==4,"actual scene and existing shared geometry")
 var before:Dictionary=m.pilot_state.state.duplicate(true)
 var mat:StandardMaterial3D=g.shared_mesh.surface_get_material(0)
 check(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and is_equal_approx(mat.alpha_scissor_threshold,.42),"original alpha scissor")
 # Use deterministic observation point and all quality modes. Existing touch
 # pathway is independently covered by the untouched density/route tests.
 var patch=0
 m.avatar.global_position=g.batches[patch].global_position+Vector3.UP
 var camera:=root.get_camera_3d()
 if is_instance_valid(camera):camera.global_position=m.avatar.global_position+Vector3.UP
 var clear:=0.0;var storm:=0.0
 for mode in range(3):
  m.quality.set_mode(mode,false)
  g.apply_mode()
  check(g.near_flags[patch] and g.batches[patch].multimesh.visible_instance_count==g.NEAR_COUNTS[mode],"original near quality count")
  g.wind_poll=0.0
  w.apply_phase(0.0)
  check(is_equal_approx(w.foliage_wind().length(),.04),"clear wind")
  var u0:int=g.wind_updates
  var write0:int=g.wind_writes
  for i in range(60):g.update_wind(1.0/60.0)
  check(g.wind_updates-u0==int(g.WIND_HZ[mode]),"exact fixed one-second update budget")
  var n:int=0
  for p in range(5):
   if g.near_flags[p]:n+=g.NEAR_COUNTS[mode]
  check(g.wind_writes-write0<=n*int(g.WIND_HZ[mode]),"only near visible instance writes")
  clear=maxf(clear,sample(g,patch,g.NEAR_COUNTS[mode]))
  w.apply_phase(36.0)
  check(is_equal_approx(w.foliage_wind().length(),.54),"storm wind")
  var q0:int=g.wind_updates
  for i in range(60):g.update_wind(1.0/60.0)
  check(g.wind_updates-q0==int(g.WIND_HZ[mode]),"storm does not increase refresh rate")
  storm=maxf(storm,sample(g,patch,g.NEAR_COUNTS[mode]))
 check(clear>0.002 and storm>clear*7.0 and storm<.201,"obvious weather intensity difference")
 var updates:int=g.wind_updates;var writes:int=g.wind_writes
 var phase:float=g.wind_elapsed
 g.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 for i in range(30):g.update_wind(1.0/30.0)
 check(g.wind_updates==updates and g.wind_writes==writes and g.wind_elapsed==phase,"background no updates")
 g.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
 for i in range(30):g.update_wind(1.0/30.0)
 check(g.wind_updates>updates and g.wind_writes>writes and g.wind_elapsed>phase,"resume updates")
 paused=true
 updates=g.wind_updates;writes=g.wind_writes;phase=g.wind_elapsed
 g.update_wind(.15)
 check(g.wind_updates==updates and g.wind_writes==writes and g.wind_elapsed==phase,"tree pause no updates")
 paused=false
 # Move observation away and return to unmodified far/rest card transforms.
 m.avatar.global_position=Vector3(0,1,51)
 if is_instance_valid(camera):camera.global_position=m.avatar.global_position+Vector3.UP
 g.apply_mode()
 check(not g.near_flags[patch],"far patch after moving away")
 sample(g,patch,0)
 check(before==m.pilot_state.state,"wind does not mutate state")
 print("PASS V54 grass wind ",checks," checks; max clear/storm tip ",clear,"/",storm,"m; 10/15/20Hz; CPU submissions only, no handset FPS")
 quit()
