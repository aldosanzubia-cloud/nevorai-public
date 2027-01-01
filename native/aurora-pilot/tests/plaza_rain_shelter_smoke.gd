extends SceneTree
var m
var s
var hz:=60
var checks:=0
var walked:=0.0
var previous:=Vector2.ZERO
var snapshot:Dictionary
var saved:PackedByteArray
var backup:PackedByteArray
var path:String
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:push_error(message);quit(1);assert(ok,message)
func pos(n:Node3D)->Vector2:return Vector2(n.global_position.x,n.global_position.z)
func frames(n:int):
 for i in range(n):
  var a:Vector2=pos(m.avatar)
  await physics_frame
  var d:float=pos(m.avatar).distance_to(a);walked+=d
  check(d<.25 and m.recovery_count==0,"continuous real player movement")
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var prior:=Vector2.ZERO
 touch(21,anchor,true)
 var found:=false
 for i in range(hz*40):
  var d:=target-pos(m.avatar)
  if d.length()<.13:found=true;break
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var j:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.75,.4,1.0)
  drag(21,anchor+j,j-prior);prior=j
  check(m.move_id==21,"real joystick capture")
  await frames(1)
 touch(21,anchor+prior,false);await frames(ceili(hz*.3))
 check(found and pos(m.avatar).distance_to(target)<.32 and m.avatar.is_on_floor(),"physical walk reached "+str(target)+" actual "+str(m.avatar.position))
func roof_ray(p:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(p,p+Vector3.UP*4,1)
 return m.get_world_3d().direct_space_state.intersect_ray(q)
func run():
 path="user://v62-shelter-"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 await frames(hz)
 s=m.plaza_shelter
 check(is_instance_valid(s) and s.enabled,"actual shelter initialized")
 var measured_tris:=0;var measured_surfaces:=0
 for child in s.get_children():
  if child is MeshInstance3D:
   for i in range(child.mesh.get_surface_count()):
    var a:Array=child.mesh.surface_get_arrays(i)
    measured_tris+=int((a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty() else a[Mesh.ARRAY_VERTEX].size())/3)
    measured_surfaces+=1
 check(measured_tris==912 and s.triangles==912 and measured_surfaces==2 and s.surfaces==2,"two visual meshes, exact shelter budget "+str([measured_tris,measured_surfaces]))
 check(s.collider_count==16 and s.solid.get_child_count()==16 and s.roof_shapes.size()==8 and s.posts.size()==4 and s.bases.size()==4,"physical roof, post and footings")
 for c in s.CENTRES:
  for j in range(5):
   for k in range(5):
    var p:=Vector3(c+lerpf(-.78,.78,j/4.),.1,lerpf(50.90,52.45,k/4.))
    check(s.covered(p) and m.covered_civic_space(p) and m.weather.inside_shelter_at(p) and m.audio.inside_any_shelter(p),"shared position-based true cover")
    var ray:Dictionary=roof_ray(p)
    check(not ray.is_empty() and ray.collider==s.solid and ray.position.y>2.35,"actual roof collision overhead "+str(p)+" "+str(ray))
    check(not s.covered(Vector3(p.x,3.4,p.z)) and not s.covered(Vector3(p.x,-.30,p.z)),"no phantom top/below cover")
  check(not s.covered(Vector3(c,.1,49.0)) and not s.covered(Vector3(c,.1,53.4)),"old walking lane and open rear not covered")
 check(not s.covered(Vector3(5.55,.1,51.65)),"gap between bays uncovered")
 snapshot=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(snapshot,m.pilot_state.validate_snapshot),"seed valid save")
 saved=FileAccess.get_file_as_bytes(path);backup=FileAccess.get_file_as_bytes(path+".bak")
 m.weather.apply_phase(35)
 await frames(hz*10)
 for n in m.plaza_life.members:
  check(n.phase=="rain_pause" and n.arrived() and n.is_on_floor() and n.under_cover() and m.covered_civic_space(n.position),"citizen physically arrives at covered return point")
  check(n.duty.contains("cubierta"),"visible protected duty")
 m.weather.apply_phase(0);await frames(hz*13)
 check(not m.plaza_life.rain_active and m.plaza_life.meetings>=1,"dry route resumes actual shared meeting")
 await walk(Vector2(0,m.avatar.position.z));await walk(Vector2(0,49));await walk(Vector2(3.1,49));await walk(Vector2(3.1,51.15))
 check(m.covered_civic_space(m.avatar.position),"player walks under physical roof")
 await walk(Vector2(3.1,49));await walk(Vector2(8.0,49));await walk(Vector2(8,51.15))
 check(m.covered_civic_space(m.avatar.position),"player walks into second bay")
 await walk(Vector2(8,49));await walk(Vector2(7.088727,49));await walk(Vector2(7.088727,52.03015))
 check(m.covered_civic_space(m.avatar.position),"historical dynamic Ivo approach now clears outer posts")
 await walk(Vector2(7.088727,49));await walk(Vector2(15.5,49))
 check(not m.plaza_shelter.covered(m.avatar.position) and m.pilot_state.state==snapshot and FileAccess.get_file_as_bytes(path)==saved and FileAccess.get_file_as_bytes(path+".bak")==backup,"old lane unobstructed, save/economy untouched")
 root.remove_child(m);m.free()
 for f in ["",".bak"]:DirAccess.remove_absolute(path+f)
 print("PASS V62 shelter ",hz," Hz ",checks," checks; ",walked,"m actual touch; 912 triangles,2 surfaces,16 shapes; no phone FPS")
 quit(0)
