extends Node
## Original optional session-only courier activity. One report, two possible
## actual civic recipients. No collider, resource, currency, XP or save IO.
const ACCEPT:="Aceptar relevo"
const CANCEL:="Cancelar relevo"
const OFFER_SECONDS:=10.0
const RESULT_SECONDS:=6.0
const WEATHER_NAMES:=["Despejado","Nublado","Lluvia","Tormenta eléctrica","Secándose"]
var guide:Node3D
var council:Node3D
var observer:Node3D
var player:CharacterBody3D
var weather:Node
var priority_guard:Callable
var guide_guard:Callable
var receiver_guard:Callable
var phase:="idle"
var offer_seconds:=0.0
var armed_receiver:=""
var armed_serial:=0
var arm_seconds:=0.0
var serial:=0
var report_serial:=0
var pickup_weather:=""
var elapsed:=0.0
var assisted:=false
var receipts:Dictionary={}
var completed:=0
var result:=""
var result_seconds:=0.0

func setup(talia:Node3D,elena:Node3D,cira:Node3D,actor:CharacterBody3D,climate:Node,guard:Callable,at_guide:Callable,at_receiver:Callable)->bool:
 if not is_instance_valid(talia) or talia.citizen_name!="Talia" or not is_instance_valid(elena) or elena.citizen_name!="Elena Solís" or not is_instance_valid(cira) or cira.citizen_name!="Cira":return false
 if not is_instance_valid(actor) or not is_instance_valid(climate) or not guard.is_valid() or not at_guide.is_valid() or not at_receiver.is_valid():return false
 name="AuroraRelevo"
 guide=talia;council=elena;observer=cira;player=actor;weather=climate
 priority_guard=guard;guide_guard=at_guide;receiver_guard=at_receiver
 return true

func blocked()->bool:return not is_instance_valid(player) or not priority_guard.is_valid() or bool(priority_guard.call())
func guide_ready()->bool:
 return not blocked() and is_instance_valid(guide) and player.is_on_floor() and guide_guard.is_valid() and bool(guide_guard.call()) and guide.talk_ready()
func recipient_id(target:Node3D)->String:
 if is_instance_valid(target) and target==council:return "elena"
 if is_instance_valid(target) and target==observer:return "cira"
 return ""
func recipient_node(id:String)->Node3D:
 return council if id=="elena" else (observer if id=="cira" else null)
func recipient_name(id:String)->String:return "Elena" if id=="elena" else ("Cira" if id=="cira" else "")
func seal_name(id:String)->String:return "Municipal" if id=="elena" else "Observación"
func receiver_ready(id:String)->bool:
 var target:=recipient_node(id)
 return not blocked() and is_instance_valid(target) and player.is_on_floor() and receiver_guard.is_valid() and bool(receiver_guard.call(target)) and target.talk_ready()
func observed_weather()->String:
 if not is_instance_valid(weather):return "No disponible"
 var current:String=weather.weather_name
 return current if current in WEATHER_NAMES else "No disponible"
func clear_arms()->void:
 offer_seconds=0.0;armed_receiver="";armed_serial=0;arm_seconds=0.0
 if phase=="offered":phase="idle"
func primary_action()->String:
 if blocked():return ""
 if phase=="active":return CANCEL
 if offer_seconds>0.0 and phase=="offered" and guide_ready():return ACCEPT
 return ""
func is_primary_label(text:String)->bool:return text in [ACCEPT,CANCEL]
func is_delivery_label(text:String)->bool:return text in ["Entregar a Elena","Entregar a Cira"]
func talk_action(target:Node3D)->String:
 var id:=recipient_id(target)
 if phase!="active" or id.is_empty() or id!=armed_receiver or armed_serial!=report_serial or arm_seconds<=0.0 or not receiver_ready(id):return ""
 return "Entregar a "+recipient_name(id)
func status_record(id:String)->String:
 if not receipts.has(id):return ""
 var record:Dictionary=receipts[id]
 return "Sello %s · Parte de %s a %s."%[seal_name(id),record.departure,record.arrival]
func conversation(target:Node3D)->String:
 ## Called only after an actual, successful legacy NPC dialogue. The first
 ## conversation arms; no automatic acceptance or delivery on proximity.
 if blocked():clear_arms();return ""
 if target==guide:
  if not guide_ready():clear_arms();return ""
  clear_arms()
  if phase=="active":return "Parte en mano: Elena (A) o Cira (O)."
  phase="offered";offer_seconds=OFFER_SECONDS
  var summary:String=""
  if not receipts.is_empty():
   summary=" Sellos %d/2."%receipts.size()
  return "Relevo de sesión: Elena (A) o Cira (O)."+summary
 var id:=recipient_id(target)
 if id.is_empty():
  clear_arms();return ""
 offer_seconds=0.0
 if phase=="offered":phase="idle"
 if phase=="active" and receiver_ready(id):
  armed_receiver=id;armed_serial=report_serial;arm_seconds=OFFER_SECONDS
  return "¿Entregar el parte?"
 armed_receiver="";armed_serial=0;arm_seconds=0.0
 return status_record(id)
func interact_primary(action:String)->String:
 if action!=primary_action() or blocked():return ""
 if action==ACCEPT:
  if not guide_ready() or phase!="offered" or offer_seconds<=0.:return ""
  clear_arms();serial+=1;report_serial=serial;phase="active";pickup_weather=observed_weather();elapsed=0.;assisted=false;result="";result_seconds=0.
  return "Parte en mano · Elige Elena (A) o Cira (O). Sin plazo ni premio de Vélix."
 if action==CANCEL and phase=="active":
  clear_arms();report_serial=0;phase="cancelled";elapsed=0.;pickup_weather="";assisted=false
  result="Relevo cancelado · Exploración libre";result_seconds=RESULT_SECONDS
  return result
 return ""
func deliver(target:Node3D,expected_serial:int)->String:
 var id:=recipient_id(target)
 if phase!="active" or report_serial<=0 or expected_serial!=report_serial or armed_serial!=report_serial or id.is_empty() or id!=armed_receiver or arm_seconds<=0. or not receiver_ready(id):
  armed_receiver="";armed_serial=0;arm_seconds=0.
  return ""
 var arrival:=observed_weather()
 var record:Dictionary=receipts.get(id,{"best":-1.0})
 var previous:float=record.best
 var personal_best:=not assisted and (previous<0. or elapsed<previous)
 if personal_best:record.best=elapsed
 record.departure=pickup_weather;record.arrival=arrival;record.serial=report_serial;record.assisted=assisted
 receipts[id]=record;completed+=1
 # Consume once BEFORE response and clear both UI confirmations atomically.
 var ranked:bool=not assisted
 var seconds:=roundi(elapsed)
 clear_arms();report_serial=0;phase="complete"
 result="Sello "+seal_name(id)+(" · %d s"%seconds if ranked else " · Viaje asistido")
 if personal_best:result+=" · Récord"
 result_seconds=RESULT_SECONDS
 var lore:="El panel de Lúmina informa el clima actual, no un pronóstico." if id=="cira" else "La estación orienta viajes; aquí puedes consultar el estado municipal."
 return "%s: %s registrado. %s → %s. %s"%[recipient_name(id),seal_name(id),pickup_weather,arrival,lore]
func hint()->String:
 if blocked():return ""
 if phase=="offered" and offer_seconds>0.0 and guide_ready():return "Relevo opcional · Elena (A) o Cira (O)"
 if phase=="active":
  var p:=Vector2(player.global_position.x,player.global_position.z)
  var a:Vector3=council.officer.global_position
  var b:Vector3=observer.observer.global_position
  return "Relevo · A %.0f m / O %.0f m"%[p.distance_to(Vector2(a.x,a.z)),p.distance_to(Vector2(b.x,b.z))]
 return result if result_seconds>0. else ""
func step(dt:float,riding:bool,storm:bool)->void:
 if dt<=0. or dt>.1 or not is_finite(dt):return
 if phase=="active" and riding:assisted=true
 if blocked():
  clear_arms()
  return
 if phase=="offered":
  offer_seconds-=dt
  if offer_seconds<=0. or not guide_ready():clear_arms()
 if phase=="active":
  if not storm:elapsed=minf(999999.,elapsed+dt)
  if not armed_receiver.is_empty():
   arm_seconds-=dt
   if arm_seconds<=0. or not receiver_ready(armed_receiver):
    armed_receiver="";armed_serial=0;arm_seconds=0.
 if result_seconds>0.:result_seconds=maxf(0.,result_seconds-dt)
