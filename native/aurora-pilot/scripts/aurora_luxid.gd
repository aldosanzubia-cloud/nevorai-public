extends Node3D
## Two original meadow inhabitants, wholly optional and session-local.
## CharacterBody motion uses the actual static floor/walls; zero collision layer
## prevents the fauna from blocking pedestrians, the rover or old test paths.
const Art=preload("res://scripts/aurora_luxid_art.gd")
const FIELD:=Rect2(-13.0,23.8,5.4,10.2)
const LIMIT:=8.0
const INTERACT_RANGE:=2.2
const INVITE:="Invitar a Nilo"
const RELEASE:="Despedir a Nilo"
const ROUTES:Array=[[
 Vector2(-10.6,25.2),Vector2(-9.5,25.8),Vector2(-10.8,27.1)],[
 Vector2(-10.8,31.6),Vector2(-8.8,32.2),Vector2(-10.2,33.0)]]
var creature_name:=""
var wild:=false
var player:CharacterBody3D
var person:CharacterBody3D
var art:Node3D
var label:Label3D
var path:Array
var index:=0
var dwell:=0.0
var following:=false
var returning:=false
var travelled:=0.0
var reached:=0
var invites:=0
var releases:=0
var status:="Pradera"
var field:=FIELD
var heading:=0.0

func setup(avatar:CharacterBody3D,terrain:Node3D,is_wild:bool)->bool:
 wild=is_wild;player=avatar;path=ROUTES[1 if wild else 0]
 creature_name="Liria" if wild else "Nilo";name=creature_name
 if not terrain.matched_context:return false
 person=CharacterBody3D.new();person.name="PhysicalLuxid"
 person.collision_layer=0;person.collision_mask=1
 person.floor_snap_length=.28;person.floor_max_angle=deg_to_rad(46)
 add_child(person)
 var p:Vector2=path[0]
 person.global_position=Vector3(p.x,terrain.ground_height(p.x,p.y)+.04,p.y)
 var shape:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new()
 capsule.radius=.22;capsule.height=.50
 shape.shape=capsule;shape.position.y=.25;person.add_child(shape)
 art=Art.new();person.add_child(art);art.setup(wild)
 label=Label3D.new();label.name="LuxidName";label.position.y=1.31
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.font_size=24;label.pixel_size=.0035;label.outline_size=3
 label.modulate=Color("#e8dbaf");label.visible=false;person.add_child(label)
 return true

func point()->Vector2:return Vector2(person.global_position.x,person.global_position.z)
func player_point()->Vector2:return Vector2(player.global_position.x,player.global_position.z)
func distance()->float:return point().distance_to(player_point())

func clear_to_player()->bool:
 if not person.is_inside_tree() or not player.is_inside_tree():return false
 var q:=PhysicsRayQueryParameters3D.create(person.global_position+Vector3.UP*.48,player.global_position+Vector3.UP*.50,1)
 q.exclude=[person.get_rid(),player.get_rid()]
 return person.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func ready_action(blocked:bool)->String:
 if wild or blocked or not person.is_on_floor() or not player.is_on_floor() or not field.has_point(player_point()) or distance()>INTERACT_RANGE or absf(player.global_position.y-person.global_position.y)>.36 or not clear_to_player():return ""
 return RELEASE if following else INVITE

func interact(action:String,blocked:bool)->String:
 if action.is_empty() or action!=ready_action(blocked):return ""
 if following:
  following=false;returning=true;releases+=1;status="Vuelve a la pradera"
  return "Nilo regresa a su pradera. Puedes invitarlo otra vez."
 following=true;returning=false;invites+=1;status="Te acompaña"
 return "Nilo te acompaña por la pradera cercana. Al salir, regresa."

func step(dt:float,blocked:bool,raining:bool)->void:
 if not is_instance_valid(person):return
 var before:=person.global_position
 var current:=point()
 var nearby:=distance()<2.0
 var goal:Vector2=path[index]
 var speed:=.70
 if not blocked:
  if following and (not field.has_point(player_point()) or distance()>LIMIT):
   following=false;returning=true;status="Vuelve a la pradera"
  if following:
   # Stand a comfortable distance away; never chase across a wall.
   goal=player_point();speed=2.55
   status="Te acompaña"
  elif returning:
   goal=path[0];speed=1.35
   if current.distance_to(goal)<.16:
    returning=false;index=0;dwell=0.0
   status="Vuelve a la pradera"
  elif not nearby and not raining and current.distance_to(goal)<.11 and person.is_on_floor():
   dwell+=dt
   if dwell>=1.5:
    dwell=0.0;index=(index+1)%path.size();reached+=1
  if not following and not returning:status="Descansa" if raining else ("Curioso" if nearby else "Explora")
 var desire:=Vector2.ZERO
 if not blocked:
  var delta:=goal-current
  if following:
   if distance()>1.38 and clear_to_player():desire=delta.normalized()*minf(speed,maxf(0.0,(delta.length()-1.30)/maxf(dt,.001)))
   elif distance()<.85:
    var retreat:=current-player_point()
    if not retreat.is_zero_approx() and field.has_point(current+retreat.normalized()*.4):desire=retreat.normalized()*.65
  elif not nearby or returning:
   if (not raining or returning) and delta.length()>.08:desire=delta.normalized()*minf(speed,delta.length()/maxf(dt,.001))
  if not field.has_point(current+desire*dt):desire=Vector2.ZERO
 person.velocity.x=move_toward(person.velocity.x,desire.x,10.0*dt) if not blocked else 0.0
 person.velocity.z=move_toward(person.velocity.z,desire.y,10.0*dt) if not blocked else 0.0
 # Clamp requested velocity, never position. Acceleration cannot carry the
 # creature outside its authored habitat before the next physics tick.
 if not blocked:
  person.velocity.x=clampf(person.velocity.x,(field.position.x+.02-current.x)/maxf(dt,.001),(field.end.x-.02-current.x)/maxf(dt,.001))
  person.velocity.z=clampf(person.velocity.z,(field.position.y+.02-current.y)/maxf(dt,.001),(field.end.y-.02-current.y)/maxf(dt,.001))
 if not person.is_on_floor():person.velocity.y-=9.8*dt
 person.move_and_slide()
 var motion:=person.global_position-before
 var moved:=Vector2(motion.x,motion.z);travelled+=moved.length()
 var look:=moved
 if not blocked and nearby and moved.length()<.005:look=player_point()-current
 if not blocked:
  if look.length_squared()>.00001:heading=lerp_angle(heading,atan2(-look.x,-look.y),minf(1.0,10.0*dt))
  var floor_normal:=person.get_floor_normal() if person.is_on_floor() else Vector3.UP
  if floor_normal.length_squared()<.5:floor_normal=Vector3.UP
  art.basis=Basis(Quaternion(Vector3.UP,floor_normal.normalized()))*Basis(Vector3.UP,heading)
 art.animate(dt,moved.length()/maxf(dt,.001),nearby,blocked)
 var text:=creature_name+" · Lúxido"+(" silvestre" if wild else "")+"\n"+("En espera" if blocked and following else status)
 if label.text!=text:label.text=text
 label.visible=distance()<4.1 and not blocked and clear_to_player()
