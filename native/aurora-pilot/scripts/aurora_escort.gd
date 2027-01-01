extends Node3D
## Aylin's short, optional, session-only protection route. No ledger or save.
const RANGE:=3.8
const LOST_RANGE:=6.0
const LOST_LIMIT:=7.0
const ARRIVE:=.18
var phase:="idle"
var guardian:CharacterBody3D
var player:CharacterBody3D
var district:Node3D
var checkpoints:Array[Vector2]=[]
var checkpoint_index:=0
var marker:Label3D
var lost_seconds:=0.0
var paused:=false
var result:=""
var result_seconds:=0.0
var start_distance:=0.0

func setup(actor:CharacterBody3D,aylin:CharacterBody3D,terrain:Node3D)->void:
 name="GuardianEscort"
 player=actor;guardian=aylin;district=terrain
 guardian.escort=self
 marker=Label3D.new()
 marker.name="ResonanceWaypoint"
 marker.font_size=38;marker.pixel_size=.0045;marker.outline_size=8
 marker.modulate=Color("#9cf9df")
 marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 marker.visible=false
 add_child(marker)

func ready_action()->String:
 if phase=="active":return "cancel"
 if paused or result_seconds>0.0 or not guardian.talk_ready() or not player.is_on_floor() or not guardian.is_on_floor() or not line_clear():return ""
 return "start"

func line_clear()->bool:
 var ray:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3(0,1.1,0),guardian.global_position+Vector3(0,1.1,0),1)
 ray.exclude=[player.get_rid(),guardian.get_rid()]
 return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func hint()->String:
 if phase=="active":
  if lost_seconds>0.0:return "Escolta · Vuelve a Aylin (%.0f s)" % ceilf(maxf(0.0,LOST_LIMIT-lost_seconds))
  if guardian.player_distance()>RANGE:return "Escolta · Acércate a Aylin"
  return "Escolta · Sigue a Aylin %d/%d" % [checkpoint_index+1,checkpoints.size()]
 if result_seconds>0.0:return result
 return ""

func interact()->String:
 var action:=ready_action()
 if action=="cancel":return finish(false,"Escolta cancelada · Aylin vuelve a su ronda")
 if action!="start":return ""
 # Keep the guardian on her own physical patrol edges, not a teleport or a
 # shortcut through an unvalidated obstacle. Include 2 full subsequent legs.
 checkpoints.clear()
 var start:int=guardian.station_index
 if guardian.horizontal().distance_to(guardian.stations[start])<.35:
  start=(start+1)%guardian.stations.size()
 for i in range(3):checkpoints.append(guardian.stations[(start+i)%guardian.stations.size()])
 checkpoint_index=0
 start_distance=guardian.travelled
 phase="active";lost_seconds=0.0;result_seconds=0.0
 update_marker()
 return "Aylin: Mi corona perdió su resonancia. Acompáñame al círculo de luz, sin alejarte."

func finish(success:bool,message:String,failed:=false)->String:
 if phase!="active":return ""
 # Resume the original loop from the current target, without relocation.
 guardian.station_index=guardian.stations.find(checkpoints[checkpoint_index])
 guardian.dwell=0.0
 phase="success" if success else ("failed" if failed else "aborted")
 marker.visible=false;lost_seconds=0.0;result=message;result_seconds=7.0
 return message

func update_marker()->void:
 var p:=checkpoints[checkpoint_index]
 marker.position=Vector3(p.x,district.ground_height(p.x,p.y)+1.6,p.y)
 marker.text="✦ CÍRCULO DE LUZ" if checkpoint_index==checkpoints.size()-1 else "✦ RUTA DE AYLIN %d/%d" % [checkpoint_index+1,checkpoints.size()]
 marker.visible=true

func step(dt:float,blocked:bool,driving:bool)->void:
 paused=blocked
 result_seconds=maxf(0.0,result_seconds-dt)
 if phase!="active":
  marker.visible=not blocked and not driving and guardian.player_distance()<9.0 and result_seconds<=0.0
  if marker.visible:
   marker.position=guardian.position+Vector3(0,2.35,0)
   marker.text="✦ ESCOLTA OPCIONAL"
  return
 if driving:
  finish(false,"Escolta interrumpida · Continúa a pie");return
 if blocked:return
 var distance:float=guardian.player_distance()
 if distance>LOST_RANGE:
  lost_seconds+=dt
  if lost_seconds>=LOST_LIMIT:finish(false,"Escolta fallida · Aylin ha vuelto a su ronda",true)
  return
 lost_seconds=0.0
 if distance>2.4 or not player.is_on_floor() or not guardian.is_on_floor() or not line_clear():return
 if guardian.horizontal().distance_to(checkpoints[checkpoint_index])>ARRIVE:return
 if checkpoint_index==checkpoints.size()-1:
  # Arrived physically, not through a button or merely elapsed time.
  finish(true,"Escolta completada · Resonancia de Aylin restaurada")
 else:
  checkpoint_index+=1
  update_marker()

func wish(dt:float)->Vector2:
 if phase!="active" or paused:return Vector2.ZERO
 var distance:float=guardian.player_distance()
 if distance<1.15 or distance>RANGE or not player.is_on_floor():return Vector2.ZERO
 var before:Vector2=guardian.horizontal()
 var delta:=checkpoints[checkpoint_index]-before
 if delta.length()<=ARRIVE:return Vector2.ZERO
 var next:=before+delta.normalized()*.62
 var p:=Vector2(player.position.x,player.position.z)
 if next.distance_to(p)<.67:return Vector2.ZERO
 return delta.normalized()*minf(1.25,delta.length()/maxf(dt,.001))
