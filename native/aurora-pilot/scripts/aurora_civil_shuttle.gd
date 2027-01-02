extends CharacterBody3D
## Original local shuttle from Estación to Vivero. The vehicle moves only by
## CharacterBody3D physics on a validated lane; no teleport, payment, save,
## autonomous combat, world travel, or alteration of the existing rover.
const Art=preload("res://scripts/aurora_shuttle_art.gd")
const STOPS:=[Vector2(-16.35,.60),Vector2(-16.35,-7.3)]
const TITLES:=["Estación","Vivero del Alba"]
const BOARD_ACTION:="Subir a lanzadera"
const EXIT_ACTION:="Bajar de lanzadera"
const WAIT_ACTION:="Bajar en parada"
const BOARD_RANGE:=1.62
const EXIT_SPEED:=.12
const MAX_SPEED:=2.1
const DWELL_TIME:=4.0
const SEAT_TIME:=.42
var terrain:Node3D
var art:Node3D
var solid:CollisionShape3D
var clearance_shape:BoxShape3D
var stop_signs:Array[Label3D]=[]
var enabled:=false
var validated:=false
var check_count:=0
var max_grade:=0.0
var min_normal:=1.0
var support_heights:=PackedFloat32Array()
var grounded:=false
var settle:=.55
var riding:=false
var transition:=""
var transition_elapsed:=0.0
var transition_from:=Vector3.ZERO
var transition_to:=Vector3.ZERO
var _seat_layer:=2
var _seat_mask:=5
var _saved_visual:=true
var moving:=false
var stop_index:=0
var target_index:=1
var dwell:=8.0
var speed:=0.0
var travelled:=0.0
var blocked:=false
var blocked_seconds:=0.0
var safety_hold:=false
var suspended:=false
var weather_hold:=false
var arrivals:=0
var boardings:=0
var exits:=0
var direction:=0.0

func setup(ground:Node3D,hall:Node3D,nursery:Node3D)->bool:
 if not is_instance_valid(ground) or not ground.matched_context or not is_instance_valid(hall) or not hall.enabled or not is_instance_valid(nursery) or not nursery.enabled:return false
 # Keep this exact route contingent on the existing corrected R3 station and
 # seed nursery. A future changed site must revalidate its approach first.
 if hall.HALL_CENTER.distance_to(Vector3(-20.25,.12,-3.5))>.001 or nursery.PLOT!=Rect2(-22.0,-14.0,4.0,5.0):return false
 terrain=ground;name="AuroraCivilShuttle"
 position=feet(STOPS[0])
 for dx in [-.71,.71]:
  for dz in [-1.02,1.02]:
   position.y=maxf(position.y,terrain.ground_height(STOPS[0].x+dx,STOPS[0].y+dz))
 position.y+=.04
 if not position.is_finite():return false
 collision_layer=4;collision_mask=7
 floor_max_angle=deg_to_rad(29.0);floor_snap_length=.32
 var body:=BoxShape3D.new();body.size=Vector3(1.14,1.53,2.04)
 solid=CollisionShape3D.new();solid.shape=body;solid.position.y=.765;add_child(solid)
 clearance_shape=BoxShape3D.new();clearance_shape.size=Vector3(1.14,1.39,2.04)
 art=Art.new();add_child(art)
 enabled=true
 return true

func feet(p:Vector2)->Vector3:
 return Vector3(p.x,terrain.ground_height(p.x,p.y),p.y)
func point()->Vector2:return Vector2(global_position.x,global_position.z)
func seat()->Vector3:return global_position+Vector3.UP*.36
func _notification(what:int)->void:
 if what==NOTIFICATION_ENTER_TREE and validated and not riding:settle=.18

func floor_at(p:Vector2,mask:=1)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,3.5,p.y),Vector3(p.x,-1.5,p.y),mask)
 q.exclude=[get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(q)
func _exit_candidate(p:Vector2,actor:CharacterBody3D,static_only:=false)->Vector3:
 var ray:=floor_at(p)
 if ray.is_empty() or ray.normal.y<.90:return Vector3.INF
 var expected:Vector3=feet(p)
 if not expected.is_finite() or absf(ray.position.y-expected.y)>.09:return Vector3.INF
 var at:Vector3=ray.position+Vector3.UP*.035
 if not static_only and absf(at.y-global_position.y)>.38:return Vector3.INF
 var capsule:=CapsuleShape3D.new();capsule.radius=.235;capsule.height=1.65
 var q:=PhysicsShapeQueryParameters3D.new()
 q.shape=capsule;q.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.825);q.collision_mask=1 if static_only else 1|4
 q.exclude=[get_rid(),actor.get_rid()]
 if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return Vector3.INF
 if not static_only:
  var segment:=PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.88,at+Vector3.UP*.88,1|4)
  segment.exclude=[get_rid(),actor.get_rid()]
  if not get_world_3d().direct_space_state.intersect_ray(segment).is_empty():return Vector3.INF
 return at

func validate_corridor(actor:CharacterBody3D)->bool:
 # Actual physics queries after the authored district is installed. Sample
 # the full car envelope every .198m, not merely its center or endpoints.
 var prev:float=INF
 support_heights.clear()
 var shape:=BoxShape3D.new();shape.size=Vector3(1.42,1.53,2.04)
 for i in range(41):
  var p:Vector2=STOPS[0].lerp(STOPS[1],i/40.)
  var support:=floor_at(p);check_count+=1
  if support.is_empty():return false
  var y:float=support.position.y
  if absf(y-feet(p).y)>.075 or support.normal.y<.94:return false
  min_normal=minf(min_normal,support.normal.y)
  if is_finite(prev):max_grade=maxf(max_grade,absf(y-prev)/(STOPS[0].distance_to(STOPS[1])/40.))
  if max_grade>.14:return false
  prev=y
  var high:=y
  for x in [-.71,.71]:
   for z in [-1.02,1.02]:
    var corner:=floor_at(p+Vector2(x,z));check_count+=1
    if corner.is_empty() or corner.normal.y<.90:return false
    if absf(corner.position.y-feet(p+Vector2(x,z)).y)>.10:return false
    high=maxf(high,corner.position.y)
  var q:=PhysicsShapeQueryParameters3D.new()
  q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,Vector3(p.x,high+.805,p.y));q.collision_mask=1;q.exclude=[get_rid()]
  check_count+=1
  if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return false
  support_heights.append(high+.04)
 # A genuine pedestrian exit exists at each marked stop before service opens.
 for i in range(STOPS.size()):
  check_count+=1
  if not _exit_candidate(STOPS[i]+Vector2(1.2 if i==1 else -1.2,0),actor,true).is_finite():return false
 return true

# Fixed service rails are conceptual only: actual physical sweep, authored
# sampled support, no side-slide from the curved terrain triangulation.
func support_y(z:float)->float:
 var ratio:=clampf((STOPS[0].y-z)/(STOPS[0].y-STOPS[1].y),0.,1.)*40.
 var i:=mini(floori(ratio),39)
 return lerpf(support_heights[i],support_heights[i+1],ratio-i)
func check_grounded()->bool:
 if support_heights.size()!=41:return false
 var hit:=floor_at(point())
 return not hit.is_empty() and hit.normal.y>=.94 and absf(global_position.y-support_y(global_position.z))<.065 and global_position.y-hit.position.y<.20 and global_position.y>=hit.position.y-.005

func install_signs()->void:
 for i in range(STOPS.size()):
  var n:=Label3D.new();n.name="AlbaStop%d"%i
  n.text="PARADA ALBA · "+TITLES[i];n.font_size=30;n.pixel_size=.0048
  n.outline_size=6;n.billboard=BaseMaterial3D.BILLBOARD_ENABLED;n.modulate=Color("#e9dcb0")
  n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  # Independent world signs, not children of the moving car.
  get_parent().add_child(n);n.global_position=feet(STOPS[i]+Vector2(1.15 if i==1 else -1.15,0))+Vector3.UP*2.05
  stop_signs.append(n)
func _disable_service()->void:
 enabled=false;validated=false;collision_layer=0;collision_mask=0;visible=false
func can_board(actor:CharacterBody3D,priority:bool)->bool:
 if not enabled or not validated or priority or suspended or riding or moving or speed>EXIT_SPEED or not grounded or not actor.is_on_floor():return false
 var delta:=actor.global_position-global_position
 if absf(delta.z)>.80 or absf(delta.x)<.68 or absf(delta.x)>BOARD_RANGE or absf(delta.y)>.38:return false
 var line:=PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*.94,global_position+Vector3.UP*.94,1|4)
 line.exclude=[actor.get_rid(),get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(line).is_empty()

func find_exit(actor:CharacterBody3D)->Vector3:
 # Station uses west; nursery uses east, away from the hall / T-07 patrol.
 var side:=1.2 if not moving and stop_index==1 else -1.2
 for offset in [Vector2(side,0),Vector2(-side,0),Vector2(0,1.48),Vector2(0,-1.48)]:
  var at:=_exit_candidate(point()+offset,actor)
  if at.is_finite():return at
 return Vector3.INF

func can_exit(actor:CharacterBody3D)->bool:
 return riding and transition.is_empty() and not suspended and speed<=EXIT_SPEED and (not moving or safety_hold or blocked_seconds>=1.5) and grounded and find_exit(actor).is_finite()
func board(actor:CharacterBody3D,visual:Node3D,priority:bool)->bool:
 if not can_board(actor,priority):return false
 _seat_layer=actor.collision_layer;_seat_mask=actor.collision_mask;_saved_visual=visual.visible
 actor.velocity=Vector3.ZERO;actor.collision_layer=0;actor.collision_mask=0;actor.move_and_slide()
 riding=true;transition="board";transition_elapsed=0.
 transition_from=actor.global_position;transition_to=seat()
 visual.visible=false
 return true
func exit_vehicle(actor:CharacterBody3D)->bool:
 if not can_exit(actor):return false
 var at:=find_exit(actor)
 if not at.is_finite():return false
 transition="exit";transition_elapsed=0.;transition_from=actor.global_position;transition_to=at
 return true
func _finish_transition(dt:float,actor:CharacterBody3D,visual:Node3D)->void:
 if not riding:return
 actor.velocity=Vector3.ZERO
 if transition.is_empty():actor.global_position=seat();return
 transition_elapsed=minf(SEAT_TIME,transition_elapsed+dt)
 var u:=transition_elapsed/SEAT_TIME;u=u*u*(3.0-2.0*u)
 actor.global_position=transition_from.lerp(transition_to,u)
 if transition_elapsed<SEAT_TIME:return
 if transition=="board":
  boardings+=1;transition="";dwell=maxf(dwell,2.0)
 else:
  # Revalidate the selected ground if someone stepped into it during exit.
  var check:=_exit_candidate(Vector2(transition_to.x,transition_to.z),actor)
  if not check.is_finite():
   transition="return_seat";transition_from=actor.global_position;transition_to=seat();transition_elapsed=0.
   return
  actor.global_position=check;actor.collision_layer=_seat_layer;actor.collision_mask=_seat_mask
  visual.visible=_saved_visual;riding=false;transition="";exits+=1;dwell=maxf(dwell,1.3)
 if transition=="return_seat":transition=""

func _obstacle(dir:float,actor:CharacterBody3D)->bool:
 if absf(dir)<.1:return false
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=clearance_shape
 # Fixed lookahead also applies while stopped. Shrinking it with speed
 # would cause stop/restart creep toward an unchanged obstruction.
 q.transform=Transform3D(Basis.IDENTITY,global_position+Vector3(0,.82,dir*.48))
 q.collision_mask=7;q.exclude=[get_rid()]
 if riding:q.exclude.append(actor.get_rid())
 return not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func status_text()->String:
 if not validated:return "Lanzadera Alba · Preparando servicio"
 if transition=="board":return "Lanzadera · Subiendo"
 if transition=="exit" or transition=="return_seat":return "Lanzadera · Bajada segura"
 if safety_hold:return "Lanzadera · Parada de seguridad"
 if suspended:return "Lanzadera · En pausa"
 if blocked:return "Lanzadera · Cede el paso"
 if moving:return "Lanzadera · "+TITLES[target_index]+" · %.0f km/h"%(speed*3.6)
 if weather_hold:return "Lanzadera · Espera por tormenta"
 return "Lanzadera · "+TITLES[stop_index]+" · Sale en %.0f s"%ceilf(dwell)

func step_service(dt:float,actor:CharacterBody3D,visual:Node3D,paused:bool,priority:bool,weather:Node)->void:
 if not enabled or dt<=0.0 or dt>.1:return
 suspended=paused
 # Validate the actual installed district after startup. On reattachment
 # from the parked arena, preserve the exact existing vehicle pose.
 if settle>0.0:
  velocity=Vector3.ZERO
  settle=maxf(0.0,settle-dt)
  if settle<=0.0 and not validated:
   if not validate_corridor(actor):_disable_service();return
   var dy:=support_y(global_position.z)-global_position.y
   if absf(dy)>.10:_disable_service();return
   if absf(dy)>.0001:move_and_collide(Vector3(0,dy,0),false,.001)
   grounded=check_grounded()
   if not grounded:_disable_service();return
   validated=true;install_signs()
  return
 if not validated:return
 for n in stop_signs:n.visible=actor.global_position.distance_to(n.global_position)<12.0
 weather_hold=is_instance_valid(weather) and weather.weather_name=="Tormenta eléctrica"
 if paused:
  speed=0.;velocity=Vector3.ZERO
  if riding and transition.is_empty():actor.global_position=seat()
  return
 if not transition.is_empty():
  speed=0.;velocity=Vector3.ZERO
  if transition=="exit" and not _exit_candidate(Vector2(transition_to.x,transition_to.z),actor).is_finite():
   transition="return_seat";transition_from=actor.global_position;transition_to=seat();transition_elapsed=0.
  if transition=="return_seat":
   transition_elapsed=minf(SEAT_TIME,transition_elapsed+dt)
   actor.global_position=transition_from.lerp(transition_to,transition_elapsed/SEAT_TIME)
   if transition_elapsed>=SEAT_TIME:transition=""
   return
  _finish_transition(dt,actor,visual)
  return
 # Urgent established gameplay always wins. If already en route, pull over
 # at a validated local exit; otherwise keep travelling slowly to a real
 # stop so the rider is never locked in between two obstructed side doors.
 safety_hold=priority and (not moving or not riding or find_exit(actor).is_finite())
 var before:=global_position
 var desired:=0.0
 blocked=false
 if not moving:
  if not priority and not weather_hold:
   dwell=maxf(0.0,dwell-dt)
   if dwell<=0.0:
    moving=true;target_index=1-stop_index
 if moving and not safety_hold:
  var target:Vector2=STOPS[target_index]
  var remaining:float=target.y-global_position.z
  direction=signf(remaining)
  var limit:=.85 if priority or weather_hold else MAX_SPEED
  if absf(remaining)>.028:
   desired=direction*minf(limit,absf(remaining)/dt)
   if _obstacle(direction,actor):desired=0.;blocked=true
  else:
   moving=false;stop_index=target_index;arrivals+=1;dwell=DWELL_TIME
 if not grounded or absf(global_position.x-STOPS[0].x)>.045:desired=0.;blocked=true
 # Unlike the manually steered rover, this service follows one validated
 # corridor. Every movement is a physics sweep; no global-position writes
 # for the vehicle, no lateral sliding at concave-triangle seams.
 velocity.x=0.;velocity.y=0.
 velocity.z=0. if desired==0. else move_toward(velocity.z,desired,4.2*dt)
 if moving:
  var remain:float=STOPS[target_index].y-global_position.z
  if absf(velocity.z*dt)>absf(remain):velocity.z=remain/dt
 if absf(velocity.z)>0.0001:
  var dz:=velocity.z*dt
  var dy:=support_y(global_position.z+dz)-global_position.y
  var collision:=move_and_collide(Vector3(0,dy,dz),false,.001)
  if collision!=null:blocked=true;velocity.z=0.
 grounded=check_grounded()
 if not grounded:blocked=true;velocity=Vector3.ZERO
 var moved:=global_position-before
 speed=Vector2(moved.x,moved.z).length()/maxf(dt,.001)
 travelled+=Vector2(moved.x,moved.z).length()
 blocked_seconds=blocked_seconds+dt if blocked and speed<=EXIT_SPEED else 0.0
 art.update_motion(moved.z,actor.global_position)
 if riding:actor.global_position=seat();actor.velocity=Vector3.ZERO
