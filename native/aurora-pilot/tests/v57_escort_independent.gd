extends SceneTree
## Independent integration QA. Logical layouts and real main viewport touch;
## no Android raster or handset performance measurement.
var m
var mm
var hz:=60
var checks:=0
var walked:=0.0
var driven:=0.0
var mission
var guard
var guard_walked:=0.0
var guard_samples:=0
var max_guard_step:=0.0
var monitor:=false
const D=preload("res://scripts/aurora_district_expansion.gd")
const State=preload("res://scripts/synthetic_state.gd")
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func touch(i:int,p:Vector2,pressed:bool,canceled:=false):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d
 m.get_viewport().push_input(e,true)
func tap(i:int,p:Vector2):
 touch(i,p,true);touch(i,p,false)
func tap_button(b:Button):
 var p:=b.get_global_rect().get_center();touch(22,p,true);await physics_frame;touch(22,p,false);await physics_frame
func step():
 var old:Vector3=m.avatar.position
 var r0:Vector3=m.rover.position
 var mounted:bool=m.rover.riding
 var g0:=Vector3.ZERO
 if monitor:g0=guard.global_position
 await physics_frame
 if monitor:
  var gd:float=guard.global_position.distance_to(g0)
  guard_walked+=gd;guard_samples+=1;max_guard_step=maxf(max_guard_step,gd)
  check(gd<.18,"continuous physical guardian movement")
 var d:=Vector2(m.avatar.position.x-old.x,m.avatar.position.z-old.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2,"no recovery")
 if mounted and m.rover.riding:
  driven+=Vector2(m.rover.position.x-r0.x,m.rover.position.z-r0.z).length()
  check(d<.24 and m.avatar.position.distance_to(m.rover.rider_position())<.0001,"continuous physical rider")
 elif not mounted and not m.rover.riding:
  walked+=d
  check(d<.24,"continuous foot travel")
func frames(n:int):
 for i in range(n):await step()
func verify_position():
 if not mm.visible:return
 mm.sample_now()
 var pos:=Vector2(m.avatar.global_position.x,m.avatar.global_position.z)
 check(mm.player_point.distance_to(pos)<.03,"sample actual actor position")
 var n:Node3D=m.rover if m.rover.riding else m.body_visual
 var d:Vector3=-n.global_transform.basis.z
 var h:=Vector2(d.x,d.z).normalized()
 check(mm.player_direction.distance_to(h)<.02,"sample actual actor direction "+str(h)+" got "+str(mm.player_direction))
 check(mm.plot_to_world(mm.world_to_plot(pos)).distance_to(pos)<.001,"metric projection inverse")
func oracle_data():
 var a:=Rect2(-24,-21,48,76)
 var b:=Rect2(24,30,20,25)
 check(mm.main_bounds==a and mm.east_bounds==b and mm.world_bounds==a.merge(b),"exact actual district bounds")
 check(m.expansion.matched_context and m.expansion.east_pocket_enabled,"live world matches authored context")
 check(m.world.get_node_or_null("ExpandedGround")==null or m.expansion.ground_faces>0,"real terrain")
 check(mm.inside_map(Vector2(0,0)) and mm.inside_map(Vector2(43,54)) and not mm.inside_map(Vector2(30,0)) and not mm.inside_map(Vector2(-25,0)),"L-shaped actual map not bounding rectangle")
 var landscape:Node=m.world.get_node("AuroraLandscape")
 check(mm.routes.size()==landscape.route_points.size() and mm.routes.size()==6,"six actual paths")
 for i in range(mm.routes.size()):
  check(mm.routes[i]==PackedVector2Array(landscape.route_points[i]),"route matches world source")
  for p in mm.routes[i]:
   check(mm.inside_map(p),"route inside verified zone")
   check(mm.plot_to_world(mm.world_to_plot(p)).distance_to(p)<.001,"route transform exact")
 var expected:Dictionary={}
 for row in [["M",m.world.get_node("MarketFloor")],["C",m.world.get_node("ClinicFloor")],["B",m.bank.branch_host],["P",m.police_station]]:
  var p:Vector3=row[1].global_position;expected[row[0]]=Vector2(p.x,p.z)
 expected["A"]=State.CITY_HALL_POINT
 var c:Vector2=m.observatory.PLOT.get_center()
 var p3:Vector3=m.observatory.to_global(Vector3(c.x,m.observatory.FLOOR,c.y))
 expected["O"]=Vector2(p3.x,p3.z)
 expected["D"]=m.civic_buildings.STATIONS["depot"];expected["T"]=m.civic_buildings.STATIONS["workshop"]
 check(mm.landmarks.size()==8,"all eight actual POIs")
 for p in mm.landmarks:
  check(expected.has(p.id) and expected[p.id].distance_to(p.point)<.001,"POI actual location "+str(p.id))
  check(p.label.length()>0 and mm.inside_map(p.point),"label + valid location")
  expected.erase(p.id)
 check(expected.is_empty(),"no invented/missing POI")
 var road_expected:Array[PackedVector2Array]=[]
 for cnode in m.world.get_node("OriginalWorldContext").get_children():
  if not cnode is MeshInstance3D:continue
  if not (str(cnode.name).begins_with("Context_asphalt_") or str(cnode.name).begins_with("Context_plain_asphalt_")):continue
  var mesh:Mesh=cnode.mesh
  for i in range(mesh.get_surface_count()):
   var vertices:PackedVector3Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
   var inds:PackedInt32Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] if mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   if inds.is_empty():
    for j in range(vertices.size()):inds.append(j)
   for j in range(0,inds.size(),3):
    var poly:=PackedVector2Array()
    for k in range(3):
     var q:Vector3=cnode.to_global(vertices[inds[j+k]])
     poly.append(Vector2(q.x,q.z))
    if absf((poly[1]-poly[0]).cross(poly[2]-poly[0]))<=.000001:continue
    if mm.inside_map(poly[0]) and mm.inside_map(poly[1]) and mm.inside_map(poly[2]):road_expected.append(poly)
 check(mm.road_polygons.size()==road_expected.size() and road_expected.size()>0,"exact actual projected road triangles "+str(mm.road_polygons.size())+" expected "+str(road_expected.size()))
 for p in mm.road_polygons:
  check(road_expected.has(p),"road agrees with actual rendered ground mesh")
  road_expected.erase(p)
func layout(v:Vector2,s:Rect2,expected:bool):
 m.touch_hud.apply_layout(v,s);m.sync_quality_layout();m.refresh_hud();await frames(2)
 check(mm.available==expected and mm.toggle.visible==expected,"availability "+str(v)+" expected "+str(expected)+" actual "+str(mm.available))
 if not expected:
  check(not mm.visible,"hidden when crowded")
  return
 var h=m.touch_hud
 var r:Rect2=mm.get_global_rect();var t:Rect2=mm.toggle.get_global_rect()
 check(mm.visible and s.encloses(r) and s.encloses(t) and not t.intersects(r),"contained and disjoint map toggle")
 var occupied=[h.status_panel,h.dialogue.get_global_rect(),h.look_hint.get_global_rect(),h.move_hint.get_global_rect(),m.phone.open_button.get_global_rect(),m.quality.panel.get_global_rect()]
 for b in h.tracked_buttons:
  if b!=mm.toggle:occupied.append(b.get_global_rect())
 for a in occupied:
  check(not t.intersects(a) and not r.intersects(a),"no actual occupied rectangle overlap "+str(a))
 check(mm.mouse_filter==Control.MOUSE_FILTER_IGNORE and not h.is_ui_hit(r.get_center()),"map passive, no camera blockage")
 check(h.button_at(t.get_center())==mm.toggle,"toggle is actual input target")
 var scale:float=mm.ui_scale
 var font_size:=maxi(10,roundi(13*scale))
 var font:=ThemeDB.fallback_font
 for i in range(mm.landmarks.size()):
  var l:Dictionary=mm.landmarks[i]
  check(font.get_string_size(l.label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<=mm.size.x-198*scale,"legend label within panel")
  for j in range(i+1,mm.landmarks.size()):
   check(mm.world_to_plot(l.point).distance_to(mm.world_to_plot(mm.landmarks[j].point))>=14*scale,"landmarks not overpainted")
func walk(target:Vector2):
 print("walk to ",target)
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,p,true)
 var found:=false
 for i in range(hz*35):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var magnitude:=clampf(delta.length()*1.75,.40,1.0)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*magnitude
  drag(21,p+d,d-previous);previous=d
  check(m.move_id==21 and m.touch_move.length()>.12,"real joystick captured")
  await step()
 touch(21,p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"walk milestone "+str(target)+" actual "+str(m.avatar.position))
 verify_position()
func actor_pos(n:Node3D)->Vector2:
 return Vector2(n.global_position.x,n.global_position.z)
func approach_guard():
 print("approach ",guard.global_position," player ",m.avatar.global_position)
 # The actual player crosses the existing southern path; guardian keeps patrolling.
 for k in range(12):
  if m.offer_btn.visible and m.offer_btn.text=="Escoltar a Aylin":return
  var gp:=actor_pos(guard)
  var target:=gp+Vector2(-1.35,0)
  await walk(target)
  if m.offer_btn.visible and m.offer_btn.text=="Escoltar a Aylin":return
 check(false,"cannot locate contextual escort through actual touch movement")
func full_layout():
 var h=m.touch_hud
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,8,984,580)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1]);m.sync_quality_layout();m.refresh_hud();await frames(2)
  var r:Rect2=m.offer_btn.get_global_rect()
  check(m.offer_btn.visible and pair[1].encloses(r),"visible mission action inside safe rectangle")
  check(h.button_at(r.get_center())==m.offer_btn,"actual action target")
  for b in h.tracked_buttons:
   if b!=m.offer_btn and b.is_visible_in_tree():check(not r.intersects(b.get_global_rect()),"no active action overlap "+str(b.name))
  if mm.visible:check(not r.intersects(mm.get_global_rect()),"active action and map disjoint")
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();m.refresh_hud();await frames(2)
func follow_guard():
 print("follow guard ",mission.checkpoints)
 var h=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,p,true)
 var checkpoints_seen:Dictionary={}
 for i in range(hz*100):
  if mission.phase!="active":break
  checkpoints_seen[mission.checkpoint_index]=true
  var gp:=actor_pos(guard);var cp:Vector2=mission.checkpoints[mission.checkpoint_index]
  var along:Vector2=(cp-gp).normalized()
  # Follow physically beside guardian, never walk through collider.
  var player_pos:=actor_pos(m.avatar)
  var side:=Vector2(-along.y,along.x)
  var target:=gp-along*1.3+side*1.05
  # When a target lies across Aylin's capsule, step around the capsule.
  if Geometry2D.get_closest_point_to_segment(gp,player_pos,target).distance_to(gp)<.75:
   var radial:Vector2=(player_pos-gp).normalized()
   var orbit:=Vector2(-radial.y,radial.x)
   if orbit.dot(target-player_pos)<0:orbit=-orbit
   target=gp+radial*1.45+orbit*1.1
  var delta:=target-player_pos
  if i%(hz*10)==0:print("follow ",i," p ",player_pos," g ",gp," d ",player_pos.distance_to(gp)," target ",target," cp ",mission.checkpoint_index)
  var d:=Vector2.ZERO
  if delta.length()>.28:
   var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
   d=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*clampf(delta.length()*.9,.28,.95)
  drag(21,p+d,d-previous);previous=d
  await step()
 touch(21,p+previous,false);await frames(ceili(hz*.35))
 check(mission.phase=="success","physical escort success through touch plan "+str(mission.phase)+" checkpoint "+str(mission.checkpoint_index))
 check(checkpoints_seen.size()>=2,"multiple physical checkpoints")
func run():
 var path:="user://v57_escort_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 await frames(hz)
 mm=m.minimap;mission=m.escort;guard=mission.guardian
 check(is_instance_valid(mission) and is_instance_valid(guard) and guard==m.inhabitants.members[1],"existing Aylin used")
 var snap:Dictionary=m.pilot_state.state.duplicate(true)
 var saved:=FileAccess.get_file_as_bytes(path)
 await layout(Vector2(1280,720),Rect2(0,0,1280,720),true)
 oracle_data()
 check(mission.phase=="idle" and m.offer_btn.text!="Escoltar a Aylin","distant action unavailable")
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 await walk(Vector2(15.5,49))
 await approach_guard()
 check(m.offer_btn.visible and m.offer_btn.text=="Escoltar a Aylin","actual mission offer")
 check(m.talk_btn.visible and m.talk_btn.text=="Hablar con Aylin","normal dialogue intact")
 await full_layout()
 await approach_guard()
 # Canceled and stale action must never start.
 var action:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(24,action,true);touch(24,action,false,true);await frames(1)
 check(mission.phase=="idle","cancel action doesn't activate")
 touch(24,action,true);m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT);m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);touch(24,action,false)
 check(mission.phase=="idle","focus-loss stale release never starts")
 await approach_guard()
 action=m.offer_btn.get_global_rect().get_center()
 var h=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var look:Vector2=mm.get_global_rect().get_center()
 touch(0,p,true);drag(0,p+Vector2(0,-35),Vector2(0,-35));touch(1,look,true);drag(1,look+Vector2(15,0),Vector2(15,0))
 check(m.move_id==0 and m.look_id==1,"move/look active before action")
 touch(2,action,true);touch(2,action,false);await frames(1)
 check(mission.phase=="active","third finger starts escort")
 check(m.move_id==0 and m.look_id==1,"action leaves other touches intact")
 touch(1,look+Vector2(15,0),false);touch(0,p+Vector2(0,-35),false)
 var mouse:=InputEventMouseButton.new();mouse.device=InputEvent.DEVICE_ID_EMULATION;mouse.button_index=MOUSE_BUTTON_LEFT;mouse.position=action;mouse.pressed=true;m.get_viewport().push_input(mouse,true);mouse.pressed=false;m.get_viewport().push_input(mouse,true)
 check(mission.phase=="active","emulated mouse never double triggers")
 check(mission.marker.visible and is_instance_valid(mission.marker),"physical cue during active")
 # Active modal/focus pause freezes the physical mission, not progression.
 monitor=true
 var checkpoint0:int=mission.checkpoint_index
 var lost0:float=mission.lost_seconds
 m.quality.set_menu_open(true);m.refresh_hud();await frames(hz)
 check(mission.phase=="active" and mission.paused and mission.checkpoint_index==checkpoint0 and mission.lost_seconds==lost0 and not mm.visible,"quality panel suspends escort and map")
 m.quality.set_menu_open(false);m.refresh_hud();await frames(2)
 check(not mission.paused and mm.visible,"quality dismissal resumes chosen map")
 m.phone.open();await frames(hz)
 check(mission.phase=="active" and mission.paused and mission.checkpoint_index==checkpoint0 and not mm.visible,"phone modal pauses mission")
 m.phone.close();await frames(2)
 check(not mission.paused and mm.visible,"phone closes resumes mission")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT);await frames(hz)
 check(mission.phase=="active" and mission.paused and mission.checkpoint_index==checkpoint0,"focus loss pauses mission")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames(2)
 check(not mission.paused,"focus restoration releases mission pause")
 await follow_guard()
 check(guard_walked>4.0,"physical guardian travel >4m")
 check(not mission.marker.visible and mission.ready_action()!="cancel","completion removes physical cue and cancel")
 # Hide map explicitly and repeat with no persistent reward or HUD duplication.
 await frames(hz*8)
 var toggle:Vector2=mm.toggle.get_global_rect().get_center()
 tap(25,toggle);await frames(2);check(not mm.visible and not mm.desired_open,"map opted out")
 await approach_guard()
 await tap_button(m.offer_btn)
 check(mission.phase=="active" and not mm.visible,"repeat starts with map off")
 var separation:=actor_pos(guard)
 await walk(Vector2(10,49))
 check(actor_pos(m.avatar).distance_to(actor_pos(guard))>6.0,"physically leave escort radius")
 await frames(hz*8)
 check(mission.phase=="failed" and not mission.marker.visible,"distance failure removes cue")
 check(mission.ready_action().is_empty(),"remote failure cannot restart")
 check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==saved,"failure leaves save and rewards unchanged")
 await frames(hz*8)
 await walk(Vector2(15.5,49))
 await approach_guard()
 await tap_button(m.offer_btn)
 check(mission.phase=="active","restart after failure")
 check(m.offer_btn.text=="Cancelar escolta" and m.offer_btn.visible,"manual abort context")
 await tap_button(m.offer_btn)
 check(mission.phase=="aborted" and not mission.marker.visible,"explicit abort removes cue")
 await frames(hz*8)
 await approach_guard()
 await tap_button(m.offer_btn)
 check(mission.phase=="active" and not mm.visible,"repeat after manual abort, map remains off")
 await follow_guard()
 check(not mission.marker.visible and not mm.visible,"second success with map off")
 tap(25,toggle);await frames(2);check(mm.visible and mm.desired_open,"map opt-in remains available")
 check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==saved,"mission leaves save and rewards unchanged")
 print("PASS independent V57 escort ",hz," Hz ",checks," checks; foot ",walked," m; guardian ",guard_walked," m ",guard_samples," samples max step ",max_guard_step,"; no handset FPS")
 root.remove_child(m);m.free()
 for s in ["",".bak"]:DirAccess.remove_absolute(path+s)
 quit(0)
