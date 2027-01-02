extends CharacterBody3D
## First civilian vehicle, session-local. Human-controlled arcade rover.
## No network, save fields, combat or automatic transport.
const Art=preload("res://scripts/aurora_rover_art.gd")
const PARK:=Vector2(35.0,46.5)
const DRIVE_MIN:=Vector2(25.65,31.65)
const DRIVE_MAX:=Vector2(42.35,53.35)
const MAX_SPEED:=5.5
const REVERSE_SPEED:=2.2
const BOARD_RANGE:=2.15
const EXIT_SPEED:=.25
var riding:=false
var speed:=0.0
var observed_signed_speed:=0.0
var travelled:=0.0
var blocked:=false
var hit_count:=0
var art:Node3D
var terrain:Node3D
var solid:CollisionShape3D
var turn_shape:BoxShape3D
var _settle_time:=.7
var _parked_contact_refresh:=0.0
var _seat_layer:=2
var _seat_mask:=5
var _saved_visual:=true
func _notification(what:int)->void:
 # Reattaching a parked CharacterBody3D invalidates Godot's cached floor
 # contact. Refresh it only after re-entry, using the existing physical
 # floor snap during normal physics (not while Aurora is parked).
 if what==NOTIFICATION_ENTER_TREE and not riding and _settle_time<=0.0:
  _parked_contact_refresh=.25

func setup(expansion:Node3D)->bool:
 if not is_instance_valid(expansion) or not expansion.east_pocket_enabled:return false
 terrain=expansion
 name="AuroraCivilRover"
 position=Vector3(PARK.x,expansion.ground_height(PARK.x,PARK.y)+.035,PARK.y)
 rotation.y=-PI*.5
 collision_layer=4
 collision_mask=7
 floor_max_angle=deg_to_rad(29.0)
 floor_snap_length=.38
 solid=CollisionShape3D.new()
 var body:=BoxShape3D.new()
 body.size=Vector3(1.50,1.48,2.50)
 solid.shape=body
 solid.position.y=.74
 add_child(solid)
 turn_shape=BoxShape3D.new()
 turn_shape.size=body.size-Vector3(.015,.07,.015)
 art=Art.new()
 add_child(art)
 return true
func actor_distance(actor:CharacterBody3D)->float:
 return Vector2(actor.global_position.x-global_position.x,actor.global_position.z-global_position.z).length()
func can_board(actor:CharacterBody3D)->bool:
 if riding or not is_instance_valid(actor) or not actor.is_on_floor() or not is_on_floor() or speed>EXIT_SPEED:return false
 if actor_distance(actor)>BOARD_RANGE or absf(actor.global_position.y-global_position.y)>.40:return false
 var ray:=PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*1.10,global_position+Vector3.UP*.85,1|4)
 ray.exclude=[actor.get_rid(),get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func rider_position()->Vector3:
 return global_position+Vector3.UP*.30
func board(actor:CharacterBody3D,visual:Node3D)->bool:
 if not can_board(actor):return false
 _seat_layer=actor.collision_layer;_seat_mask=actor.collision_mask;_saved_visual=visual.visible
 actor.collision_layer=0;actor.collision_mask=0
 visual.visible=false
 actor.velocity=Vector3.ZERO
 actor.move_and_slide() # Clears prior floor contact without moving.
 actor.global_position=rider_position()
 riding=true
 return true
func _exit_position(actor:CharacterBody3D)->Vector3:
 if not riding or speed>EXIT_SPEED or not is_on_floor():return Vector3.INF
 # Try both sides, then aft: a real ground ray and avatar-shaped clearance,
 # no wall clipping, object overlap or escape to an unrelated world area.
 for offset in [Vector3(1.13,0,0),Vector3(-1.13,0,0),Vector3(0,0,1.62)]:
  var p:=to_global(offset)
  var floor_query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.4,p-Vector3.UP*.85,1)
  floor_query.exclude=[get_rid(),actor.get_rid()]
  var floor_hit:=get_world_3d().direct_space_state.intersect_ray(floor_query)
  if floor_hit.is_empty() or floor_hit.normal.y<.70:continue
  var feet:Vector3=floor_hit.position+Vector3.UP*.035
  if absf(feet.y-global_position.y)>.42:continue
  var cap:=CapsuleShape3D.new()
  cap.radius=.235;cap.height=1.65
  var query:=PhysicsShapeQueryParameters3D.new()
  query.shape=cap;query.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*.825)
  query.collision_mask=1|4
  query.exclude=[actor.get_rid()]
  if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():continue
  var ray:=PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.90,feet+Vector3.UP*.90,1|4)
  ray.exclude=[get_rid(),actor.get_rid()]
  if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return feet
 return Vector3.INF
func can_exit(actor:CharacterBody3D)->bool:
 return _exit_position(actor).is_finite()
func exit_vehicle(actor:CharacterBody3D,visual:Node3D)->bool:
 var feet:=_exit_position(actor)
 if not feet.is_finite():return false
 actor.global_position=feet
 actor.velocity=Vector3.ZERO
 actor.collision_layer=_seat_layer;actor.collision_mask=_seat_mask
 visual.visible=_saved_visual
 riding=false
 return true
func _turn_clear(next_rotation:float,actor:CharacterBody3D)->bool:
 var query:=PhysicsShapeQueryParameters3D.new()
 query.shape=turn_shape
 query.transform=Transform3D(Basis(Vector3.UP,next_rotation),global_position+Vector3.UP*.78)
 query.collision_mask=7
 query.exclude=[get_rid(),actor.get_rid()]
 return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
func step_drive(dt:float,desired:Vector3,actor:CharacterBody3D,view:Vector3,mode:int)->void:
 if not is_instance_valid(art):return
 if not riding and _settle_time<=0:
  if _parked_contact_refresh>0.0:
   _parked_contact_refresh=maxf(0.0,_parked_contact_refresh-dt)
   if not is_on_floor():apply_floor_snap()
   if is_on_floor():_parked_contact_refresh=0.0
  observed_signed_speed=0.0
  art.update_motion(0.0,actor.global_position,view,mode)
  return
 _settle_time=maxf(0.0,_settle_time-dt)
 var before:=global_position
 var wish:=Vector2(desired.x,desired.z).limit_length(1.0)
 var next_speed:=0.0
 blocked=false
 if riding and wish.length()>.08:
  var heading:=atan2(-wish.x,-wish.y)
  var delta:=wrapf(heading-rotation.y,-PI,PI)
  # Reverse rather than attempt to rotate a long vehicle into an obstacle.
  if absf(delta)>2.38:
   next_speed=-REVERSE_SPEED*wish.length()
  else:
   var turn:=clampf(delta,-2.5*dt,2.5*dt)
   if absf(turn)>.0001 and _turn_clear(rotation.y+turn,actor):rotation.y+=turn
   elif absf(turn)>.0001:blocked=true
   next_speed=MAX_SPEED*wish.length()*maxf(.0,cos(wrapf(heading-rotation.y,-PI,PI)))
 var forward:Vector3=-global_basis.z
 var current:=Vector2(velocity.x,velocity.z)
 var target:=Vector2(forward.x,forward.z)*next_speed
 var moved_velocity:=current.move_toward(target,(8.0 if wish.length()<.08 else 4.3)*dt)
 # Clearly labeled east-district practice area. Physical station walls
 # remain authoritative; bounds only constrain the driving tutorial.
 var predicted:=Vector2(global_position.x,global_position.z)+moved_velocity*dt
 if predicted.x<DRIVE_MIN.x or predicted.x>DRIVE_MAX.x:moved_velocity.x=0.0;blocked=true
 if predicted.y<DRIVE_MIN.y or predicted.y>DRIVE_MAX.y:moved_velocity.y=0.0;blocked=true
 velocity.x=moved_velocity.x;velocity.z=moved_velocity.y
 if not is_on_floor():velocity.y-=9.8*dt
 move_and_slide()
 for i in range(get_slide_collision_count()):
  if absf(get_slide_collision(i).get_normal().y)<.6:
   blocked=true;hit_count+=1
 var movement:=Vector2(global_position.x-before.x,global_position.z-before.z)
 speed=movement.length()/maxf(dt,.001)
 travelled+=movement.length()
 var signed_distance:=movement.dot(Vector2(forward.x,forward.z))
 observed_signed_speed=signed_distance/maxf(dt,.001)
 art.update_motion(signed_distance,actor.global_position,view,mode)
 if riding:
  actor.global_position=rider_position()
  actor.velocity=Vector3.ZERO
