extends SceneTree
## Exercise the local station demonstration without touching main or any save.
var m:Node3D
var checks:=0
var failures:=0
var hz:=60
var walked:=0.0

func _initialize() -> void:
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")

func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(label)

func frames(count:int)->void:
 for i in range(count):await physics_frame

func input_touch(id:int,p:Vector2,pressed:bool)->void:
 var ev:=InputEventScreenTouch.new()
 ev.index=id
 ev.position=p
 ev.pressed=pressed
 m._input(ev)

func input_drag(id:int,p:Vector2,delta:Vector2)->void:
 var ev:=InputEventScreenDrag.new()
 ev.index=id
 ev.position=p
 ev.relative=delta
 m._input(ev)

func walk(target:Vector2)->void:
 var origin:Vector2=m.touch_hud.safe_rect.position+m.touch_hud.safe_rect.size*Vector2(.18,.75)
 input_touch(0,origin,true)
 var p0:=Vector2(m.avatar.position.x,m.avatar.position.z)
 var n:=0
 while n<hz*10:
  var p:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var offset:=target-p
  if offset.length()<.075:break
  var delta:Vector2=offset.normalized()*65.0*m.touch_hud.scale_ui*clampf(offset.length()/.34,.24,1.0)
  input_drag(0,origin+delta,delta)
  var old:Vector3=m.avatar.position
  await physics_frame
  walked+=m.avatar.position.distance_to(old)
  check(m.avatar.position.is_finite(),"finite actual touch position")
  n+=1
 input_touch(0,origin,false)
 await frames(int(hz*.20))
 var p1:=Vector2(m.avatar.position.x,m.avatar.position.z)
 check(p1.distance_to(target)<.27,"route waypoint "+str(target)+" from "+str(p0)+" ended "+str(p1))
 check(m.avatar.is_on_floor(),"grounded route "+str(p1))
 check(m.move_id==-1 and m.touch_move==Vector2.ZERO,"touch released")

func run()->void:
 m=load("res://scenes/aurora_police_demo.tscn").instantiate()
 root.add_child(m)
 await frames(30)
 var station=m.station
 check(station.triangles_near==3354 and station.triangles_far==2578 and station.surface_count==9,"exact station geometry budget")
 check(station.structure_body.get_child_count()==98 and station.collider_count==98,"exact collider count")
 check(station.find_children("*","Light3D",true,false).is_empty(),"no dynamic lights in station")
 var actual:=0
 var surfaces:=0
 for mi:MeshInstance3D in [station.main_mesh_inst,station.detail_mesh_inst]:
  check(mi.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no new shadow casters")
  surfaces+=mi.mesh.get_surface_count()
  for i in range(mi.mesh.get_surface_count()):
   var arrays:=mi.mesh.surface_get_arrays(i)
   var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   actual+=int((indices.size() if indices.size()>0 else vertices.size())/3)
   for v:Vector3 in vertices:check(v.is_finite(),"finite geometry")
 check(actual==3354 and surfaces==9,"actual selected array geometry")
 check(station.find_children("*","Label3D",true,false).size()==5,"five additional label nodes")
 check(station.get_service_points().size()==8 and station.get_patrol_points().size()==6 and station.get_parking_bays().is_empty(),"only core markers")
 check(not station.inside_building(m.avatar.global_position),"start exterior")
 # Real navigation through ramp and public front door, then waiting,
 # citizen counter, office and back through same public door.
 for point in [Vector2(-.8,4.75),Vector2(-.8,1.1),Vector2(-4.1,1.1),Vector2(-3.65,-.78),Vector2(-.8,.65),Vector2(3.20,.70)]:
  await walk(point)
 check(station.inside_compact_room(m.avatar.global_position),"enter compact office")
 check(m.walked_inside and not m.walked_exit,"entered building")
 await walk(Vector2(5.30,.70))
 await walk(Vector2(3.2,.70))
 await walk(Vector2(-.8,.70))
 await walk(Vector2(-.8,8.2))
 check(not station.inside_building(m.avatar.global_position) and m.walked_exit,"exit through public portal")
 check(m.recovery_count==0,"no rescue reset")
 check(walked>23.0,"actual walked distance")
 # Explicit collision probe: exit path at side opening is closed without bay.
 var space:PhysicsDirectSpaceState3D=m.get_world_3d().direct_space_state
 var cast:=PhysicsRayQueryParameters3D.create(Vector3(5.65,.9,.7),Vector3(6.5,.9,.7),1)
 check(not space.intersect_ray(cast).is_empty(),"safely closed future side access")
 # Near edge stays detailed even when root origin is distant; far/near
 # quality switching and stable resources without rebuilding physics.
 var original:StaticBody3D=station.structure_body
 var observer:=Node3D.new()
 root.add_child(observer)
 observer.position=Vector3(-30,0,0)
 station.set_observer(observer)
 station.set_quality_mode(0)
 await frames(18)
 check(station.lod_far_active and station.selected_triangles==2578,"footprint-distance far LOD")
 observer.position=Vector3(-18,0,0)
 await frames(18)
 check(not station.lod_far_active and station.selected_triangles==3354,"footprint-distance near LOD")
 check(station.structure_body==original,"no physics rebuild from quality")
 print("V42 standalone demo: ",hz," Hz, ",checks," checks, ",failures," failures, ",walked," m actual touch; no handset FPS")
 quit(1 if failures else 0)
