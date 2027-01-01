extends CharacterBody3D
## Session-local civic technician with real terrain-constrained movement.
const Art=preload("res://scripts/aurora_civic_humanoid.gd")
const ARRIVE:=.14
const SPEED:=1.35
const YIELD:=.92
var player:CharacterBody3D
var art:Node3D
var label:Label3D
var target:=Vector2.ZERO
var travelled:=0.0
var duty:="Sena · Técnica"
var calibrated:=false

func setup(hero:CharacterBody3D,ground:Node3D,quality:Node,start:Vector2,destination:Vector2)->bool:
 name="SenaTechnician"
 player=hero;target=destination
 position=Vector3(start.x,ground.ground_height(start.x,start.y)+.055,start.y)
 collision_layer=4;collision_mask=7;floor_snap_length=.28
 var cap:=CapsuleShape3D.new();cap.radius=.22;cap.height=1.60
 var collider:=CollisionShape3D.new();collider.shape=cap;collider.position.y=.8
 add_child(collider)
 art=Art.new();add_child(art)
 if not art.setup("artisan",hero):return false
 art.quality=quality
 label=Label3D.new();label.position.y=1.92;label.font_size=30;label.outline_size=6;label.pixel_size=.0032
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.text=duty
 add_child(label);label.visible=false
 return true

func horizontal()->Vector2:return Vector2(position.x,position.z)
func arrived()->bool:return is_on_floor() and horizontal().distance_to(target)<=ARRIVE

func step(dt:float,paused:bool)->void:
 if not is_inside_tree() or not is_instance_valid(player) or not is_instance_valid(art):return
 var before:=horizontal()
 var p:=Vector2(player.position.x,player.position.z)
 if not paused:
  var d:=target-before
  var wish:=Vector2.ZERO
  if d.length()>ARRIVE and before.distance_to(p)>YIELD and (before+d.normalized()*.45).distance_to(p)>.67:
   wish=d.normalized()*minf(SPEED,d.length()/maxf(dt,.001))
  velocity.x=move_toward(velocity.x,wish.x,13.0*dt)
  velocity.z=move_toward(velocity.z,wish.y,13.0*dt)
  if not is_on_floor():velocity.y-=9.8*dt
  else:velocity.y=-.05
  move_and_slide()
  var moved:=horizontal()-before
  travelled+=moved.length()
  var speed:=moved.length()/maxf(dt,.001)
  if speed>.12:
   art.rotation.y=lerp_angle(art.rotation.y,atan2(-moved.x,-moved.y),minf(1.0,dt*10.0))
  elif arrived():
   # Face the shared pedestal after reaching the service station.
   art.rotation.y=lerp_angle(art.rotation.y,-PI*.5,minf(1.0,dt*8.0))
  var distance:=horizontal().distance_to(p)
  if art.visible:art.update_motion(dt,speed,distance)
  duty="Sena · Señal enlazada" if calibrated else ("Sena · Lista para calibrar" if arrived() else ("Sena · Cede el paso" if wish.is_zero_approx() else "Sena · Hacia la consola"))
  if label.text!=duty:label.text=duty
 else:velocity=Vector3.ZERO
 var distance:=horizontal().distance_to(p)
 art.visible=distance<=32.0 if art.visible else distance<29.0
 label.visible=distance<=8.0
