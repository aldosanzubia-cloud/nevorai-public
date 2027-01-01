extends SceneTree
## Independent verification through actual shared physics/cover/weather/foley,
## local save and native viewport touch. Fixed simulation Hz is not handset FPS.
var m
var life
var members:Array
var shelter
var hz:=60
var checks:=0
var walked:=0.0
var min_gap:=INF
var max_step:=0.0
var track:=false
var exposed:=[]
var witnessed:=[]
var path:String
var initial:Dictionary
var primary:PackedByteArray
var backup:PackedByteArray
const HOME_A:=Vector2(3.1,51.65)
const HOME_B:=Vector2(8.0,51.65)
const BOUND_A:=Vector2(3.1,53.4)
const BOUND_B:=Vector2(8.0,53.4)
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func pos(n:Node3D)->Vector2:return Vector2(n.global_position.x,n.global_position.z)
func point(p:Vector2)->Vector3:
 return Vector3(p.x,m.expansion.ground_height(p.x,p.y)+.055,p.y)
func touch(i:int,p:Vector2,pressed:bool,canceled:bool=false):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func step():
 var p:=pos(m.avatar)
 var old:Array=[]
 if track:
  for n in members:old.append(pos(n))
 await physics_frame
 var actual:=pos(m.avatar).distance_to(p);walked+=actual
 check(actual<.24 and m.recovery_count==0,"continuous actual touch avatar movement")
 if track:
  for j in range(members.size()):
   var n:CharacterBody3D=members[j]
   var moved:=pos(n).distance_to(old[j]);max_step=maxf(max_step,moved)
   check(moved<.13 and n.is_on_floor() and is_finite(n.position.y),"grounded physical civilian movement "+str(n.name)+" at "+str(n.position))
   if not m.covered_civic_space(n.global_position):exposed[j]=true
   if n.phase=="rain_pause":
    check(m.covered_civic_space(n.global_position),"civilian never reports refuge without actual shared physical cover "+str(n.name))
    witnessed[j]=true
  var gap:=pos(members[0]).distance_to(pos(members[1]));min_gap=minf(min_gap,gap)
  check(gap>=.47,"civilian capsules maintain separation "+str(gap))
  if m.avatar.is_on_floor():
   for n in members:
    check(pos(m.avatar).distance_to(pos(n))>=.40,"avatar/civilian never physically interpenetrate horizontally")
func frames(n:int):
 for i in range(n):await step()
func walk(target:Vector2,check_arrival:=true):
 print("walk target ",target)
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var prev:=Vector2.ZERO
 touch(21,anchor,true)
 var arrived:=false
 for i in range(hz*35):
  var d:=target-pos(m.avatar)
  if d.length()<.13:arrived=true;break
  var local:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joystick:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(d.length()*1.7,.4,1.0)
  drag(21,anchor+joystick,joystick-prev);prev=joystick
  check(m.move_id==21 and m.touch_move.length()>.12,"actual native touch joystick captured")
  await step()
 touch(21,anchor+prev,false);await frames(ceili(hz*.35))
 if check_arrival:check(arrived and pos(m.avatar).distance_to(target)<.30 and m.avatar.is_on_floor() and m.move_id<0,"reached actual physical destination "+str(target)+" got "+str(m.avatar.position))
func weather(t:float):
 m.weather.apply_phase(t);m.weather._process(0.0)
func covered(p:Vector3,wanted:bool,msg:String):
 check(m.covered_civic_space(p)==wanted,msg+" main predicate")
 check(m.weather.inside_shelter_at(p)==wanted,msg+" weather predicate")
 check(m.audio.inside_any_shelter(p)==wanted,msg+" foley predicate")
func roof(p:Vector3)->Dictionary:
 # Ray directed downward from above to distinguish real, solid roof from
 # decorative mesh or a volume-only shelter. End above ground/actor's head.
 return m.avatar.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*6.0,p+Vector3.UP*.75,1))
func unchanged(msg:String):
 check(m.pilot_state.state==initial,msg+" exact state")
 check(FileAccess.get_file_as_bytes(path)==primary,msg+" exact save")
 check(FileAccess.get_file_as_bytes(path+".bak")==backup,msg+" exact backup")
func mesh_data(n:Node)->Dictionary:
 var tri:=0;var surfaces:=0;var nodes:=0
 if n is MeshInstance3D and is_instance_valid(n.mesh):
  nodes+=1
  for s in range(n.mesh.get_surface_count()):
   var a:Array=n.mesh.surface_get_arrays(s)
   var idx=a[Mesh.ARRAY_INDEX];var vertices=a[Mesh.ARRAY_VERTEX]
   tri+=int((idx.size() if idx!=null and idx.size()>0 else vertices.size())/3)
   surfaces+=1
 for c in n.get_children():
  var x:=mesh_data(c);tri+=x.tri;surfaces+=x.surfaces;nodes+=x.nodes
 return {"tri":tri,"surfaces":surfaces,"nodes":nodes}
func run():
 path="user://v62-qa-"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 m.weather.set_process(false);weather(0)
 m.resident.set_physics_process(false);m.audio.set_mode(2,false)
 await frames(hz)
 life=m.get("plaza_life");check(is_instance_valid(life) and life.enabled,"actual plaza integrated")
 members=life.members;check(members.size()==2,"original pair preserved")
 check(members[0].route[0]==HOME_A and members[1].route[0]==HOME_B,"old home stations retained")
 check(members[0].route[1]==BOUND_A and members[1].route[1]==BOUND_B,"old dry route endpoints retained")
 for n in members:
  check(n.collision_layer==4 and n.collision_mask==7,"original physical NPC collision")
  exposed.append(false);witnessed.append(false)
 track=true
 initial=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(initial,m.pilot_state.validate_snapshot),"valid isolated save")
 primary=FileAccess.get_file_as_bytes(path);backup=FileAccess.get_file_as_bytes(path+".bak")
 check(not primary.is_empty(),"save bytes exist")
 # Both civilians must still perform their original dry routine and meeting.
 var dry0:int=life.meetings
 await frames(hz*28)
 check(life.meetings>dry0,"both physically complete original dry encounter")
 check(exposed[0] and exposed[1],"both actually leave roof on dry routine")
 for h in [HOME_A,HOME_B]:
  var p:=point(h)
  covered(p,true,"authored refuge station "+str(h))
  var hit:=roof(p)
  check(not hit.is_empty() and is_instance_valid(hit.collider) and hit.position.y>p.y+1.6 and hit.position.y<p.y+5.0,"solid roof above actual bay at "+str(p))
  check(not m.covered_civic_space(hit.position+Vector3.UP*.3),"roof top is not sheltered")
  check(is_instance_valid(m.get("plaza_shelter")),"main shelter field integrated")
  shelter=m.get("plaza_shelter")
  check(shelter.is_ancestor_of(hit.collider) or hit.collider==shelter,"solid roof belongs to new shelter")
  print("ROOF ",h," ",hit.collider.get_path()," top ",hit.position)
 geometry_probe()
 for x in [0.0,3.1,5.5,8.0,15.5]:
  covered(point(Vector2(x,49.0)),false,"old open z49 corridor "+str(x))
 # Weather while remote: actual phase change, no relocation or forced NPC state.
 var old:=[]
 for n in members:old.append(n.travelled)
 weather(35)
 check(m.weather.rain_strength>.95 and m.weather.weather_name=="Tormenta eléctrica","real climate phase strength")
 var frozen_meetings:int=life.meetings
 await frames(hz*14)
 check(life.rain_active and life.meetings==frozen_meetings,"no dry meeting completion during rain")
 for j in range(2):
  var n=members[j];check(n.phase=="rain_pause" and n.arrived() and witnessed[j],"actual sheltered citizen arrived "+str(n.name))
  covered(n.global_position,true,"actual settled civilian "+str(n.name))
  var hit:=roof(n.global_position)
  check(not hit.is_empty() and hit.position.y>n.position.y+1.6,"actual occupied point beneath solid roof")
  check(n.travelled-old[j]>.5 and n.travelled-old[j]<10.0,"both civilians physically return, no teleport, bounded path")
  print(n.name," rain bay ",n.position," physical travel since storm ",n.travelled-old[j])
 var at:=[pos(members[0]),pos(members[1])]
 await frames(hz*2)
 for j in range(2):check(pos(members[j]).distance_to(at[j])<.05,"actual shelter idles without drift")
 unchanged("far dry and storm routine")
 # Touch route to the old promenade then physically enter an unoccupied bay,
 # leaving the two citizen capsules and old route clear.
 await walk(Vector2(0,m.avatar.position.z));await walk(Vector2(0,49.0));await walk(Vector2(15.5,49.0));await walk(Vector2(0,49.0));await walk(Vector2(5.55,49.0))
 check(not m.covered_civic_space(m.avatar.global_position),"open corridor still outside")
 m.weather._process(0.0);await frames(hz)
 check(m.weather._rain.emitting and m.audio._open_gain>.9 and m.audio._shelter_gain<.02,"real outdoor rain/foley")
 await player_entry_exit()
 var meetings:int=life.meetings
 weather(0);await frames(hz*24)
 check(not life.rain_active and life.meetings>meetings,"clear weather resumes paired social routine")
 for n in members:check(n.phase not in ["rain_pause","rain_return"],"old routine resumes")
 unchanged("all walk, weather and shelter behavior read-only")
 await occupancy_case()
 unchanged("player occupancy does not corrupt saves")
 var geo:=mesh_data(shelter)
 check(geo.tri>0 and geo.tri<=1600 and geo.surfaces<=8,"bounded original shelter mesh batches")
 print("SHELTER tree ",shelter.get_path()," mesh stats ",geo)
 print("PASS V62 shelter independent ",hz," Hz ",checks," checks; player ",walked,"m actual touch; max citizen step ",max_step,"; min gap ",min_gap,"; meetings ",life.meetings,"; no handset FPS/raster")
 root.remove_child(m);m.free();for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
func player_entry_exit():
 # Specific points adapted to the authored opening after frozen inspection.
 await walk(Vector2(2.55,49.0))
 await walk(Vector2(2.55,51.15))
 covered(m.avatar.global_position,true,"actual explorer covered")
 var hit:=roof(m.avatar.global_position)
 check(not hit.is_empty() and hit.position.y>m.avatar.position.y+1.6,"explorer beneath real roof")
 m.health.player_dose=8.0
 m.weather._process(0.0);await frames(hz*2)
 check(not m.weather._rain.emitting and not m.weather._rain.visible and m.weather.rain_strength>.95,"shelter suppresses local rain but leaves global storm")
 check(m.audio._open_gain<.02 and absf(m.audio._shelter_gain-.34)<.02,"shared indoor foley attenuation")
 check(m.health.player_dose<7.5 and m.pilot_state.health_condition()=="well","shelter existing health dose decays, no treatment")
 await walk(Vector2(2.55,49.0));m.weather._process(0.0);await frames(hz)
 covered(m.avatar.global_position,false,"explorer physically exited")
 check(m.weather._rain.emitting and m.audio._open_gain>.9 and m.audio._shelter_gain<.02,"open storm effects resume")

func occupancy_case():
 # Occupied designated bay: use actual touch, not teleport or state changes.
 # Wait until Nemi is physically away from her return stop, then enter it.
 await walk(Vector2(3.1,49.0))
 var n=members[0]
 for k in range(hz*18):
  if pos(n).distance_to(HOME_A)>1.50:break
  await step()
 check(pos(n).distance_to(HOME_A)>1.45,"Nemi is actually away from its home bay")
 await walk(HOME_A)
 covered(m.avatar.global_position,true,"explorer can occupy a vacant bay")
 weather(35);await frames(hz*5)
 check(n.player_distance()>=.40 and pos(m.avatar).distance_to(HOME_A)<.27,"human and civilian physically avoid occupied bay")
 # Occupancy may cause waiting under cover or outside it; a claimed pause
 # is already checked against actual shared cover on every physics frame.
 await walk(Vector2(3.1,49.0));await frames(hz*12)
 check(n.phase=="rain_pause" and n.arrived() and m.covered_civic_space(n.global_position),"occupied bay becomes available and civilian eventually shelters")
 weather(0);await frames(hz*15)
 check(n.phase not in ["rain_return","rain_pause"],"normal routine resumes after occupied bay detention")

func geometry_probe():
 check(is_instance_valid(shelter) and shelter.enabled,"new physical shelter enabled")
 check(shelter.solid.collision_layer==1 and shelter.solid.collision_mask==6,"roof and post physics layers")
 check(shelter.solid.get_child_count()==shelter.collider_count and shelter.collider_count>=12 and shelter.collider_count<=20,"bounded physical form count")
 var spatial=m.avatar.get_world_3d().direct_space_state
 var covered_samples:=0
 for centre in [3.1,8.0]:
  for ix in range(9):
   for iz in range(7):
    var p:=point(Vector2(centre+lerpf(-1.01,1.01,ix/8.0),lerpf(50.89,52.48,iz/6.0)))
    covered(p,true,"interior shelter sample")
    var hit:=roof(p)
    check(not hit.is_empty() and hit.collider==shelter.solid and hit.position.y>=p.y+1.85,"coverage has actual solid roof along sample column "+str(p))
    covered(hit.position+Vector3.UP*.08,false,"roof-top sample")
    covered_samples+=1
  for z_post in [50.91,52.47]:
   var post:=point(Vector2(centre+(-1.04 if centre==3.1 else 1.04),z_post))+Vector3.UP*.95
   var hit:Dictionary=spatial.intersect_ray(PhysicsRayQueryParameters3D.create(post-Vector3.RIGHT*.35,post+Vector3.RIGHT*.35,1))
   check(not hit.is_empty() and hit.collider==shelter.solid,"cantilever post is physically solid")
 for x in range(24):
  var p:=point(Vector2(lerpf(1.0,10.0,x/23.0),49.0))
  var hit:=roof(p)
  check(hit.is_empty() or hit.collider!=shelter.solid,"new structure never occupies old corridor")
 var geo:=mesh_data(shelter)
 check(geo.tri==shelter.triangles and geo.surfaces==shelter.surfaces and geo.surfaces==2,"mesh geometry measured, two batches")
 print("GEOMETRY ",covered_samples," exact roof/cover columns; ",geo," ",shelter.collider_count," physical shapes")
