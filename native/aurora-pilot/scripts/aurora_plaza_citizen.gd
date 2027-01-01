extends CharacterBody3D
## Small, session-local civilian routine. Stations are actual coordinates and
## all translation goes through CharacterBody3D physics. No ledger mutations.
const Art=preload("res://scripts/aurora_civic_humanoid.gd")
const ARRIVE:=.13
const YIELD:=1.22
var citizen_name:=""
var occupation:=""
var route:Array[Vector2]=[]
var player:CharacterBody3D
var quality:Node
var art:Node3D
var label:Label3D
var peer:CharacterBody3D
var phase:="round"
var duty:="Pasea por el mirador"
var target_index:=1
var travelled:=0.0
var reached_stations:=0
var greetings:=0
var role:=""
var coverage:=Callable()
var _label_text:=""

func setup(id:String,points:Array[Vector2],avatar:CharacterBody3D,ground:Node3D,owner:Node,covered:=Callable())->bool:
 role=id
 citizen_name="Nemi" if id=="artisan" else "Ivo"
 occupation="Artesana" if id=="artisan" else "Vecino"
 route=points
 player=avatar
 quality=owner
 coverage=covered
 position=Vector3(route[0].x,ground.ground_height(route[0].x,route[0].y)+.055,route[0].y)
 collision_layer=4
 collision_mask=7
 floor_snap_length=.28
 floor_max_angle=deg_to_rad(48)
 var shape:=CapsuleShape3D.new()
 shape.radius=.22
 shape.height=1.60
 var collision:=CollisionShape3D.new()
 collision.shape=shape
 collision.position.y=.80
 add_child(collision)
 art=Art.new()
 add_child(art)
 if not art.setup(id,avatar):return false
 art.quality=quality
 label=Label3D.new()
 label.position.y=1.91
 label.font_size=30
 label.outline_size=5
 label.pixel_size=.003
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.visible=false
 add_child(label)
 return true

func horizontal()->Vector2:return Vector2(position.x,position.z)
func player_distance()->float:
 return horizontal().distance_to(Vector2(player.position.x,player.position.z)) if is_instance_valid(player) else INF
func target()->Vector2:return route[target_index]
func arrived()->bool:return is_on_floor() and horizontal().distance_to(target())<=ARRIVE
func talk_ready()->bool:
 if not is_instance_valid(player) or not player.is_on_floor() or not is_on_floor() or player_distance()>1.8 or absf(position.y-player.position.y)>.55:return false
 var q:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.1,global_position+Vector3.UP*1.1,1)
 q.exclude=[player.get_rid(),get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func dialogue()->String:
 if not talk_ready():return ""
 greetings+=1
 if phase=="rain_pause" and under_cover():
  return citizen_name+": Aquí nos protege la cubierta. Volveremos al paseo cuando pase la lluvia."
 if phase in ["rain_return","rain_pause"]:
  return citizen_name+": Dejamos el encuentro para cuando pase la lluvia."
 if phase=="meeting":
  return citizen_name+": Nos reunimos aquí para saber cómo va el barrio."
 if phase=="waiting":
  return citizen_name+": Esperaré a "+("Ivo." if role=="artisan" else "Nemi.")
 if role=="artisan":
  return "Nemi: Recorro el mirador buscando ideas para mis tejidos."
 return "Ivo: Me gusta pasear y conocer a mis vecinos."

func under_cover()->bool:
 return coverage.is_valid() and bool(coverage.call(global_position))

func rain_changed(raining:bool)->void:
 target_index=0
 phase="rain_return" if raining else "round"

func end_meeting()->void:
 phase="round"
 target_index=0

func _physics_process(dt:float)->void:
 if not is_instance_valid(player) or not is_instance_valid(art):return
 var before:=horizontal()
 var d:=target()-before
 var wish:=Vector2.ZERO
 var near_player:=player_distance()<YIELD
 if near_player:
  duty="Cede el paso"
 elif phase=="meeting":
  duty="Conversa con "+("Ivo" if role=="artisan" else "Nemi")
 elif phase=="waiting":
  duty="Espera a "+("Ivo" if role=="artisan" else "Nemi")
 elif phase=="rain_pause":
  duty="Refugio · bajo cubierta" if under_cover() else "Pausa por lluvia"
 elif arrived():
  reached_stations+=1
  if phase=="rain_return":
   phase="rain_pause";duty="Refugio · bajo cubierta" if under_cover() else "Pausa por lluvia"
  elif target_index==2:
   phase="waiting";duty="Espera a "+("Ivo" if role=="artisan" else "Nemi")
  else:
   target_index+=1
 else:
  duty="Busca refugio" if phase=="rain_return" else ("Pasea por el mirador" if target_index!=2 else "Va al encuentro")
  var p:=Vector2(player.position.x,player.position.z)
  if d.length()>ARRIVE and (before+d.normalized()*.5).distance_to(p)>.58:
   wish=d.normalized()*minf(1.0 if role=="artisan" else 1.1,d.length()/maxf(dt,.001))
 velocity.x=move_toward(velocity.x,wish.x,10.0*dt)
 velocity.z=move_toward(velocity.z,wish.y,10.0*dt)
 if not is_on_floor():velocity.y-=9.8*dt
 else:velocity.y=-.05
 move_and_slide()
 var moved:=horizontal()-before
 travelled+=moved.length()
 var speed:=moved.length()/maxf(dt,.001)
 var facing:=Vector2.ZERO
 if speed>.12:facing=moved
 elif near_player:facing=Vector2(player.position.x,player.position.z)-horizontal()
 elif phase=="meeting" and is_instance_valid(peer):facing=peer.horizontal()-horizontal()
 if facing.length_squared()>.001:
  art.rotation.y=lerp_angle(art.rotation.y,atan2(-facing.x,-facing.y),minf(1.0,dt*10.0))
 var distance:=player_distance()
 var camera:=get_viewport().get_camera_3d()
 if is_instance_valid(camera):distance=minf(distance,global_position.distance_to(camera.global_position))
 # Outside useful rendering range keep physics and schedule, not skeletal
 # updates. Hysteresis prevents visibility/animation thrash near the cutoff.
 art.visible=distance<=32.0 if art.visible else distance<29.0
 if art.visible:art.update_motion(dt,speed,player_distance())
 label.visible=player_distance()<7.0
 var text:=citizen_name+" · "+occupation+"\n"+duty
 if text!=_label_text:
  label.text=text
  _label_text=text
