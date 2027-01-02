extends SceneTree
## Casa de cosecha: real native input, physical ramp/floor/roof, two
## residents with local dialogue. No simulated rewards or state mutation.
var m
var hz:=60
var checks:=0
var walked:=0.
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz;call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var previous:Vector3=m.avatar.position
 await physics_frame
 var d:=Vector2(m.avatar.position.x-previous.x,m.avatar.position.z-previous.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2 and d<.24,"continuous touch route")
 walked+=d
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=21;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func tap_talk():
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(p,true);await physics_frame;touch(p,false);await physics_frame
func walk(target:Vector2):
 var h:Control=m.touch_hud;var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO;touch(p,true);var found:=false
 for i in range(hz*35):
  var delta:=target-Vector2(m.avatar.position.x,m.avatar.position.z)
  if delta.length()<.11:found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:Vector2=Vector2(local.x,local.z).normalized()*70.*h.scale_ui*clampf(delta.length()*1.75,.40,1.)
  drag(p+joy,joy-previous);previous=joy
  check(m.move_id==21 and m.touch_move.length()>.12,"real joystick")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"touch arrived "+str(target)+" actual "+str(m.avatar.position))
func geometry(h:Node3D):
 check(h.triangles<=1150 and h.surfaces==3 and h.collider_count<=27 and h.ramp_max_grade<=.24,"bounded geometry and accessibility")
 var tri:=0;var count:=0
 for c in h.get_children():
  if c is MeshInstance3D:
   count+=1
   var a:Array=c.mesh.surface_get_arrays(0)
   var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
   var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
   var mt:=c.mesh.surface_get_material(0) as StandardMaterial3D
   check(mt.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mt.emission_enabled and mt.vertex_color_use_as_albedo,"opaque original palette")
   if mt.albedo_texture!=null:
    check(mt.albedo_texture.resource_path in ["res://assets/scans/concrete_pavement_02-color.jpg","res://assets/scans/wood_floor-color.jpg"],"existing credited scans")
    check(mt.albedo_texture.get_image().is_compressed() and mt.normal_texture.get_image().is_compressed(),"compressed textures")
    var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
    check(tangents.size()==v.size()*4,"complete tangent channel")
    for t in tangents:check(is_finite(t),"finite tangent")
   for k in range(v.size()):
    check(v[k].is_finite() and ns[k].is_finite() and uv[k].is_finite(),"finite mesh")
    var p:=Vector2(v[k].x,v[k].z)
    check(h.PLOT.grow(.12).has_point(p) or h.RAMP.grow(.04).has_point(p),"all visible geometry in accepted parcel")
   for i in range(0,v.size(),3):
    var n:Vector3=(v[i+1]-v[i]).cross(v[i+2]-v[i])
    check(n.length()>.0000001 and n.dot(ns[i])<0,"clockwise nondegenerate triangle")
   tri+=v.size()/3
 check(tri==h.triangles and count==3 and h.solid.get_child_count()==h.collider_count,"actual mesh and collider counts")
func world_flat(h:Node3D,p:Vector2)->Vector2:
 var q:Vector3=h.authored_to_world(Vector3(p.x,0,p.y))
 return Vector2(q.x,q.z)
func run():
 var path:="user://v74_harvest_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var h=m.harvest_house
 check(is_instance_valid(h) and h.enabled and m.harvest_staff.size()==2,"physical enabled building and distinct staff")
 print("House ",h.triangles," tris; ",h.surfaces," surfaces; ",h.collider_count," shapes; ramp max ",h.ramp_max_grade)
 geometry(h)
 check(m.harvest_staff[0].citizen_name=="Arelia" and m.harvest_staff[1].citizen_name=="Solan" and m.police_officer.citizen_name=="Iria Ríos","new names distinct from existing officer")
 check(m.harvest_staff[0].citizen_name!=m.harvest_staff[1].citizen_name and m.harvest_staff[0].occupation!=m.harvest_staff[1].occupation,"distinct inhabitants")
 m.weather.set_process(false);m.weather.apply_phase(0)
 # Preserve the old z49 crossing exactly, then turn around the new east edge.
 for p:Vector2 in [Vector2(0,m.avatar.position.z),Vector2(0,49.0),Vector2(15.5,49.0),Vector2(18.25,49.0),Vector2(18.25,52.3),world_flat(h,Vector2(13.2,47.2))]:
  await walk(p)
 check(not h.covered(m.avatar.position) and m.nearby_harvest_staff()==null,"outside")
 await walk(world_flat(h,Vector2(13.2,50.75)))
 check(h.covered(m.avatar.position) and m.covered_civic_space(m.avatar.position) and m.weather.inside_shelter_at(m.avatar.position),"actual shelter")
 check(absf(m.avatar.position.y-h.FLOOR)<.08 and m.region_name()=="Interior · Casa de cosecha","actual floor region")
 for w in m.harvest_staff:
  check(w.travelled>.5 and w.reached>0 and w.person.is_on_floor(),"real career route "+w.citizen_name)
  check(w.art.loaded and w.art.selected_triangles>0 and w.art.selected_triangles<=5670,"mobile modest LOD")
  var p:Vector3=h.to_local(w.person.global_position)
  var x:=12.85 if w.role_id==0 else 13.55
  await walk(world_flat(h,Vector2(x,p.z)))
  if not w.talk_ready():await walk(world_flat(h,Vector2(x,h.to_local(w.person.global_position).z)))
  check(w.talk_ready() and m.nearby_harvest_staff()==w and m.talk_btn.visible and m.talk_btn.text=="Hablar con "+w.citizen_name,"real contextual action "+w.citizen_name)
  var before:int=w.greetings;var state:Dictionary=m.pilot_state.state.duplicate(true);var saved:=FileAccess.get_file_as_bytes(path)
  await tap_talk()
  check(w.greetings==before+1 and w.citizen_name in m.dialogue_label.text,"actual touch dialogue")
  check(state==m.pilot_state.state and saved==FileAccess.get_file_as_bytes(path),"no new data or economy")
  await walk(world_flat(h,Vector2(13.2,50.75)))
 m.weather.apply_phase(34);await frames(hz)
 check(m.weather.inside_shelter_at(m.avatar.position),"physical storm shelter")
 for w in m.harvest_staff:check(w.duty in ["Atiende visitante","Bajo cubierta"],"reaction to weather")
 for x:float in [11.4,13.2,15.0]:
  for z:float in [50.4,52.0,53.5]:
   var r:Dictionary=m.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(h.authored_to_world(Vector3(x,5,z)),h.authored_to_world(Vector3(x,1,z)),1))
   check(not r.is_empty() and r.collider==h.solid and r.position.y>h.EAVE,"physical matching roof")
 m.weather.apply_phase(0)
 await walk(world_flat(h,Vector2(13.2,47.2)))
 check(not h.covered(m.avatar.position) and m.nearby_harvest_staff()==null,"physical exit")
 await walk(Vector2(18.25,52.3));await walk(Vector2(18.25,49.0));await walk(Vector2(35,49.0));await walk(Vector2(0,49.0))
 check(m.recovery_count==0 and not h.covered(m.avatar.position),"old z49 corridor remains open in both directions")
 print("PASS V74 casa de cosecha ",hz," Hz ",checks," checks ",walked," m real touch")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
