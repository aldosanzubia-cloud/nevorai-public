extends Node3D
const State=preload("res://scripts/synthetic_state.gd")
const CommissionSite=preload("res://scripts/aurora_commission_site.gd")
const Worker=preload("res://scripts/aurora_civic_worker.gd")
const A:=Vector2(-12,2.8)
const B:=Vector2(-12,41.3)
const CORRIDOR_N:=Vector2(-16.5,2.8)
const CORRIDOR_S:=Vector2(-16.5,41.3)
var members:Array=[]
var ledger
var player:CharacterBody3D
var district:Node3D
var buildings:Node3D
var oren
var maia
var depot_stock:MeshInstance3D
var panel:MeshInstance3D
var phase:=""
var commission_phase:="idle"
var commission_site:Node3D
var quote_seconds:=0.0
var commission_retry:=0.0
const COMMISSION_WAY:=Vector2(-8.0,43.2)
func spot(p:Vector2,id:="")->Vector3:
 var y:float=district.ground_height(p.x,p.y) if id.is_empty() or not is_instance_valid(buildings) else buildings.floor_top(id)
 return Vector3(p.x,y+.065,p.y)
func setup(state,avatar:CharacterBody3D,expansion:Node3D,civic_buildings:Node3D)->void:
 ledger=state
 player=avatar
 district=expansion
 buildings=civic_buildings
 var c:Dictionary=ledger.civic_snapshot()
 oren=Worker.new()
 var o_at:=spot(State.CIVIC_DEPOT,"depot") if c.stage in ["stocked","delivering","complete"] else spot(State.CIVIC_SOURCE)
 oren.configure("oren",avatar,o_at,self)
 add_child(oren)
 maia=Worker.new()
 var m_at:=spot(State.CIVIC_DEPOT,"depot") if c.stage=="delivering" else (spot(State.CIVIC_WORKSHOP,"workshop") if c.stage=="complete" else spot(B))
 var order:Dictionary=ledger.commission_snapshot()
 if order.stage in ["foundation","complete"]:m_at=spot(State.COMMISSION_WORK)
 maia.configure("maia",avatar,m_at,self)
 add_child(maia)
 members=[oren,maia]
 depot_stock=prop(Vector3(.48,.29,.42),spot(State.CIVIC_DEPOT+Vector2(-1.14,0),"depot")+Vector3.UP*.1,Color("#aa8656"))
 panel=prop(Vector3(.56,.68,.14),spot(State.CIVIC_WORKSHOP+Vector2(-1.17,0),"workshop")+Vector3.UP*.38,Color("#8a6348"))
 sync()
 sync_commission()
func prop(size_:Vector3,at:Vector3,color:Color)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 var mesh:=BoxMesh.new()
 mesh.size=size_
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=color
 mat.roughness=.75
 n.mesh=mesh
 n.material_override=mat
 n.position=at
 add_child(n)
 return n
func set_route(worker,points:Array[Vector2],duty:String)->void:
 worker.route=points
 worker.duty=duty
func sync()->void:
 var c:Dictionary=ledger.civic_snapshot()
 if c.stage==phase:return
 phase=c.stage
 oren.cargo.visible=c.collector>0
 maia.cargo.visible=c.builder>0
 depot_stock.visible=c.stock>0
 panel.material_override.albedo_color=Color("#4f9b79") if c.installed==3 else Color("#8a6348")
 match phase:
  "requested":
   set_route(oren,[State.CIVIC_SOURCE],"Recogiendo material")
  "hauling":
   set_route(oren,[A,State.CIVIC_DEPOT],"Transportando 3 unidades")
  "stocked":
   set_route(oren,[A,State.CIVIC_SOURCE],"Material entregado")
   set_route(maia,[CORRIDOR_S,CORRIDOR_N,A,State.CIVIC_DEPOT],"Yendo al almacén")
  "delivering":
   set_route(maia,[A,CORRIDOR_N,CORRIDOR_S,B,State.CIVIC_WORKSHOP],"Llevando 3 unidades al taller")
  "complete":
   maia.duty="Taller restaurado"
func reset_quote()->void:quote_seconds=0.0
func quote_active()->bool:return quote_seconds>0.0 and is_instance_valid(maia) and maia.talk_ready() and ledger.commission_snapshot().stage=="idle" and phase=="complete"
func sync_commission()->void:
 var order:Dictionary=ledger.commission_snapshot()
 if phase!="complete" or order.stage==commission_phase:return
 commission_phase=order.stage
 commission_retry=0.0
 if commission_phase=="idle":return
 if not is_instance_valid(commission_site):
  commission_site=CommissionSite.new();add_child(commission_site);commission_site.setup(district)
 commission_site.sync(order)
 maia.cargo.visible=order.carried>0
 match commission_phase:
  "ordered","roof_loaded":
   set_route(maia,[B,COMMISSION_WAY,State.COMMISSION_WORK],"Llevando base al pabellón" if commission_phase=="ordered" else "Llevando cubierta al pabellón")
  "foundation":
   set_route(maia,[COMMISSION_WAY,B,State.CIVIC_WORKSHOP],"Regresando por la cubierta")
  "complete":
   maia.duty="Pabellón del Mirador terminado"
func clear_lot()->bool:
 return player.is_on_floor() and State.COMMISSION_LOT.distance_to(Vector2(player.position.x,player.position.z))>State.COMMISSION_CLEAR_RADIUS
func _physics_process(dt:float)->void:
 if ledger==null:return
 if quote_seconds>0.0:
  quote_seconds=maxf(0.0,quote_seconds-dt)
  if not maia.talk_ready():reset_quote()
 sync()
 sync_commission()
 match phase:
  "requested":
   if oren.route.is_empty():ledger.civic_action("oren","collect",oren.horizontal(),oren.is_on_floor())
  "hauling":
   if oren.route.is_empty():ledger.civic_action("oren","deposit",oren.horizontal(),oren.is_on_floor())
  "stocked":
   # Wait for collector to clear the narrow doorway before builder arrives.
   if maia.route.is_empty():ledger.civic_action("maia","withdraw",maia.horizontal(),maia.is_on_floor())
  "delivering":
   if maia.route.is_empty():ledger.civic_action("maia","repair",maia.horizontal(),maia.is_on_floor())
 sync()
 if phase=="complete" and maia.route.is_empty() and commission_phase in ["ordered","foundation","roof_loaded"]:
  commission_retry=maxf(0.0,commission_retry-dt)
  var ready:=commission_phase=="foundation" or clear_lot()
  if not ready:
   maia.duty="Despeja el área para construir"
   commission_site.marker.text="PABELLÓN · Despeja el área"
  elif commission_retry<=0.0:
   var action:String={"ordered":"foundation","foundation":"load_roof","roof_loaded":"finish"}[commission_phase]
   if not ledger.commission_action("maia",action,maia.horizontal(),maia.is_on_floor(),true):
    commission_retry=.75
    maia.duty="Esperando guardar la obra"
    commission_site.marker.text="PABELLÓN · Guardado pendiente"
 sync_commission()
func nearby():
 for w in members:
  if w.talk_ready():return w
 return null
func converse(worker)->String:
 if not worker.talk_ready():return ""
 if phase=="idle":
  var p:=Vector2(player.position.x,player.position.z)
  if ledger.civic_activate(worker.worker_id,p,worker.horizontal(),true,true):
   sync()
   return worker.citizen_name+": ¡Gracias! Pondremos en marcha la reparación del taller con materiales municipales."
 if phase=="complete" and worker.worker_id=="maia":
  if commission_phase!="idle":
   reset_quote()
   return "Maia: "+maia.duty+". Encargo pagado una sola vez."
  if ledger.state.credits<State.COMMISSION_COST:
   reset_quote()
   return "Maia: El pabellón cuesta 20 Vélix. No tienes saldo suficiente."
  if maia.horizontal().distance_to(State.CIVIC_WORKSHOP)>.4:
   reset_quote()
   return "Maia: Acércate cuando esté en el taller."
  if not quote_active():
   quote_seconds=8.0
   return "Maia: Pabellón del Mirador, 20 Vélix. Pulsa Confirmar 20 Vélix si lo quieres."
  reset_quote()
  var p:=Vector2(player.position.x,player.position.z)
  if ledger.commission_order("maia",p,maia.horizontal(),player.is_on_floor() and maia.is_on_floor(),maia.talk_ready(),true):
   sync_commission()
   return "Maia: Encargo confirmado · −20 Vélix. Llevaré dos unidades al Mirador."
  return "Maia: No se pudo guardar el encargo. No se cobró."
 reset_quote()
 return worker.citizen_name+": "+worker.duty+". El trabajo no tiene costo para tu expedición."

func covered(pos:Vector3)->bool:
 return buildings.inside_building(pos) or (is_instance_valid(commission_site) and commission_site.covered(pos))
