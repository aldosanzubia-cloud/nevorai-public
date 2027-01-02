extends Node3D
## Two real local adult inhabitants. They walk their individual grow-bed
## and counter circuits, pause for visitors and answer local questions.
## No simulated sales, harvesting reward, save mutation or fake service.
const Humanoid=preload("res://scripts/aurora_harvest_humanoid.gd")
const WALK_SPEED:=.72
const TALK_RANGE:=1.55
var citizen_name:=""
var occupation:=""
var person:CharacterBody3D
var art:Node3D
var label:Label3D
var house:Node3D
var player:CharacterBody3D
var weather:Node
var posts:Array[Vector3]=[]
var role_id:=0
var destination:=0
var dwell:=0.
var travelled:=0.
var reached:=0
var greetings:=0
var duty:=""
func setup(place:Node3D,avatar:CharacterBody3D,climate:Node,quality:Node,index:int)->bool:
 if index<0 or index>1:return false
 house=place;player=avatar;weather=climate;role_id=index
 citizen_name="Arelia" if index==0 else "Solan"
 occupation="Horticultora" if index==0 else "Conservador de alimentos"
 name="HarvestStaff"+citizen_name
 var x:=12.43 if index==0 else 13.97
 posts=[house.authored_to_world(Vector3(x,house.FLOOR,51.1)),house.authored_to_world(Vector3(x,house.FLOOR,52.55))]
 person=CharacterBody3D.new();person.name="Citizen"+citizen_name;person.collision_layer=4;person.collision_mask=3
 person.floor_snap_length=.24;person.floor_max_angle=deg_to_rad(46)
 add_child(person);person.global_position=posts[0]+Vector3.UP*.035
 var shape:=CapsuleShape3D.new();shape.radius=.22;shape.height=1.65
 var col:=CollisionShape3D.new();col.shape=shape;col.position.y=.825;person.add_child(col)
 art=Humanoid.new();art.grower=index==0;person.add_child(art)
 if not art.setup("artisan" if index==0 else "visitor",player):return false
 art.quality=quality
 label=Label3D.new();label.position.y=1.94;label.pixel_size=.003;label.font_size=26;label.outline_size=4
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.modulate=Color("#e8ddad");label.visible=false;person.add_child(label)
 set_duty("Revisa hojas" if index==0 else "Revisa frutos")
 return true
func distance()->float:
 return Vector2(person.global_position.x-player.global_position.x,person.global_position.z-player.global_position.z).length()
func talk_ready()->bool:
 if not is_instance_valid(player) or not person.is_on_floor() or not player.is_on_floor() or not house.covered(player.global_position):return false
 if distance()>TALK_RANGE or absf(player.global_position.y-person.global_position.y)>.25:return false
 var q:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.3,person.global_position+Vector3.UP*1.3,1)
 q.exclude=[player.get_rid(),person.get_rid()]
 return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func dialogue()->String:
 if not talk_ready():return ""
 greetings+=1
 if role_id==0:
  if weather.weather_name in ["Tormenta eléctrica","Lluvia"]:
   return "Arelia · Las jardineras permanecen protegidas por la cubierta. Puedes esperar aquí durante la lluvia. El Vivero del Alba está al norte."
  return "Arelia · Estas hojas de Aurora crecen en camas elevadas, cerca de los frutos de Lúmina. En el Vivero del Alba puedes practicar el riego."
 if weather.weather_name in ["Tormenta eléctrica","Lluvia"]:
  return "Solan · El techo permite proteger los alimentos de la lluvia. La Casa de cosecha no cobra Vélix."
 return "Solan · Revisamos hojas y frutos de muestra antes de llevarlos al mercado. Aquí puedes conocer los cultivos; no hay compras ni recompensas."
func set_duty(value:String)->void:
 duty=value;label.text=citizen_name+" · "+occupation+"\n"+duty
func _physics_process(dt:float)->void:
 if not is_instance_valid(art) or not art.loaded:return
 var guest:=talk_ready();var storm:bool=weather.weather_name in ["Tormenta eléctrica","Lluvia"]
 var goal:Vector3=posts[destination];var before:=person.global_position
 var delta:=Vector2(goal.x-before.x,goal.z-before.z);var desire:=Vector2.ZERO
 if not guest and distance()>.82:
  if delta.length()>.045:desire=delta.normalized()*minf(WALK_SPEED,delta.length()/maxf(dt,.001))
  elif person.is_on_floor():
   dwell+=dt
   if dwell>=2.5+role_id:reached+=1;dwell=0.;destination=1-destination
 person.velocity.x=move_toward(person.velocity.x,desire.x,8.*dt)
 person.velocity.z=move_toward(person.velocity.z,desire.y,8.*dt)
 if not person.is_on_floor():person.velocity.y-=9.8*dt
 person.move_and_slide()
 var motion:=person.global_position-before;var moved:=Vector2(motion.x,motion.z);travelled+=moved.length()
 var facing:=moved
 if guest:
  var look:=player.global_position-person.global_position;facing=Vector2(look.x,look.z)
 elif moved.length()<.008:
  # At each post look toward the real adjacent bed or counter.
  var look:Vector3=house.global_basis*Vector3(-1. if role_id==0 else 1.,0.,0.)
  facing=Vector2(look.x,look.z)
 if facing.length()>.001:
  var local_facing:=person.global_basis.inverse()*Vector3(facing.x,0,facing.y)
  art.rotation.y=lerp_angle(art.rotation.y,atan2(-local_facing.x,-local_facing.z),minf(1.,9.*dt))
 art.update_motion(dt,moved.length()/maxf(dt,.001),distance())
 var value:="Atiende visitante" if guest else ("Bajo cubierta" if storm else ("Revisa hojas" if role_id==0 else ("Revisa frutos" if destination==0 else "Revisa mesa")))
 if value!=duty:set_duty(value)
 label.visible=distance()<4.2 and house.covered(player.global_position)
