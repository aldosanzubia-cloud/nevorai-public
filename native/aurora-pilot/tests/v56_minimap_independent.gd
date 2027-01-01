extends SceneTree
## Independent integration QA. Logical layouts and real main viewport touch;
## no Android raster or handset performance measurement.
var m
var mm
var hz:=60
var checks:=0
var walked:=0.0
var driven:=0.0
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
 await physics_frame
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
func drive(direction:Vector2,seconds:float):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var local:=Vector3(direction.x,0,direction.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
 var d:=Vector2(local.x,local.z).normalized()*70.0*float(h.scale_ui)
 touch(21,p,true);drag(21,p+d,d)
 check(m.move_id==21 and m.touch_move.length()>.8,"real vehicle joystick")
 for i in range(roundi(hz*seconds)):
  await step()
  if i%maxi(1,int(hz/10))==0:verify_position()
 touch(21,p+d,false);await frames(ceili(hz*1.0))
 check(m.rover.speed<.25,"released input brakes")
 verify_position()
func run():
 var path:="user://re56_map_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 # Pause autonomous trader for isolation of save effects, not to fabricate
 # game actions. All physical movement, weather, map and vehicle stay live.
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 await frames(hz)
 mm=m.minimap
 check(is_instance_valid(mm),"map exists")
 var snap:Dictionary=m.pilot_state.state.duplicate(true)
 var saved:=FileAccess.get_file_as_bytes(path)
 await layout(Vector2(1280,720),Rect2(0,0,1280,720),true)
 oracle_data()
 verify_position()
 for fixture in [[Vector2(1280,720),Rect2(36,0,1208,685),true],[Vector2(1024,600),Rect2(18,8,984,580),true],[Vector2(844,390),Rect2(22,6,800,372),false],[Vector2(740,360),Rect2(18,5,704,350),false],[Vector2(390,780),Rect2(0,44,390,702),false],[Vector2(320,650),Rect2(0,28,320,594),false]]:
  await layout(fixture[0],fixture[1],fixture[2])
 await layout(Vector2(1280,720),Rect2(0,0,1280,720),true)
 var h=m.touch_hud
 var move:Vector2=h.safe_rect.size*Vector2(.20,.82)
 var look:Vector2=mm.get_global_rect().get_center()
 var toggle:Vector2=mm.toggle.get_global_rect().get_center()
 var yaw:float=m.yaw
 touch(0,move,true);drag(0,move+Vector2(0,-55),Vector2(0,-55))
 touch(1,look,true);drag(1,look+Vector2(20,0),Vector2(20,0))
 check(m.move_id==0 and m.look_id==1 and m.touch_move.length()>.5 and not is_equal_approx(m.yaw,yaw),"simultaneous joystick + camera drag through passive map")
 touch(2,toggle,true);touch(2,toggle,false)
 await frames(1)
 check(not mm.visible and m.move_id==0 and m.look_id==1,"third finger toggles map once without interrupting controls")
 touch(1,look+Vector2(20,0),false)
 check(m.look_id==-1 and m.move_id==0,"release independent look")
 touch(0,move+Vector2(0,-55),false)
 check(m.move_id==-1 and m.touch_move==Vector2.ZERO,"release independent movement")
 tap(2,toggle);await frames(2);check(mm.visible,"reopen map with actual toggle")
 # Emulated mouse must not duplicate a touch on the toggle.
 var e:=InputEventMouseButton.new();e.device=InputEvent.DEVICE_ID_EMULATION;e.button_index=MOUSE_BUTTON_LEFT;e.position=toggle;e.pressed=true;m.get_viewport().push_input(e,true);e.pressed=false;m.get_viewport().push_input(e,true)
 check(mm.visible,"no emulated mouse duplication")
 touch(3,toggle,true)
 m.quality.set_menu_open(true);m.refresh_hud();await frames(3)
 check(not mm.visible and not mm.toggle.visible,"quality drawer hides map")
 m.quality.set_menu_open(false);m.refresh_hud();await frames(3)
 check(mm.visible,"quality close restores map")
 touch(3,toggle,false);check(mm.visible,"old held toggle cannot fire after menu")
 m.phone.open();await frames(2);check(not mm.visible and not mm.toggle.visible,"phone modal hides map")
 m.phone.close();await frames(2);check(mm.visible,"phone close restores map")
 m.city_hall_ui.open(m.city_hall.snapshot());m.refresh_hud()
 check(not mm.visible and not mm.toggle.visible,"municipal modal hides map")
 m.city_hall_ui.close();await frames(2);check(mm.visible,"municipal close restores map")
 m.bank_ui.open(m.bank.snapshot());m.refresh_hud()
 check(not mm.visible and not mm.toggle.visible,"bank modal hides map")
 m.bank_ui.close();await frames(2);check(mm.visible,"bank close restores map")
 touch(4,toggle,true);m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 mm._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 var samples:int=mm.sample_count;var redraws:int=mm.redraw_count
 await frames(hz)
 check(mm.sample_count==samples and mm.redraw_count==redraws,"background no map updates")
 m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);mm._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
 touch(4,toggle,false);await frames(2);check(mm.visible,"focus loss cancels stale toggle")
 mm._notification(NOTIFICATION_APPLICATION_PAUSED)
 mm._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
 var suspended_count:int=mm.sample_count
 mm._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
 for i in range(20):mm._process(.1)
 mm.sample_now()
 check(mm.suspended and mm.sample_count==suspended_count,"window focus cannot override app pause")
 mm._notification(NOTIFICATION_APPLICATION_RESUMED)
 check(not mm.suspended,"all focus conditions clear")
 paused=true;mm.sample_now();mm._process(.15)
 check(mm.sample_count==suspended_count,"tree paused direct samples disabled")
 paused=false;await frames(3)
 check(not mm.suspended,"tree resumed restores map")
 await frames(hz)
 var s0:int=mm.sample_count;var r0:int=mm.redraw_count
 await frames(hz)
 check(mm.sample_count-s0>=8 and mm.sample_count-s0<=11,"bounded sampling near 10Hz stationary "+str(mm.sample_count-s0))
 check(mm.redraw_count==r0,"stationary no redraw")
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 await walk(Vector2(35,49))
 await walk(Vector2(35,48.05))
 check(m.rover.can_board(m.avatar) and m.offer_btn.text=="Subir al rover","actual boarding prompt")
 await tap_button(m.offer_btn);await frames(hz)
 check(m.rover.riding,"actual boarding")
 verify_position()
 await drive(Vector2(1,0),1.65)
 await drive(Vector2(0,1),2.0)
 check(driven>5.0 and m.rover.can_exit(m.avatar),"meaningful actual drive and exit")
 await tap_button(m.offer_btn);await frames(hz)
 check(not m.rover.riding and m.body_visual.visible and m.avatar.is_on_floor(),"physical dismount")
 verify_position()
 check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==saved,"map presentation and driving leaves save bytes unchanged")
 print("PASS independent reconstructed V56 ",hz," Hz ",checks," checks · ",walked," m foot / ",driven," m driven; no handset FPS")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
