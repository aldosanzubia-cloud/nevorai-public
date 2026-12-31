extends Node
const State=preload("res://scripts/synthetic_state.gd")
var store
var player:CharacterBody3D
var resident:CharacterBody3D
var weather:Node
var player_dose:=0.0
var sair_dose:=0.0
var sair_rest:=0.0
var suspended:=false
func setup(s,hero:CharacterBody3D,npc:CharacterBody3D,climate:Node)->void:
 store=s;player=hero;resident=npc;weather=climate
func sample(dt:float,actual_speed:float,sheltered:bool)->void:
 if suspended or not is_finite(dt) or dt<=0 or dt>.10:return
 var rain:float=weather.rain_strength
 var running:=actual_speed>2.8 and player.is_on_floor()
 # A dose is equivalent seconds of exertion in heavy rain. Weak/dry
 # weather does not add exposure. Sheltered rest slowly dissipates it.
 if store.health_condition()=="well":
  if not sheltered and rain>=.65 and running:
   player_dose=minf(State.HEALTH_DOSE,player_dose+dt*rain)
   if player_dose>=State.HEALTH_DOSE and store.health_exposure("player",player_dose,rain,true,false):player_dose=0
  elif sheltered:player_dose=maxf(0,player_dose-dt*.35)
 var sair_condition:String=store.health_condition("sair")
 var outside:=not interior(resident.position)
 if sair_condition=="well":
  if outside and rain>=.65 and resident.is_on_floor():
   sair_dose=minf(State.HEALTH_DOSE,sair_dose+dt*rain)
   if sair_dose>=State.HEALTH_DOSE and store.health_exposure("sair",sair_dose,rain,true,false):sair_dose=0
  elif not outside:sair_dose=maxf(0,sair_dose-dt*.35)
 else:
  var resting:bool=resident.phase=="rest" and resident.velocity.length()<.1 and resident.is_on_floor()
  if rain<.12 and resting:
   sair_rest+=dt
   if sair_rest>=State.HEALTH_REST and store.recover_sair(sair_rest,true,true):sair_rest=0
  elif not resting:sair_rest=0
 var name_text:="Sair Vey · Fatiga" if store.health_condition("sair")=="fatigued" else "Sair Vey · Recolector forestal"
 if resident.nameplate.text!=name_text:resident.nameplate.text=name_text
func interior(p:Vector3)->bool:
 return (p.x>=5.64 and p.x<=11.76 and p.z>=22.54 and p.z<=27.86) or (p.x>=6.08 and p.x<=12.72 and p.z>=30.63 and p.z<=35.97)
func position2(n:Node3D)->Vector2:return Vector2(n.global_position.x,n.global_position.z)
func clear_line(target:Vector3,exclusions:Array[RID])->bool:
 var q:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3(0,1.1,0),target,1)
 q.exclude=exclusions
 return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func clinic_ready()->bool:
 if suspended or store.health_condition()!="fatigued" or not player.is_on_floor() or not interior(player.position) or position2(player).distance_to(State.HEALTH_CLINIC)>State.HEALTH_RADIUS:return false
 return clear_line(Vector3(State.HEALTH_CLINIC.x,1.15,State.HEALTH_CLINIC.y),[player.get_rid()])
func interact()->String:
 if not clinic_ready():return ""
 if not store.treat_health("player",position2(player),true,true):return ""
 player_dose=0
 return "Atención de la clínica · Salud restaurada al 100%"
func aid_ready(responder:Node3D)->bool:
 if suspended or not is_instance_valid(responder) or not responder is CharacterBody3D or not player.is_on_floor() or not responder.is_on_floor() or store.health_condition()!="fatigued":return false
 if player.global_position.distance_to(responder.global_position)>1.8:return false
 return clear_line(responder.global_position+Vector3(0,1.1,0),[player.get_rid(),responder.get_rid()])
func accept_aid(responder:Node3D)->bool:
 if not aid_ready(responder):return false
 if not store.responder_aid("player",position2(player),position2(responder),true,true):return false
 player_dose=0
 return true
func speed_multiplier()->float:
 return .82 if store.health_condition()=="fatigued" else 1.0
func hint()->String:
 if store.health_condition()=="fatigued":return "Salud 72%% · Fatiga · Clínica %.0f m" % position2(player).distance_to(State.HEALTH_CLINIC)
 if player_dose>35:return "Fatiga de lluvia %d%% · Busca refugio" % roundi(player_dose/State.HEALTH_DOSE*100)
 return ""
func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:suspended=true
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:suspended=false
