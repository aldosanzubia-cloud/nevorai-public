extends SceneTree
var m
var medic
var amb
var previous_amb:=Vector3.ZERO
var previous_amb_valid:=false
var swept_checks:=0
var box:BoxShape3D
var pose_checks:=0
var st
var path:String
var checks:=0
var failures:Array[String]=[]
var previous_medic:=Vector3.ZERO
var settled:=false
var service_sample_count:=0
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty() and args[0] in ["30","60"]:
  Engine.physics_ticks_per_second=int(args[0])
 call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:
  failures.append(label)
  push_error(label)
  quit(1)
  assert(ok,label)
func frames(n:int):
 for i in range(n):
  await physics_frame
  if is_instance_valid(medic):
   if settled:check(medic.position.distance_to(previous_medic)<.21,"Nara physical continuity")
   previous_medic=medic.position;settled=true
   check(m.avatar.position.y>-1.0 and m.recovery_count==0,"floor/recovery")
   service_sample_count+=1
   await check_vehicle()
func check_vehicle():
 if not is_instance_valid(amb):return
 check(amb.enabled and amb.is_visible_in_tree(),"visible enabled ambulance")
 check(amb.collision_layer==4 and amb.collision_mask==7,"ambulance solid body layer/mask")
 var current:Transform3D=amb.global_transform
 if previous_amb_valid:
  check(current.origin.distance_to(previous_amb)<.13,"ambulance continuous movement")
  # Independent swept box through actual geometry. We sample both historical
  # and current transforms; cast_motion rejects any collision during translation.
  var q:=PhysicsShapeQueryParameters3D.new();q.shape=box;q.collision_mask=1;q.exclude=[amb.get_rid()];q.margin=.006
  q.transform=Transform3D(current.basis,previous_amb+Vector3(0,.88,0))
  q.motion=current.origin-previous_amb
  var hit:PackedFloat32Array=amb.get_world_3d().direct_space_state.cast_motion(q)
  check(hit.size()==2 and hit[0]>.999,"independently swept static road clearance")
  swept_checks+=1
  var qp:=PhysicsShapeQueryParameters3D.new();qp.shape=box;qp.collision_mask=7;qp.exclude=[amb.get_rid()]
  qp.transform=Transform3D(current.basis,current.origin+Vector3(0,.88,0))
  var intersections:Array=amb.get_world_3d().direct_space_state.intersect_shape(qp,8)
  check(intersections.is_empty(),"no actual static or dynamic body overlap: "+str(intersections.map(func(i):return i.collider.name)))
  pose_checks+=1
 previous_amb=current.origin;previous_amb_valid=true
func wait_ambulance(p:String,limit:=4800):
 for i in range(limit):
  await frames(1)
  if amb.phase==p:return
 check(false,"timed out ambulance in "+amb.phase+" expected "+p)
func check_ambulance_idle():
 await wait_ambulance("idle")
 check(amb.horizontal().distance_to(amb.HOME)<.002,"actual vehicle returned home")
func wait_phase(p:String,limit:=3600):
 for i in range(limit):
  await frames(1)
  if medic.phase==p:return
 check(false,"timed out in phase "+medic.phase+" expected "+p)
func place_player(point:Vector2):
 m.avatar.velocity=Vector3.ZERO
 m.avatar.global_position=Vector3(point.x,m.expansion.ground_height(point.x,point.y)+.15,point.y)
 await frames(30)
 check(m.avatar.is_on_floor(),"fixture player grounded at "+str(point))
func click(b:Button,idx:int):
 var pos:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var e:=InputEventScreenTouch.new();e.position=pos;e.index=idx;e.pressed=pressed;m.get_viewport().push_input(e,true)
 await frames(2)
func phone_open():
 if not m.phone.opened:await click(m.phone.open_button,9)
 check(m.phone.opened,"native phone opened")
func assert_phone_layout():
 # Four landscape safe areas plus portrait. Use actual currently displayed
 # ambulance status; labels may wrap, but must fit and not touch controls.
 var phone:Control=m.phone;var h:Control=m.touch_hud
 for fixture in [
  [Vector2(1280,720),Rect2(0,0,1280,720)],
  [Vector2(844,390),Rect2(22,6,800,372)],
  [Vector2(932,430),Rect2(25,0,882,412)],
  [Vector2(740,360),Rect2(18,5,704,350)],
  [Vector2(320,650),Rect2(0,0,320,650)],
  [Vector2(390,780),Rect2(0,0,390,780)]]:
  h.apply_layout(fixture[0],fixture[1]);m.sync_quality_layout();m.refresh_hud()
  var r:Rect2=phone.status.get_global_rect()
  check(phone.panel_rect.encloses(r),"status stays inside phone panel")
  for b:Button in [phone.medical_button,phone.security_button,phone.close_button]:
   check(not r.intersects(b.get_global_rect()),"ambulance text not overlapping controls")
  check(phone.status.get_minimum_size().y<=r.size.y+.01,"status text wraps inside label "+str(fixture[0]))
 h.update_layout();m.sync_quality_layout();m.refresh_hud()
func phone_close():
 if m.phone.opened:await click(m.phone.close_button,10)
 check(not m.phone.opened,"native phone closed")
func call_aid():
 await phone_open()
 check(not m.phone.medical_button.disabled,"phone aid available")
 await click(m.phone.medical_button,12)
 check(m.phone.busy and m.phone.medical_button.disabled and m.phone.cancel_available,"native request changes phone to busy")
 assert_phone_layout()
 await phone_close()
func cancel_aid():
 await phone_open()
 check(m.phone.cancel_available,"phone cancel available")
 await click(m.phone.security_button,13)
 await phone_close()
func fatigue():
 check(st.health_exposure("player",150.0,1.0,true,false),"synthetic valid fatigue fixture")
 check(st.health_snapshot().vitality==72 and st.health_condition()=="fatigued","actual ledger fatigue")
func check_no_grant(previous:Dictionary, label:String):
 check(st.health_snapshot()==previous.health.player,label+": no treatment")
 check(st.state.credits==previous.credits and st.state.xp==previous.xp and st.state.revision==previous.revision,label+": economy unchanged")
func setup():
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 medic=m.emergency;st=m.pilot_state;amb=medic.ambulance
 box=BoxShape3D.new();box.size=Vector3(1.22,1.6,2.64);previous_amb_valid=false
 settled=false;await frames(60)
func make_wall_between(a:Vector3,b:Vector3)->StaticBody3D:
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
 var c:=CollisionShape3D.new();var s:=BoxShape3D.new();s.size=Vector3(2.0,1.8,.10);c.shape=s;wall.add_child(c)
 var p:Vector3=(a+b)*.5;p.y=m.expansion.ground_height(p.x,p.z)+.9
 wall.position=p
 var v:Vector3=b-a;wall.rotation.y=atan2(v.x,v.z)
 m.world.add_child(wall)
 return wall
func route_blocker(z:float=34.5)->StaticBody3D:
 var wall:=StaticBody3D.new();wall.name="IndependentRoadBlocker";wall.collision_layer=1;wall.collision_mask=0
 var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(1.1,1.8,.16);c.shape=sh;wall.add_child(c)
 wall.position=Vector3(-1.8,m.expansion.ground_height(-1.8,z)+.9,z)
 m.world.add_child(wall)
 return wall
func wait_blocked(minimum:float,limit:=2500):
 for i in range(limit):
  await frames(1)
  if amb.blocked_time>=minimum:return
 check(false,"vehicle never detected deliberate road blocker")
func run():
 path="user://v34_independent_"+str(Time.get_ticks_usec())+".save"
 await setup()
 check(st.state.schema_version==3 and not st.state.has("health"),"untouched baseline schema")
 fatigue()
 var tired:Dictionary=st.state.duplicate(true)
 var temporary_block:=route_blocker();await frames(3)
 await place_player(Vector2(2.7,31.5));await call_aid()
 var serial:int=medic.dispatch_count
 check(serial==1,"one request")
 check(medic.dispatch().contains("activo") and medic.dispatch_count==serial,"repeated request blocked")
 # Move out of range while response runs; actual dispatcher always remains sole health authority.
 await place_player(Vector2(0,28));await wait_blocked(.5)
 var stopped:Vector3=amb.position
 await frames(12);check(amb.position.distance_to(stopped)<.0001 and amb.horizontal().y>34.5+1.32,"temporary obstacle stops movement before penetration")
 check_no_grant(tired,"temporary obstacle")
 check(not amb.art.siren_active,"stopped vehicle has no warning audio intent")
 temporary_block.queue_free();await frames(3)
 # Headless audio intent, original synth stream and volume/suspend controls.
 var siren:AudioStreamPlayer3D=amb.art.siren
 check(is_instance_valid(siren) and siren.stream is AudioStreamWAV and siren.max_polyphony==1,"single bounded 3D siren voice")
 check(siren.stream.mix_rate==22050 and not siren.stream.stereo and siren.stream.get_length()>1.19 and siren.stream.get_length()<1.21,"original short mono warning")
 for i in range(90):
  await frames(1)
  if amb.art.siren_active:break
 check(amb.art.siren_active and not siren.playing,"headless moving warning intent without pretending playback")
 m.audio.set_mode(1,false);await frames(2);var soft:float=siren.volume_db
 m.audio.set_mode(2,false);await frames(2);check(amb.art.siren_active and siren.volume_db>soft,"soft/normal audio gain")
 m.audio.set_mode(0,false);await frames(2);check(not amb.art.siren_active and siren.volume_db<=-80.0,"mute gates siren")
 m.audio.set_mode(2,false);await frames(2)
 amb.art._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT);await frames(2);check(not amb.art.siren_active,"focus out gates siren")
 amb.art._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN);await frames(2);check(amb.art.siren_active,"focus resumes moving warning")
 await wait_phase("waiting");await wait_ambulance("waiting")
 check(amb.site==0 and amb.dispatch_count==1 and amb.arrival_count==1 and amb.horizontal().distance_to(amb.CLINIC)<.002 and not amb.art.siren_active,"vehicle reached first safe stop, silent while waiting")
 check(not medic.rendezvous_ready() and not medic.aid_ready(),"out-of-range arrival cannot treat")
 check(not medic.accept_aid().contains("completada"),"explicit remote aid denied")
 check_no_grant(tired,"distant arrival")
 var changed_keys:Array=st.state.keys().filter(func(k):return st.state[k]!=tired.get(k))
 check(changed_keys.all(func(k):return k in ["local_market_stock","residents"]),"only autonomous market/resident state may change")
 # Place at x=1.3 relative to Nara at x=2.7, then insert controlled line-of-sight obstruction.
 await place_player(Vector2(medic.position.x-1.35,medic.position.z))
 check(medic.rendezvous_ready(),"near grounded fixture")
 var wall:=make_wall_between(m.avatar.global_position,medic.global_position)
 await frames(4)
 check(medic.rendezvous_ready() and not medic.aid_ready(),"fixture wall blocks true LOS")
 check(not medic.accept_aid().contains("completada"),"blocked explicit aid denied")
 check_no_grant(tired,"obstructed arrival")
 wall.queue_free();await frames(4)
 check(medic.aid_ready() and m.offer_btn.visible and not m.offer_btn.disabled,"unobstructed real primary aid action")
 # Wait before consent: arrival, being in range and HUD readiness must not heal.
 await frames(20);check_no_grant(tired,"waiting before consent")
 await click(m.offer_btn,18)
 check(st.health_condition()=="well" and st.health_snapshot().vitality==100 and medic.completed_count==1,"explicit native touch aid succeeds once")
 check(not medic.accept_aid().contains("completada") and medic.completed_count==1 and st.health_snapshot().treatments==1,"repeat treatment rejected")
 check(st.state.credits==tired.credits and st.state.xp==tired.xp and st.state.revision==tired.revision,"treatment no reward")
 await place_player(Vector2(0,28));await wait_phase("idle");await check_ambulance_idle()
 # Second site cancellation and completion without health side effects.
 fatigue();var tired2:Dictionary=st.state.duplicate(true)
 await place_player(Vector2(0,41));await call_aid();check(medic.site==1 and medic.dispatch_count==2,"south call")
 await frames(20);await cancel_aid();check(medic.phase in ["returning","idle"],"south cancellation")
 await place_player(Vector2(0,44));await wait_phase("idle");await check_ambulance_idle()
 check_no_grant(tired2,"canceled outbound")
 await place_player(Vector2(0,41));await call_aid();await place_player(Vector2(0,44));await wait_phase("waiting");await wait_ambulance("waiting")
 check(amb.site==1 and amb.dispatch_count==3 and amb.arrival_count==2 and amb.horizontal().distance_to(amb.SOUTH)<.002,"vehicle reached second safe stop")
 check_no_grant(tired2,"south distant arrival")
 await place_player(Vector2(medic.position.x+1.35,medic.position.z));check(medic.aid_ready(),"south grounded near")
 await click(m.offer_btn,19);check(st.health_snapshot().treatments==2 and medic.completed_count==2,"south explicit single treatment")
 await place_player(Vector2(0,44));await wait_phase("idle");await check_ambulance_idle()
 # Permanent blocker times out after 12 seconds while Nara remains authoritative.
 fatigue();var tired3:Dictionary=st.state.duplicate(true);var block:=route_blocker();await frames(3)
 await place_player(Vector2(2.7,31.5));await call_aid();await place_player(Vector2(0,28))
 await wait_blocked(.5);await wait_ambulance("returning");await check_ambulance_idle()
 check(amb.dispatch_count==4 and amb.arrival_count==2 and medic.dispatch_count==4,"timeout returns ambulance once, no spurious arrival")
 check(medic.phase=="waiting" and not medic.aid_ready(),"Nara independent waiting and far range")
 check_no_grant(tired3,"permanent blockage return")
 await cancel_aid();await wait_phase("idle");check_no_grant(tired3,"Nara cancel after vehicle timeout")
 block.queue_free();await frames(3)
 # A van returning slowly/blocked must not create a second dispatch authority.
 await place_player(Vector2(0,41));await call_aid();await place_player(Vector2(0,44))
 await wait_phase("waiting");await wait_ambulance("waiting")
 var return_block:=route_blocker(38.8);await frames(3)
 await cancel_aid()
 check(medic.dispatch().contains("activo") and medic.dispatch_count==5,"duplicate request denied during Nara return")
 await wait_phase("idle");await wait_blocked(.5)
 check(amb.phase=="returning","van still returning behind deliberate obstruction")
 await place_player(Vector2(2.7,31.5));await call_aid();await place_player(Vector2(0,28))
 check(medic.dispatch_count==6 and amb.dispatch_count==5 and amb.phase=="returning","one Nara dispatch, old van completes return first")
 check(medic.dispatch().contains("activo") and medic.dispatch_count==6,"duplicate of new dispatch denied")
 return_block.queue_free();await frames(3)
 await wait_phase("waiting");await wait_ambulance("waiting")
 check(amb.dispatch_count==6 and amb.arrival_count==4 and amb.site==0,"queued support starts once after actual return")
 check_no_grant(tired3,"new call after old blocked return")
 await cancel_aid();await wait_phase("idle");await check_ambulance_idle()
 var exact:Dictionary=st.state.duplicate(true);var bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free();await setup()
 check(st.state==exact and FileAccess.get_file_as_bytes(path)==bytes,"exact reload")
 check(medic.dispatch_count==0 and medic.completed_count==0 and medic.phase=="idle" and amb.phase=="idle" and amb.dispatch_count==0,"session-only dispatch restarts")
 check(st.validate_snapshot(st.state),"save ledger remains valid")
 root.remove_child(m);m.free()
 for suf in ["",".bak",".tmp"]:DirAccess.remove_absolute(path+suf)
 print("PASS independent health+phone+vehicle (physics ",Engine.physics_ticks_per_second," Hz): ",checks," assertions, ",service_sample_count," physics ticks, ",swept_checks," swept casts, ",pose_checks," actual pose overlap checks, ", failures.size()," failures")
 quit(0 if failures.is_empty() else 1)
