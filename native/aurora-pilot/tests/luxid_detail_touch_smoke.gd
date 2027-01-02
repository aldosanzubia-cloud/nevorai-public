extends SceneTree
## Actual app shell and touch-driven route at 30/60 Hz. No phone measurements.
var host
var m
var hz:=60
var checks:=0
var walked:=0.0
var pet
var wildlife
var pet_prev:=Vector2.ZERO
var wildlife_prev:=Vector2.ZERO
var track_animals:=false
var art_tick:=0
var foot_samples:=0
var lowest:=INF
var stance_high:=0.
var follow_near_frames:=0
var path:="user://v70_fauna_"+str(Time.get_ticks_usec())+".save"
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
 if is_instance_valid(pet):
  for animal in [pet,wildlife]:
   check(animal.person.position.is_finite() and animal.field.grow(.05).has_point(animal.point()) and animal.person.global_position.y>-1.0,"animal finite and in habitat")
  if track_animals:
   check(pet.point().distance_to(pet_prev)<.13 and wildlife.point().distance_to(wildlife_prev)<.13,"bounded physical animal displacement at actual tick")
  pet_prev=pet.point();wildlife_prev=wildlife.point();track_animals=true
  art_tick+=1
  if pet.art.detail_active and pet.following:follow_near_frames+=1
  if art_tick%maxi(1,hz/5)==0:
   for animal in [pet,wildlife]:
    if not animal.person.is_on_floor() or not animal.art.detail_active:continue
    for j in range(4):
     var part:MeshInstance3D=animal.art.legs[j]
     var vs:PackedVector3Array=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
     var lo:=INF
     for p in vs:
      if p.y>-.38:continue
      var w:=part.to_global(p)
      var q:=PhysicsRayQueryParameters3D.create(w+Vector3.UP*.4,w-Vector3.UP*.4,1)
      q.exclude=[animal.person.get_rid(),m.avatar.get_rid()]
      var hit:Dictionary=m.get_world_3d().direct_space_state.intersect_ray(q)
      if hit.is_empty():continue
      var gap:float=w.y-hit.position.y
      foot_samples+=1;lo=minf(lo,gap);lowest=minf(lowest,gap)
     if is_finite(lo):
      check(lo>=-.004,"actual world floor penetration <=4mm")
      var phase:float=animal.art.phase+(PI if j in [1,2] else 0.)
      if sin(phase)<=0. or animal.art.gait<.03:stance_high=maxf(stance_high,lo)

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

func approach_nilo():
 # Re-check the actual animal location rather than warp its body.
 for i in range(3):
  if pet.ready_action(false)!="":break
  var p:Vector2=pet.point()
  await walk(p+Vector2(1.25,0))
  await frames(hz/4)
 check(pet.ready_action(false)==pet.INVITE and m.offer_btn.visible and m.offer_btn.text==pet.INVITE,"nearby actual invitation")
func geometry(animal:Node3D):
 var total:=0
 check(animal.art.parts.size()==7 and animal.art.surfaces==7,"seven original opaque batches")
 for part in animal.art.parts:
  check(part.mesh.get_surface_count()==1 and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"single surface no shadow pass")
  var arr:Array=part.mesh.surface_get_arrays(0)
  var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
  var colors:PackedColorArray=arr[Mesh.ARRAY_COLOR]
  check(verts.size()==normals.size() and colors.size()==verts.size(),"explicit vertex normals and coat colors")
  total+=indices.size()/3
  for index in range(0,indices.size(),3):
   var a:int=indices[index];var b:int=indices[index+1];var c:int=indices[index+2]
   check((verts[b]-verts[a]).cross(verts[c]-verts[a]).length()>.0000001,"nondegenerate original mesh")
   check((verts[b]-verts[a]).cross(verts[c]-verts[a]).dot(normals[a]+normals[b]+normals[c])<0.0,"clockwise outward facing")
 check(total==animal.art.triangles and total<=2400,"bounded actual triangles")

func run():
 var fixture=load("res://scripts/synthetic_state.gd").new()
 fixture.enable_local_save(path)
 check(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID,fixture.ECHO_POINT,true,true),"valid previous save")
 # Use a valid already-completed autonomous resident transaction to isolate
 # byte comparisons from Sair's independent market receipt/return.
 check(fixture.resident_purchase(fixture.SAIR_ID,fixture.MARKET_POINT,true) and fixture.resident_returned(fixture.SAIR_ID,fixture.HOME_POINT,true),"synthetic Sair completed prior transaction")
 host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate();host.local_save_test_path=path;root.add_child(host)
 m=host.aurora
 await frames(hz)
 check(host.mode=="aurora" and m.luxids.size()==2,"real startup and fauna")
 pet=m.luxids[0];wildlife=m.luxids[1]
 check(pet.creature_name=="Nilo" and wildlife.creature_name=="Liria" and wildlife.wild and not pet.wild,"unique identities")
 check(pet.person.collision_layer==0 and wildlife.person.collision_layer==0 and pet.person.collision_mask==1 and wildlife.person.collision_mask==1,"nonblocking fauna and physical static floor")
 for a in m.luxids:
  geometry(a)
  check(a.person.is_on_floor() and not a.following and a.ready_action(false)=="","grounded independent critter, distant no invite")
 m.weather.set_process(false);m.weather.apply_phase(0.0)
 m.quality.set_mode(2,false)
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(-5.5,26.0))
 await walk(Vector2(-8.6,25.9))
 await approach_nilo()
 check(pet.art.detail_active and pet.art.triangles==3496,"real close Alto arrival activates original anatomy")
 check(wildlife.travelled>.6 and wildlife.reached>0 and wildlife.person.is_on_floor(),"actual roaming wildlife")
 var ledger:Dictionary=m.pilot_state.state.duplicate(true)
 var primary:=FileAccess.get_file_as_bytes(path)
 var backup:=FileAccess.get_file_as_bytes(path+".bak")
 await tap(m.offer_btn)
 check(pet.following and pet.invites==1 and "acompaña" in m.dialogue_label.text,"voluntary touch invitation")
 check(m.pilot_state.state==ledger and FileAccess.get_file_as_bytes(path)==primary and FileAccess.get_file_as_bytes(path+".bak")==backup,"invitation does not transact or save")
 var before:Vector2=pet.point()
 var initial_travel:float=pet.travelled
 await walk(Vector2(-8.3,28.9));await frames(hz)
 check(pet.following and pet.travelled-initial_travel>1.0 and pet.point().distance_to(before)>1.0 and pet.distance()<2.2 and pet.person.is_on_floor(),"physical follow reaches player, no teleport")
 check(not wildlife.following and wildlife.invites==0,"wild animal never forced to follow")
 var position:Vector2=pet.point()
 var gait:float=pet.art.phase
 await tap(m.phone.open_button)
 check(m.phone.opened and m.luxid_action()=="","phone modal blocks")
 await frames(hz)
 check(position.distance_to(pet.point())<.035 and absf(gait-pet.art.phase)<.001 and pet.following,"modal freezes physical companion without abandoning")
 await tap(m.phone.close_button)
 await frames(hz/2)
 # Priority is checked live, even if old action text is still cached.
 var old_phase:String=m.meteorite.phase
 m.meteorite.phase="warning"
 check(m.cooperation_blocked_now() and pet.ready_action(true)=="" and m.luxid_action()=="" and pet.interact(pet.RELEASE,true)=="","meteorite blocks stale release")
 m.meteorite.phase=old_phase
 # This is a synthetic health-dose boundary, not a claim of actual exposure.
 m.health.player_dose=36.0
 check(m.cooperation_blocked_now() and m.luxid_action()=="" and pet.interact(pet.RELEASE,true)=="","health priority gate")
 await frames(hz/3)
 check(pet.following and position.distance_to(pet.point())<.05,"health priority holds companion position")
 m.health.player_dose=0.0
 await frames(4)
 check(pet.following and m.offer_btn.text==pet.RELEASE and m.offer_btn.visible,"release remains available after modal")
 ledger=m.pilot_state.state.duplicate(true);primary=FileAccess.get_file_as_bytes(path);backup=FileAccess.get_file_as_bytes(path+".bak")
 await tap(m.offer_btn)
 check(not pet.following and pet.returning and pet.releases==1,"optional release")
 check(m.pilot_state.state==ledger and FileAccess.get_file_as_bytes(path)==primary and FileAccess.get_file_as_bytes(path+".bak")==backup,"release no ledger mutation")
 await frames(hz*4)
 await approach_nilo()
 await tap(m.offer_btn)
 check(pet.following and pet.invites==2,"can voluntarily invite again")
 await walk(Vector2(-5.7,26.0));await frames(hz)
 check(not pet.following and m.luxid_action()=="","leaving habitat automatically disengages")
 await walk(Vector2(-2.0,26.0));await frames(hz/2)
 check(m.offer_btn.text==m.ARENA_ACTION and m.offer_btn.visible,"optional arena retains priority")
 var prior_node=pet;var prior_wild=wildlife;var before_arena:Vector3=pet.person.position
 var invites_before:int=pet.invites
 ledger=m.pilot_state.state.duplicate(true);primary=FileAccess.get_file_as_bytes(path);backup=FileAccess.get_file_as_bytes(path+".bak")
 await tap(m.offer_btn,true)
 for i in range(hz):
  if host.mode=="arena":break
  await physics_frame
 check(host.mode=="arena" and not m.is_inside_tree(),"actual scene boundary")
 before_arena=pet.person.position
 for i in range(12):await physics_frame
 check(pet.person.position==before_arena,"animal frozen outside arena")
 track_animals=false
 var return_btn:Button=host.arena.hud.btn_return_aurora
 var p:=return_btn.get_global_rect().get_center()
 touch(p,true,22);await physics_frame;touch(p,false,22)
 for i in range(hz*2):
  if host.mode=="aurora" and not m.arena_input_locked:break
  await physics_frame
 check(host.mode=="aurora" and m==host.aurora and m.luxids[0]==prior_node and m.luxids[1]==prior_wild and pet.invites==invites_before,"same fauna instances after arena")
 check(m.pilot_state.state==ledger and FileAccess.get_file_as_bytes(path)==primary and FileAccess.get_file_as_bytes(path+".bak")==backup,"arena and fauna preserve ledger")
 check(foot_samples>2000 and follow_near_frames>hz and lowest>=-.004 and stance_high<.040,"physical near art contact in actual touch follow route")
 print("NEAR actual floor samples ",foot_samples," lowest ",lowest," stance max ",stance_high," follow detail frames ",follow_near_frames)
 print("PASS V70 Lúxidos ",hz,"Hz ",checks," checks, ",walked," m actual touch; animal geometry ",pet.art.triangles+wildlife.art.triangles," triangles / 14 surfaces; Nilo travelled ",pet.travelled," Liria ",wildlife.travelled)
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
