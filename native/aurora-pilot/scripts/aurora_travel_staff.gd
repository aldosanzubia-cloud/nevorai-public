extends Node3D
const CivicHumanoid=preload("res://scripts/aurora_civic_humanoid.gd")
const WALK_SPEED:=.8
const TALK_RANGE:=1.75
var citizen_name:=""
var occupation:=""
var person:CharacterBody3D
var art:Node3D
var label:Label3D
var hall:Node3D
var player:CharacterBody3D
var weather:Node
var posts:Array[Vector3]=[]
var duty:=""
var destination:=0
var dwell:=0.0
var travelled:=0.0
var reached:=0
var greetings:=0
var role_id:=0
func setup(building:Node3D,avatar:CharacterBody3D,climate:Node,quality:Node,index:int)->bool:
 hall=building;player=avatar;weather=climate;role_id=index
 citizen_name="Talia" if index==0 else "Daren"
 occupation="Guía de rutas" if index==0 else "Enlace de viajeros"
 name="TravelStaff"+citizen_name
 var z:=3.92 if index==0 else 6.68
 posts=[hall.to_global(Vector3(-20.72,hall.FLOOR,z)),hall.to_global(Vector3(-18.25,hall.FLOOR,z))]
 person=CharacterBody3D.new();person.name="Citizen"+citizen_name;person.collision_layer=4;person.collision_mask=3
 person.floor_snap_length=.25;person.floor_max_angle=deg_to_rad(46)
 add_child(person);person.global_position=posts[0]+Vector3.UP*.035
 var col:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=.22;cap.height=1.65
 col.shape=cap;col.position.y=.825;person.add_child(col)
 art=CivicHumanoid.new();person.add_child(art)
 if not art.setup("artisan" if index==0 else "visitor",player):return false
 art.quality=quality
 label=Label3D.new();label.position.y=1.94;label.pixel_size=.003;label.font_size=26;label.outline_size=4
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.modulate=Color("#ecdab7");label.visible=false;person.add_child(label)
 _duty("Revisa rutas" if role_id==0 else "Revisa avisos")
 return true
func distance()->float:
 return Vector2(person.global_position.x-player.global_position.x,person.global_position.z-player.global_position.z).length()
func talk_ready()->bool:
 if not is_instance_valid(player) or not person.is_on_floor() or not player.is_on_floor() or not hall.covered(player.global_position):return false
 if distance()>TALK_RANGE or absf(player.global_position.y-person.global_position.y)>.25:return false
 var q:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.3,person.global_position+Vector3.UP*1.3,1)
 q.exclude=[player.get_rid(),person.get_rid()]
 return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func dialogue()->String:
 if not talk_ready():return ""
 greetings+=1
 if role_id==0:
  return "Talia · El depósito está al norte; sigue los senderos hacia el mercado y consulta el observatorio. Puedes recorrer Aurora sin aceptar una misión."
 if weather.weather_name in ["Tormenta eléctrica","Lluvia"]:
  return "Daren · "+weather.weather_name+". Puedes esperar bajo este techo y consultar el clima en el observatorio."
 return "Daren · "+weather.weather_name+". La estación ofrece orientación; el viaje es libre y no cobra Vélix."
func _duty(value:String)->void:
 duty=value
 label.text=citizen_name+" · "+occupation+"\n"+duty
func _physics_process(dt:float)->void:
 if not is_instance_valid(art) or not art.loaded:return
 var guest:=talk_ready()
 var storm:bool=weather.weather_name in ["Tormenta eléctrica","Lluvia"]
 var goal:Vector3=posts[destination]
 var before:=person.global_position
 var delta:=Vector2(goal.x-before.x,goal.z-before.z)
 var wish:=Vector2.ZERO
 if not guest and distance()>.82:
  if delta.length()>.04:wish=delta.normalized()*minf(WALK_SPEED,delta.length()/maxf(dt,.001))
  elif person.is_on_floor():
   dwell+=dt
   if dwell>=2.0+role_id:reached+=1;dwell=0;destination=1-destination
 person.velocity.x=move_toward(person.velocity.x,wish.x,8*dt)
 person.velocity.z=move_toward(person.velocity.z,wish.y,8*dt)
 if not person.is_on_floor():person.velocity.y-=9.8*dt
 person.move_and_slide()
 var motion:=person.global_position-before
 var moved:=Vector2(motion.x,motion.z);travelled+=moved.length()
 var facing:=moved
 if guest:
  var look:=player.global_position-person.global_position;facing=Vector2(look.x,look.z)
 if facing.length()>.001:art.rotation.y=lerp_angle(art.rotation.y,atan2(-facing.x,-facing.y)-hall.global_rotation.y,minf(1,9*dt))
 art.update_motion(dt,moved.length()/maxf(dt,.001),distance())
 var value:="Atiende visitante" if guest else ("Atención bajo techo" if storm else ("Revisa rutas" if role_id==0 else "Revisa avisos"))
 if value!=duty:_duty(value)
 label.visible=distance()<4.2 and hall.covered(player.global_position)
