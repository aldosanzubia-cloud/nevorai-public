extends Node3D
## V45: local civilian safety officer. Short staff-side route and read-only
## conversation through the actual reception speaking window. No dispatch,
## weapons, arrests, real-world contact, state mutation or new assets.
const CivicHumanoid=preload("res://scripts/aurora_civic_humanoid.gd")
const POST:=Vector3(-3.65,.16,-2.55)
const SIDE:=Vector3(-4.65,.16,-2.55)
const CITIZEN:=Vector3(-3.65,.16,-.78)
const TALK_RANGE:=2.15
var citizen_name:="Iria Ríos"
var officer:CharacterBody3D
var officer_art:Node3D
var officer_label:Label3D
var station:Node3D
var player:CharacterBody3D
var weather:Node
var meteorite:Node
var officer_triangles:=0
var travelled:=0.0
var reached:=0
var greetings:=0
var duty:="Atención ciudadana"
var target_side:=false
var dwell:=0.0
func setup(building:Node3D,avatar:CharacterBody3D,climate:Node,quality:Node,impact:Node)->bool:
 if not is_instance_valid(building) or not building.is_inside_tree():return false
 var points:Dictionary=building.get_service_points()
 if not points.has("ReceptionOfficerPost") or not points.has("ReceptionCitizenSpot"):return false
 if not points.ReceptionOfficerPost.position.is_equal_approx(POST) or not points.ReceptionCitizenSpot.position.is_equal_approx(CITIZEN):return false
 station=building;player=avatar;weather=climate;meteorite=impact
 name="AuroraPoliceOfficer"
 officer=CharacterBody3D.new();officer.name="OfficerIriaRios"
 officer.collision_layer=4;officer.collision_mask=3
 officer.floor_snap_length=.28;officer.floor_max_angle=deg_to_rad(46.0)
 add_child(officer)
 officer.global_position=station.to_global(POST)+Vector3.UP*.035
 var col:=CollisionShape3D.new()
 var cap:=CapsuleShape3D.new();cap.radius=.22;cap.height=1.65
 col.shape=cap;col.position.y=.825;officer.add_child(col)
 officer_art=CivicHumanoid.new();officer.add_child(officer_art)
 if not officer_art.setup("police",player):return false
 officer_art.quality=quality
 var initial:Vector3=station.to_global(CITIZEN)-station.to_global(POST)
 officer_art.rotation.y=atan2(-initial.x,-initial.z)
 officer_triangles=officer_art.selected_triangles
 officer_label=Label3D.new()
 officer_label.position.y=1.94
 officer_label.pixel_size=.0033;officer_label.font_size=30;officer_label.outline_size=6
 officer_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 officer_label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 officer_label.visible=false;officer.add_child(officer_label);_set_duty("Atención ciudadana")
 return true
func _distance()->float:
 return Vector2(player.global_position.x-officer.global_position.x,player.global_position.z-officer.global_position.z).length()
func _visitor_near()->bool:
 if not is_instance_valid(player) or not station.inside_building(player.global_position):return false
 var p:Vector3=station.to_local(player.global_position)
 return p.z> -1.40 and p.z<2.9 and p.x< -1.85 and p.x> -5.65
func talk_ready()->bool:
 if not is_instance_valid(officer) or not is_instance_valid(player) or not officer.is_on_floor() or not player.is_on_floor() or not _visitor_near():return false
 if _distance()>TALK_RANGE or absf(player.global_position.y-officer.global_position.y)>.25:return false
 var p:Vector3=station.to_local(player.global_position)
 var o:Vector3=station.to_local(officer.global_position)
 # The actual speaking window is x[-4.05,-3.15]. Keep the public
 # visitor near the central counter and the NPC at its published post.
 if absf(p.x-CITIZEN.x)>.42 or absf(p.z-CITIZEN.z)>.48 or Vector2(o.x-POST.x,o.z-POST.z).length()>.12:return false
 var q:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.35,officer.global_position+Vector3.UP*1.35,1)
 q.exclude=[player.get_rid(),officer.get_rid()]
 return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func dialogue()->String:
 if not talk_ready():return ""
 greetings+=1
 if is_instance_valid(meteorite) and meteorite.phase in ["warning","falling","waiting_clear","impact"]:
  return "Iria Ríos: Atención, alerta de impacto en Aurora. Mantente lejos de la zona señalada y espera aquí."
 if is_instance_valid(weather) and weather.rain_strength>.30:
  return "Iria Ríos: Hay lluvia. Puedes esperar bajo techo; Nara atiende la clínica en el distrito anterior."
 if is_instance_valid(meteorite) and meteorite.phase=="complete":
  return "Iria Ríos: El impacto dejó un cráter. Evita su borde y consulta los servicios del Ayuntamiento."
 return "Iria Ríos: Bienvenido a la comisaría. Aquí puedes pedir orientación; para atención médica acude a la clínica."
func _set_duty(value:String)->void:
 duty=value
 if is_instance_valid(officer_label):officer_label.text="%s · Guardia cívica\n%s"%[citizen_name,duty]
func _physics_process(dt:float)->void:
 if not is_instance_valid(officer_art) or not officer_art.loaded or not is_instance_valid(player):return
 var visitor:=_visitor_near()
 if visitor:target_side=false;dwell=0.0
 var goal:Vector3=station.to_global(SIDE if target_side else POST)
 var before:=officer.global_position
 var delta:=Vector2(goal.x-before.x,goal.z-before.z)
 var wish:=Vector2.ZERO
 if delta.length()>.045 and _distance()>.60:
  wish=delta.normalized()*minf(.8,delta.length()/maxf(dt,.001))
 elif delta.length()<=.045 and officer.is_on_floor() and not visitor:
  dwell+=dt
  if dwell>=3.0:
   reached+=1;dwell=0.0;target_side=not target_side
 officer.velocity.x=move_toward(officer.velocity.x,wish.x,7.5*dt)
 officer.velocity.z=move_toward(officer.velocity.z,wish.y,7.5*dt)
 if not officer.is_on_floor():officer.velocity.y-=9.8*dt
 officer.move_and_slide()
 var motion:=officer.global_position-before
 var moved:=Vector2(motion.x,motion.z)
 travelled+=moved.length()
 var facing:Vector2=moved
 if facing.length()<.001 and visitor:facing=Vector2(player.global_position.x-officer.global_position.x,player.global_position.z-officer.global_position.z)
 elif facing.length()<.001:
  var look:Vector3=station.to_global(CITIZEN)-officer.global_position
  facing=Vector2(look.x,look.z)
 if facing.length()>.001:officer_art.rotation.y=lerp_angle(officer_art.rotation.y,atan2(-facing.x,-facing.y),minf(1.0,dt*10.0))
 officer_art.update_motion(dt,moved.length()/maxf(dt,.001),_distance())
 officer_triangles=officer_art.selected_triangles
 var next_duty:="Atiende visitante" if visitor else ("Revisa recepción" if target_side else "Atención ciudadana")
 if duty!=next_duty:_set_duty(next_duty)
 officer_label.visible=_distance()<8.5 and station.inside_building(player.global_position)
