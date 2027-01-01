extends CharacterBody3D
## Optional, session-local civilian volunteers. Existing animated
## rig, physical grounded movement, no change to any other citizen.
const Art=preload("res://scripts/aurora_civic_humanoid.gd")
const ARRIVE:=.15
const SPEED:=1.45
var citizen_name:="Izel"
var player:CharacterBody3D
var art:Node3D
var label:Label3D
var target:=Vector2.ZERO
var travelled:=0.0
var duty:="Voluntaria · Defensa"
var support_role:=false
func setup(avatar:CharacterBody3D,ground:Node3D,quality:Node,start:Vector2,dest:Vector2,beacon_support:=false)->bool:
 support_role=beacon_support
 citizen_name="Lior" if support_role else "Izel"
 name=citizen_name+"Volunteer"
 player=avatar
 target=dest
 position=Vector3(start.x,ground.ground_height(start.x,start.y)+.055,start.y)
 collision_layer=4;collision_mask=7;floor_snap_length=.28
 var cap:=CapsuleShape3D.new()
 cap.radius=.22;cap.height=1.60
 var shape:=CollisionShape3D.new()
 shape.shape=cap;shape.position.y=.80
 add_child(shape)
 art=Art.new();add_child(art)
 if not art.setup("artisan" if support_role else "visitor",avatar):return false
 art.quality=quality
 label=Label3D.new()
 label.position.y=1.92;label.font_size=32;label.outline_size=6;label.pixel_size=.0032
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 add_child(label)
 label.text="Lior · Voluntario" if support_role else "Izel · Voluntaria"
 return true

func horizontal()->Vector2:return Vector2(position.x,position.z)
func arrived()->bool:return is_on_floor() and horizontal().distance_to(target)<=ARRIVE
func step(dt:float,paused:bool)->void:
 var before:=horizontal()
 var d:=target-before
 var p:=Vector2(player.position.x,player.position.z)
 var wish:=Vector2.ZERO
 if not paused and d.length()>ARRIVE and before.distance_to(p)>1.04 and (before+d.normalized()*.50).distance_to(p)>.65:
  wish=d.normalized()*minf(SPEED,d.length()/maxf(dt,.001))
 if paused:
  velocity=Vector3.ZERO
  var distance:=before.distance_to(p)
  art.visible=distance<=32.0 if art.visible else distance<29.0
  label.visible=distance<9.0
  return
 velocity.x=move_toward(velocity.x,wish.x,14.0*dt)
 velocity.z=move_toward(velocity.z,wish.y,14.0*dt)
 if not is_on_floor():velocity.y-=9.8*dt
 else:velocity.y=-.05
 move_and_slide()
 var moved:=horizontal()-before
 travelled+=moved.length()
 var speed:=moved.length()/maxf(dt,.001)
 if speed>.12:
  art.rotation.y=lerp_angle(art.rotation.y,atan2(-moved.x,-moved.y),minf(1.0,dt*10.0))
 var distance:=horizontal().distance_to(p)
 art.visible=distance<=32.0 if art.visible else distance<29.0
 if art.visible:art.update_motion(dt,speed,distance)
 label.visible=distance<9.0
 duty=("Lior · Baliza activa" if arrived() else ("Lior · Cede el paso" if wish.is_zero_approx() else "Lior · Hacia la baliza")) if support_role else ("Izel · Sello aliado activo" if arrived() else ("Izel · Cede el paso" if wish.is_zero_approx() else "Izel · Hacia el sello aliado"))
 if label.text!=duty:label.text=duty
