extends Node3D
## Cira observes the actual local climate from the staff side of Lúmina.
## This small indoor routine never obstructs the main entrance or console.
## No forecast, new simulation/save fields, network, or autonomous hazards.
const CivicHumanoid=preload("res://scripts/aurora_civic_humanoid.gd")
const POST:=Vector3(14.16,.53,17.38)
const SIDE:=Vector3(15.27,.53,17.38)
const TALK_RANGE:=1.65
const WALK_SPEED:=.65
const DWELL_SECONDS:=3.0
const ACTIVE_PHASES:=["warning","falling","waiting_clear","impact"]
var citizen_name:="Cira"
var observer:CharacterBody3D
var observer_art:Node3D
var observer_label:Label3D
var station:Node3D
var player:CharacterBody3D
var weather:Node
var meteorite:Node
var observer_triangles:=0
var travelled:=0.0
var reached:=0
var greetings:=0
var duty:="Observación local"
var target_side:=false
var dwell:=0.0

func setup(building:Node3D,avatar:CharacterBody3D,climate:Node,quality:Node,impact:Node)->bool:
 if not is_instance_valid(building) or not building.enabled or not building.is_inside_tree():return false
 if not is_instance_valid(avatar) or not is_instance_valid(climate) or not is_instance_valid(impact):return false
 if not building.covered(building.to_global(POST)) or not building.covered(building.to_global(SIDE)):return false
 station=building;player=avatar;weather=climate;meteorite=impact
 name="AuroraWeatherObserver"
 observer=CharacterBody3D.new();observer.name="ObserverCira"
 observer.collision_layer=4;observer.collision_mask=3
 observer.floor_snap_length=.25;observer.floor_max_angle=deg_to_rad(46.0)
 add_child(observer)
 observer.global_position=station.to_global(POST)+Vector3.UP*.035
 var col:=CollisionShape3D.new();col.name="ObserverCapsule"
 var cap:=CapsuleShape3D.new();cap.radius=.22;cap.height=1.65
 col.shape=cap;col.position.y=.825;observer.add_child(col)
 observer_art=CivicHumanoid.new();observer_art.name="WeatherObserverArt";observer.add_child(observer_art)
 if not observer_art.setup("observer",player):return false
 observer_art.quality=quality
 var initial:Vector3=station.to_global(Vector3(POST.x,POST.y,18.3))-station.to_global(POST)
 observer_art.rotation.y=atan2(-initial.x,-initial.z)
 observer_triangles=observer_art.selected_triangles
 observer_label=Label3D.new();observer_label.name="ObserverSign"
 observer_label.position.y=1.94;observer_label.pixel_size=.003;observer_label.font_size=26;observer_label.outline_size=5
 observer_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 observer_label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 observer_label.modulate=Color("#ecdab7")
 observer_label.visible=false;observer.add_child(observer_label)
 _set_duty("Observación local")
 return true

func _distance()->float:
 return Vector2(player.global_position.x-observer.global_position.x,player.global_position.z-observer.global_position.z).length()

func _visitor_near()->bool:
 if not is_instance_valid(player) or not station.inside(player.global_position):return false
 var p:Vector3=station.to_local(player.global_position)
 return p.x>=13.65 and p.x<=15.65 and p.z>=17.9 and p.z<=18.7

func _alert()->bool:
 return is_instance_valid(meteorite) and meteorite.phase in ACTIVE_PHASES

func talk_ready()->bool:
 if not is_instance_valid(observer) or not is_instance_valid(player) or not is_instance_valid(station):return false
 if not observer.is_on_floor() or not player.is_on_floor() or not _visitor_near():return false
 if _distance()>TALK_RANGE or absf(player.global_position.y-observer.global_position.y)>.25:return false
 var q:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.3,observer.global_position+Vector3.UP*1.3,1)
 q.exclude=[player.get_rid(),observer.get_rid()]
 return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func dialogue()->String:
 if not talk_ready():return ""
 greetings+=1
 var local_weather:String=weather.weather_name if is_instance_valid(weather) else "No disponible"
 var message: String
 if _alert():
  message="Alerta de meteorito vigente. Quédate bajo techo y lejos de la zona señalada."
 elif is_instance_valid(meteorite) and meteorite.phase=="complete":
  message="El cráter quedó registrado. Evita acercarte al borde."
 elif is_instance_valid(meteorite) and meteorite.phase=="error":
  message="El estado del impacto no está disponible."
 elif local_weather=="Tormenta eléctrica":
  message="Hay actividad eléctrica; espera a que termine bajo este techo."
 elif local_weather=="Lluvia":
  message="El suelo está mojado; aquí puedes esperar protegido."
 elif local_weather=="Secándose":
  message="La lluvia está remitiendo; aún puede haber superficies húmedas."
 elif local_weather=="Nublado":
  message="Observo nubosidad local, no tengo un pronóstico."
 elif local_weather=="Despejado":
  message="El cielo está despejado ahora. Consulta el panel para conocer el estado del impacto."
 else:
  message="No dispongo de lectura climática; consulta el panel."
 return "Cira · %s. %s"%[local_weather,message]

func _set_duty(value:String)->void:
 duty=value
 if is_instance_valid(observer_label):observer_label.text="Cira · Observadora\n"+duty

func _physics_process(dt:float)->void:
 if not is_instance_valid(observer_art) or not observer_art.loaded or not is_instance_valid(player):return
 var visitor:=_visitor_near()
 var warning:=_alert()
 var occupied:=_distance()<.82
 if visitor or warning:target_side=false;dwell=0.0
 var goal:Vector3=station.to_global(SIDE if target_side else POST)
 var before:=observer.global_position
 var delta:=Vector2(goal.x-before.x,goal.z-before.z)
 var wish:=Vector2.ZERO
 if delta.length()>.035 and not occupied:
  wish=delta.normalized()*minf(WALK_SPEED,delta.length()/maxf(dt,.001))
 elif delta.length()<=.035 and observer.is_on_floor() and not visitor and not warning and not occupied:
  dwell+=dt
  if dwell>=DWELL_SECONDS:
   reached+=1;dwell=0.0;target_side=not target_side
 observer.velocity.x=move_toward(observer.velocity.x,wish.x,8.0*dt)
 observer.velocity.z=move_toward(observer.velocity.z,wish.y,8.0*dt)
 if not observer.is_on_floor():observer.velocity.y-=9.8*dt
 observer.move_and_slide()
 var motion:=observer.global_position-before
 var moved:=Vector2(motion.x,motion.z)
 travelled+=moved.length()
 var facing:=moved
 if facing.length()<.001:
  var look:Vector3=player.global_position-observer.global_position if visitor else station.to_global(Vector3(POST.x,POST.y,18.3))-observer.global_position
  facing=Vector2(look.x,look.z)
 if facing.length()>.001:observer_art.rotation.y=lerp_angle(observer_art.rotation.y,atan2(-facing.x,-facing.y),minf(1.0,dt*9.0))
 observer_art.update_motion(dt,moved.length()/maxf(dt,.001),_distance())
 observer_triangles=observer_art.selected_triangles
 var next_duty:="Alerta de impacto" if warning else ("Atiende visitante" if visitor else ("Revisa instrumentos" if target_side else "Observación local"))
 if duty!=next_duty:_set_duty(next_duty)
 observer_label.visible=_distance()<4.2 and station.inside(player.global_position)
