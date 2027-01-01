extends RefCounted
const LocalSave=preload("res://scripts/aurora_local_save.gd")
var local_save
var save_status:="Modo de prueba · sin guardado"
const SAIR_ID := "0-0:street:0"
const MARKET_POINT := Vector2(4.15,25.2)
const HOME_POINT := Vector2(4.0,21.3)
const MARKET_STOCK := .00125
const ECHO_ID:="eco_lumina_01"
const ECHO_POINT:=Vector2(-3.25,28.85)
const ECHO_REWARD:=12
const ECHO_XP:=15
const GARDEN_ID:="huerto_lumina_01"
const GARDEN_POINT:=Vector2(-3.65,23.0)
const GARDEN_RADIUS:=2.1
const GARDEN_TICK_SECONDS:=4.0
const GARDEN_HARVEST:=2
const GARDEN_MAX_TICKS:=2147483647
const WOOD_POINT:=Vector2(-15,19)
const STONE_POINT:=Vector2(17,8)
const WORK_POINT:=Vector2(-12,46)
const WORK_RADIUS:=2.15
const WORK_MATERIALS:=2
const HEALTH_CLINIC:=Vector2(8.65,33.3)
const HEALTH_RADIUS:=1.55
const HEALTH_DOSE:=150.0
const HEALTH_REST:=60.0
const HEALTH_PEOPLE:=["player","sair"]
func empty_health()->Dictionary:
 return {"condition":"well","vitality":100,"episodes":0,"treatments":0}
func health_condition(person:String="player")->String:
 if person not in HEALTH_PEOPLE:return ""
 if not state.has("health"):return "well"
 return state.health[person].condition
func health_snapshot(person:String="player")->Dictionary:
 if person not in HEALTH_PEOPLE:return {}
 return state.get("health",{}).get(person,empty_health()).duplicate(true)
func empty_works()->Dictionary:
 return {"wood":0,"stone":0,"wood_collected":false,"stone_collected":false,"built":false}
func work_snapshot()->Dictionary:
 return state.get("works",empty_works()).duplicate(true)
func empty_garden()->Dictionary:
 return {"planted":false,"harvested":false,"moisture":0,"growth":0,"ticks":0}
var state := {"schema_version":3,"garden":empty_garden(),"discovery_receipt":null,"resources":{"lumina_seed":0,"lumina_fiber":0},"kind":"native.synthetic","revision":0,"city":"0-0","credits":180,"xp":0,"gear":[],"log":[{"text":"Comienza tu expedición con 180 Vélix.","year":1}],"local_market_stock":80.0,"residents":{"0-0:street:0":{"name":"Sair Vey","job":"Recolector forestal","species":"human","goal":"market","funds":40,"supply":0,"market_receipt":null,"memory":[],"met":false,"revision":0}}}
# Strictly validate the known pilot schema; reject non-finite, wrong type and impossible receipts.
func _has_exact_keys(d:Dictionary,keys:Array)->bool:
 if d.size()!=keys.size():return false
 for key in keys:
  if not d.has(key):return false
 return true
func validate_snapshot(d:Dictionary)->bool:
 var keys:Array=["schema_version","kind","revision","city","credits","xp","gear","log","local_market_stock","residents"]
 var version:Variant=d.get("schema_version")
 if typeof(version)!=TYPE_INT or version<1 or version>12:return false
 if version>=2:keys.append_array(["discovery_receipt","resources"])
 if version>=3:keys.append("garden")
 if version>=4:keys.append("works")
 if version>=5:keys.append("health")
 if version==6 or (version==7 and d.has("civic")) or version==8 or ((version==9 or version==10 or version==12) and d.has("civic")) or version==11:keys.append("civic")
 if version==7 or (version>=8 and d.has("meteorite")):keys.append("meteorite")
 if version==8 or (version>=9 and d.has("commission")):keys.append("commission")
 if version==9 or (version>=10 and d.has("fabrication")):keys.append("fabrication")
 if version==10 or (version>=11 and d.has("impact_quest")):keys.append("impact_quest")
 if version==11 or (version>=12 and d.has("city_hall")):keys.append("city_hall")
 if version==12:keys.append("bank")
 if not _has_exact_keys(d,keys) or d.get("kind")!="native.synthetic" or d.get("city")!="0-0":return false
 if typeof(d.get("credits"))!=TYPE_INT or typeof(d.get("revision"))!=TYPE_INT or typeof(d.get("xp"))!=TYPE_INT:return false
 var owned:Variant=d.get("gear")
 if typeof(owned)!=TYPE_ARRAY or (owned!=[] and owned!=["scanner"]):return false
 var scanned:=false
 if version>=2:
  var resources:Variant=d.get("resources")
  var resource_keys:=["lumina_seed","lumina_fiber"] if version>=3 else ["lumina_seed"]
  if typeof(resources)!=TYPE_DICTIONARY or not _has_exact_keys(resources,resource_keys) or typeof(resources.get("lumina_seed"))!=TYPE_INT:return false
  if version>=3 and typeof(resources.get("lumina_fiber"))!=TYPE_INT:return false
  var receipt:Variant=d.get("discovery_receipt")
  if receipt!=null:
   if owned!=["scanner"] or typeof(receipt)!=TYPE_DICTIONARY or not _has_exact_keys(receipt,["id","x","z","credits","xp","seed"]):return false
   if receipt.get("id")!=ECHO_ID or receipt.get("credits")!=ECHO_REWARD or receipt.get("xp")!=ECHO_XP or receipt.get("seed")!=1:return false
   for coord in ["x","z"]:
    var v:Variant=receipt.get(coord)
    if (typeof(v)!=TYPE_FLOAT and typeof(v)!=TYPE_INT) or not is_finite(float(v)):return false
   if not echo_position_valid(Vector2(receipt.x,receipt.z)):return false
   scanned=true
  if version==2 and resources.lumina_seed!=(1 if scanned else 0):return false
 var planted:=false
 var harvested:=false
 if version>=3:
  var garden:Variant=d.get("garden")
  if typeof(garden)!=TYPE_DICTIONARY or not _has_exact_keys(garden,["planted","harvested","moisture","growth","ticks"]):return false
  if typeof(garden.planted)!=TYPE_BOOL or typeof(garden.harvested)!=TYPE_BOOL:return false
  for key in ["moisture","growth","ticks"]:
   if typeof(garden[key])!=TYPE_INT:return false
  if garden.moisture<0 or garden.moisture>1000 or garden.growth<0 or garden.growth>1000 or garden.ticks<0 or garden.ticks>GARDEN_MAX_TICKS:return false
  planted=garden.planted
  harvested=garden.harvested
  if not planted and garden!=empty_garden():return false
  if planted and (not scanned or (garden.ticks==0 and (garden.moisture!=300 or garden.growth!=0))):return false
  # Growth can never exceed 200 permille per 4-second tick.
  if garden.growth>garden.ticks*200 or (harvested and (not planted or garden.growth!=1000)):return false
  if d.resources.lumina_seed!=(1 if scanned and not planted else 0):return false
  if d.resources.lumina_fiber!=(GARDEN_HARVEST if harvested else 0):return false
 var expected_credits:int=(65 if owned==["scanner"] else 180)+(ECHO_REWARD if scanned else 0)
 var expected_revision:int=(1 if owned==["scanner"] else 0)+(1 if scanned else 0)+int(planted)+int(harvested)
 if version>=4:
  var w:Variant=d.get("works")
  if typeof(w)!=TYPE_DICTIONARY or not _has_exact_keys(w,["wood","stone","wood_collected","stone_collected","built"]):return false
  for key in ["wood_collected","stone_collected","built"]:
   if typeof(w[key])!=TYPE_BOOL:return false
  for key in ["wood","stone"]:
   if typeof(w[key])!=TYPE_INT:return false
  if w.built and (not w.wood_collected or not w.stone_collected):return false
  if w.wood!=(WORK_MATERIALS if w.wood_collected and not w.built else 0) or w.stone!=(WORK_MATERIALS if w.stone_collected and not w.built else 0):return false
  if version==4 and not (w.wood_collected or w.stone_collected):return false
  expected_revision+=int(w.wood_collected)+int(w.stone_collected)+int(w.built)
 if version>=5:
  var h:Variant=d.get("health")
  if typeof(h)!=TYPE_DICTIONARY or not _has_exact_keys(h,HEALTH_PEOPLE):return false
  var any_episode:=false
  for person in HEALTH_PEOPLE:
   var record:Variant=h.get(person)
   if typeof(record)!=TYPE_DICTIONARY or not _has_exact_keys(record,["condition","vitality","episodes","treatments"]):return false
   if typeof(record.vitality)!=TYPE_INT or typeof(record.episodes)!=TYPE_INT or typeof(record.treatments)!=TYPE_INT:return false
   if record.episodes<0 or record.episodes>2147483647 or record.treatments<0 or record.treatments>record.episodes:return false
   if record.episodes-record.treatments not in [0,1]:return false
   var fatigued:bool=record.episodes>record.treatments
   if record.condition!=("fatigued" if fatigued else "well") or record.vitality!=((72 if person=="player" else 75) if fatigued else 100):return false
   any_episode=any_episode or record.episodes>0
  if version==5 and not any_episode:return false
 if (version==6 or (version==7 and d.has("civic")) or version==8 or ((version==9 or version==10 or version==12) and d.has("civic")) or version==11) and not civic_valid(d.get("civic")):return false
 if (version==7 or (version>=8 and d.has("meteorite"))) and not meteorite_valid(d.get("meteorite")):return false
 if version>=8 and d.has("commission"):
  if not d.has("civic") or d.civic.stage!="complete" or not commission_valid(d.get("commission")):return false
  expected_credits-=COMMISSION_COST
  expected_revision+=1
 if version>=9 and d.has("fabrication"):
  var f:Variant=d.get("fabrication")
  if not fabrication_valid(f):return false
  expected_credits+=FAB_SALE if f.sold else 0
  expected_revision+=int(f.wood_taken)+int(f.stone_taken)+int(f.crafted)+int(f.sold)
 var expected_xp:int=ECHO_XP if scanned else 0
 if version==10 or (version>=11 and d.has("impact_quest")):
  if not d.has("meteorite") or not impact_quest_valid(d.get("impact_quest")):return false
  var recorded:bool=d.impact_quest.stage=="recorded"
  if recorded and owned!=["scanner"]:return false
  expected_revision+=1+int(recorded)
  expected_xp+=IMPACT_QUEST_XP if recorded else 0
 if version==11 or (version>=12 and d.has("city_hall")):
  if not d.has("civic") or not city_hall_valid(d.get("city_hall")):return false
  expected_revision+=1
 var bank_balance:=0
 if version==12:
  if not bank_valid(d.get("bank")):return false
  bank_balance=d.bank.balance
  expected_revision+=d.bank.seq
 if d.credits<0 or d.credits+bank_balance!=expected_credits or d.revision!=expected_revision or d.xp!=expected_xp:return false
 var logs:Variant=d.get("log")
 if typeof(logs)!=TYPE_ARRAY or logs.size()!=d.revision+1:return false
 if version==12 and not bank_history_valid(d.bank,logs):return false
 for e in logs:
  if typeof(e)!=TYPE_DICTIONARY or typeof(e.get("text"))!=TYPE_STRING or e.text.length()>120 or e.get("year")!=1:return false
 var stock:Variant=d.get("local_market_stock")
 if typeof(stock)!=TYPE_FLOAT and typeof(stock)!=TYPE_INT:return false
 if not is_finite(float(stock)) or stock<0 or stock>80:return false
 var residents:Variant=d.get("residents")
 if typeof(residents)!=TYPE_DICTIONARY or residents.size()!=1 or typeof(residents.get(SAIR_ID))!=TYPE_DICTIONARY:return false
 var r:Dictionary=residents[SAIR_ID]
 if not _has_exact_keys(r,["name","job","species","goal","funds","supply","market_receipt","memory","met","revision"]):return false
 if r.get("name")!="Sair Vey" or r.get("job")!="Recolector forestal" or r.get("species")!="human":return false
 if typeof(r.get("met"))!=TYPE_BOOL or typeof(r.get("revision"))!=TYPE_INT or typeof(r.get("funds"))!=TYPE_INT or typeof(r.get("supply"))!=TYPE_INT:return false
 var memory:Variant=r.get("memory")
 if typeof(memory)!=TYPE_ARRAY or memory.size()!=r.revision+int(r.met) or memory.size()>3:return false
 for line in memory:
  if typeof(line)!=TYPE_STRING or line.length()>160:return false
 var goal:Variant=r.get("goal")
 if goal=="market":return r.get("market_receipt")==null and r.funds==40 and r.supply==0 and r.revision==0
 if goal!="return" and goal!="rest":return false
 var receipt:Variant=r.get("market_receipt")
 if typeof(receipt)!=TYPE_DICTIONARY or not _has_exact_keys(receipt,["tick","paid","provisions","stock","mode","x","z"]) or receipt.get("tick")!=1 or typeof(receipt.get("paid"))!=TYPE_INT or typeof(receipt.get("provisions"))!=TYPE_INT:return false
 var paid:int=receipt.paid
 if paid<1 or paid>13 or receipt.provisions!=paid*4 or r.funds!=40-paid or r.supply!=paid*4:return false
 if r.revision!=(2 if goal=="rest" else 1):return false
 for k in ["stock","x","z"]:
  if typeof(receipt.get(k))!=TYPE_FLOAT and typeof(receipt.get(k))!=TYPE_INT:return false
  if not is_finite(float(receipt[k])):return false
 return stock<=80.0-paid*MARKET_STOCK+.0000001 and absf(receipt.stock-paid*MARKET_STOCK)<.0000001 and Vector2(receipt.x,receipt.z).distance_to(MARKET_POINT)<=1.0 and receipt.get("mode")=="presencial en la entrada del mercado"

func enable_local_save(file_path:String)->void:
 local_save=LocalSave.new(file_path)
 var loaded:Dictionary=local_save.load_state(validate_snapshot)
 if not loaded.is_empty():
  state=loaded
  # Preserve V4 (schema 1) and V5 (schema 2) exactly on input; only a new
  # successful mutation writes schema 3. Loading alone never destroys old files.
  if state.schema_version<3:
   var migrated:=state.duplicate(true)
   if migrated.schema_version==1:
    migrated.discovery_receipt=null
    migrated.resources={"lumina_seed":0}
   migrated.schema_version=3
   migrated.resources.lumina_fiber=0
   migrated.garden=empty_garden()
   if validate_snapshot(migrated):state=migrated
 save_status=local_save.status
func apply_change(next:Dictionary)->bool:
 if local_save!=null:
  if not local_save.commit(next,validate_snapshot):
   save_status=local_save.status
   return false
  save_status=local_save.status
 state=next
 return true

func scanner_range()->float:
 return 7.0 if state.gear.has("scanner") else 3.8
func buy_scanner()->bool:
 if state.gear.has("scanner") or state.credits < 115:
  return false
 var next := state.duplicate(true)
 next.credits -= 115
 next.gear.append("scanner")
 next.log.push_front({"text":"Compraste Escáner de pulso · −115 VÉL","year":1})
 next.revision += 1
 return apply_change(next)

func echo_position_valid(pos:Vector2)->bool:
 if not is_finite(pos.x) or not is_finite(pos.y):return false
 if pos.x< -4.7 or pos.x>12.42 or pos.y<19.9 or pos.y>30.1:return false
 if pos.x>=5.64 and pos.x<=11.76 and pos.y>=22.54 and pos.y<=27.86:return false
 return pos.distance_to(ECHO_POINT)<=7.0

func scan_echo(id:String,physical_pos:Vector2,grounded:bool,visible_line:bool)->bool:
 if id!=ECHO_ID or not grounded or not visible_line or not state.gear.has("scanner") or state.discovery_receipt!=null or not echo_position_valid(physical_pos):return false
 var next:=state.duplicate(true)
 next.credits+=ECHO_REWARD
 next.xp+=ECHO_XP
 next.resources.lumina_seed=1
 next.discovery_receipt={"id":ECHO_ID,"x":physical_pos.x,"z":physical_pos.y,"credits":ECHO_REWARD,"xp":ECHO_XP,"seed":1}
 next.log.push_front({"text":"Registraste el Eco de Lúmina · +12 VÉL / +15 XP","year":1})
 next.revision+=1
 return apply_change(next)

# All garden actions use the same physical eligibility as the scene interaction.
func garden_position_valid(pos:Vector2)->bool:
 if not is_finite(pos.x) or not is_finite(pos.y):return false
 if pos.x< -4.7 or pos.x>12.42 or pos.y<19.9 or pos.y>30.1:return false
 return pos.distance_to(GARDEN_POINT)<=GARDEN_RADIUS

func garden_stage()->String:
 var g:Dictionary=state.garden
 if g.harvested:return "harvested"
 if not g.planted:return "empty"
 if g.growth>=1000:return "mature"
 if g.growth>=660:return "flower"
 if g.growth>=250:return "sprout"
 return "planted"

func plant_garden(id:String,physical_pos:Vector2,grounded:bool,visible_line:bool)->bool:
 if id!=GARDEN_ID or not grounded or not visible_line or not garden_position_valid(physical_pos):return false
 if state.discovery_receipt==null or state.resources.lumina_seed!=1 or state.garden.planted:return false
 var next:=state.duplicate(true)
 next.resources.lumina_seed-=1
 next.garden={"planted":true,"harvested":false,"moisture":300,"growth":0,"ticks":0}
 next.log.push_front({"text":"Sembraste una semilla lumínica en el huerto.","year":1})
 next.revision+=1
 return apply_change(next)

# One fixed four-second active simulation tick. Rain is derived from existing
# district weather. No offline accrual, no reward until a physical harvest.
func advance_garden(rain_strength:float)->bool:
 if not is_finite(rain_strength) or rain_strength<0.0 or rain_strength>1.0:return false
 var garden:Dictionary=state.garden
 if not garden.planted or garden.harvested or garden.growth>=1000 or garden.ticks>=GARDEN_MAX_TICKS:return false
 var next:=state.duplicate(true)
 next.garden.moisture=clampi(garden.moisture+roundi(rain_strength*160.0)-40,0,1000)
 next.garden.growth=mini(1000,garden.growth+floori(next.garden.moisture/5.0))
 next.garden.ticks+=1
 return apply_change(next)

func harvest_garden(id:String,physical_pos:Vector2,grounded:bool,visible_line:bool)->bool:
 if id!=GARDEN_ID or not grounded or not visible_line or not garden_position_valid(physical_pos):return false
 if garden_stage()!="mature":return false
 var next:=state.duplicate(true)
 next.resources.lumina_fiber+=GARDEN_HARVEST
 next.garden.harvested=true
 next.log.push_front({"text":"Cosechaste 2 fibras lumínicas del huerto.","year":1})
 next.revision+=1
 return apply_change(next)

func resident_snapshot()->Dictionary:
 return state.residents[SAIR_ID].duplicate(true)
func resident_purchase(id:String,physical_pos:Vector2,grounded:bool)->bool:
 if id!=SAIR_ID or not grounded or not is_finite(physical_pos.x) or not is_finite(physical_pos.y) or physical_pos.distance_to(MARKET_POINT)>1.0:return false
 var old:Dictionary=state.residents[SAIR_ID]
 var stock:float=state.local_market_stock
 if old.goal!="market" or old.market_receipt!=null or not is_finite(stock) or stock<MARKET_STOCK or not is_finite(float(old.funds)) or old.funds<1 or not is_finite(float(old.supply)) or old.supply<0 or old.supply>100:return false
 var paid:=mini(13,mini(floori(old.funds),mini(floori((100-old.supply)/4.0),floori(stock/MARKET_STOCK))))
 if paid<=0:return false
 var next:=state.duplicate(true)
 var n:Dictionary=next.residents[SAIR_ID]
 var parcels:=paid*4
 var debit:=paid*MARKET_STOCK
 n.funds-=paid
 n.supply+=parcels
 next.local_market_stock=maxf(0.0,stock-debit)
 n.market_receipt={"tick":1,"paid":paid,"provisions":parcels,"stock":debit,"mode":"presencial en la entrada del mercado","x":physical_pos.x,"z":physical_pos.y}
 n.goal="return"
 n.memory.push_front("Compró %d provisiones por %d fondos propios en el mercado." % [parcels,paid])
 n.revision+=1
 return apply_change(next)
func resident_returned(id:String,physical_pos:Vector2,grounded:bool)->bool:
 if id!=SAIR_ID or not grounded or not is_finite(physical_pos.x) or not is_finite(physical_pos.y) or physical_pos.distance_to(HOME_POINT)>.16:return false
 var old:Dictionary=state.residents[SAIR_ID]
 if old.goal!="return" or old.market_receipt==null:return false
 var next:=state.duplicate(true)
 var n:Dictionary=next.residents[SAIR_ID]
 n.goal="rest"
 n.memory.push_front("Regresó a su punto de descanso con sus provisiones.")
 n.revision+=1
 return apply_change(next)
func resident_greet(id:String,near:bool)->bool:
 if id!=SAIR_ID or not near:return false
 if not state.residents[SAIR_ID].met:
  var next:=state.duplicate(true)
  next.residents[SAIR_ID].met=true
  next.residents[SAIR_ID].memory.push_front("Conversó con el explorador.")
  return apply_change(next)
 return true

# Schema 4 is opt-in on the first actual materials transaction. Older profiles
# continue to use their existing schema and byte-for-byte load contract.
func work_position_valid(id:String,pos:Vector2)->bool:
 if not is_finite(pos.x) or not is_finite(pos.y):return false
 if id not in ["wood","stone","build"]:return false
 var target:=WOOD_POINT if id=="wood" else (STONE_POINT if id=="stone" else WORK_POINT)
 return pos.distance_to(target)<=WORK_RADIUS
func work_available(id:String)->bool:
 var w:=work_snapshot()
 if id=="wood":return not w.wood_collected
 if id=="stone":return not w.stone_collected
 return id=="build" and not w.built and w.wood==WORK_MATERIALS and w.stone==WORK_MATERIALS
func work_action(id:String,pos:Vector2,grounded:bool,visible_line:bool)->bool:
 if not grounded or not visible_line or not work_position_valid(id,pos) or not work_available(id):return false
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,4)
 var w:=work_snapshot()
 var message:String
 if id=="build":
  w.wood-=WORK_MATERIALS
  w.stone-=WORK_MATERIALS
  w.built=true
  message="Restauraste el refugio del bosque con 2 maderas y 2 piedras."
 else:
  w[id]=WORK_MATERIALS
  w[id+"_collected"]=true
  message="Recogiste 2 maderas caídas." if id=="wood" else "Recogiste 2 piedras sueltas."
 next.works=w
 next.revision+=1
 next.log.push_front({"text":message,"year":1})
 if not validate_snapshot(next):return false
 return apply_change(next)

# Health uses its own conserved episode/treatment counts. The old player
# receipt count, purchases, XP, garden and materials remain independent.
func _health_change(person:String,fatigue:bool)->bool:
 if person not in HEALTH_PEOPLE:return false
 var h:=health_snapshot(person)
 if (h.condition=="fatigued")==fatigue:return false
 if fatigue and h.episodes>=2147483647:return false
 if fatigue:
  h.episodes+=1
  h.condition="fatigued"
  h.vitality=72 if person=="player" else 75
 else:
  h.treatments+=1
  h.condition="well"
  h.vitality=100
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,5)
 if not next.has("works"):next.works=empty_works()
 if not next.has("health"):next.health={"player":empty_health(),"sair":empty_health()}
 next.health[person]=h
 if not validate_snapshot(next):return false
 return apply_change(next)
func health_exposure(person:String,measured_dose:float,rain_strength:float,active:bool,sheltered:bool)->bool:
 if not is_finite(measured_dose) or not is_finite(rain_strength) or measured_dose<HEALTH_DOSE or rain_strength<.65 or rain_strength>1.0 or not active or sheltered:return false
 return _health_change(person,true)
func treat_health(person:String,physical_pos:Vector2,grounded:bool,visible_line:bool)->bool:
 if not grounded or not visible_line or not is_finite(physical_pos.x) or not is_finite(physical_pos.y) or physical_pos.distance_to(HEALTH_CLINIC)>HEALTH_RADIUS:return false
 return _health_change(person,false)
func recover_sair(measured_rest:float,dry:bool,resting:bool)->bool:
 if not is_finite(measured_rest) or measured_rest<HEALTH_REST or not dry or not resting:return false
 return _health_change("sair",false)
func responder_aid(person:String,patient:Vector2,responder:Vector2,both_grounded:bool,visible_line:bool)->bool:
 if not both_grounded or not visible_line or not is_finite(patient.x) or not is_finite(patient.y) or not is_finite(responder.x) or not is_finite(responder.y) or patient.distance_to(responder)>1.8:return false
 return _health_change(person,false)


# Finite municipal materials are independent of the player's economy and quests.
const CIVIC_SOURCE:=Vector2(-16,3.1)
const CIVIC_DEPOT:=Vector2(-12,-1.2)
const CIVIC_WORKSHOP:=Vector2(-12,38.4)
const CIVIC_PHASES:={
 "requested":[0,0,0,0,0],
 "hauling":[3,0,3,0,0],
 "stocked":[3,3,0,0,0],
 "delivering":[3,0,0,3,0],
 "complete":[3,0,0,0,3]}
func civic_row(stage:String)->Dictionary:
 var amounts:Array=CIVIC_PHASES.get(stage,[0,0,0,0,0])
 return {"stage":stage,"produced":amounts[0],"stock":amounts[1],"collector":amounts[2],"builder":amounts[3],"installed":amounts[4]}
func civic_snapshot()->Dictionary:
 return state.get("civic",civic_row("idle")).duplicate(true)
func civic_valid(data:Variant)->bool:
 if typeof(data)!=TYPE_DICTIONARY or not _has_exact_keys(data,["stage","produced","stock","collector","builder","installed"]):return false
 if typeof(data.stage)!=TYPE_STRING or not CIVIC_PHASES.has(data.stage):return false
 for k in ["produced","stock","collector","builder","installed"]:
  if typeof(data[k])!=TYPE_INT:return false
 return data==civic_row(data.stage)
func civic_activate(worker:String,player_pos:Vector2,worker_pos:Vector2,grounded:bool,visible_line:bool)->bool:
 if worker not in ["oren","maia"] or not grounded or not visible_line or not player_pos.is_finite() or not worker_pos.is_finite() or player_pos.distance_to(worker_pos)>1.9 or state.has("civic"):return false
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,6)
 if not next.has("works"):next.works=empty_works()
 if not next.has("health"):next.health={"player":empty_health(),"sair":empty_health()}
 next.civic=civic_row("requested")
 return validate_snapshot(next) and apply_change(next)
func civic_action(worker:String,action:String,pos:Vector2,grounded:bool)->bool:
 if not grounded or not pos.is_finite() or not state.has("civic"):return false
 var transitions:Dictionary={"collect":["oren","requested",CIVIC_SOURCE,"hauling"],"deposit":["oren","hauling",CIVIC_DEPOT,"stocked"],"withdraw":["maia","stocked",CIVIC_DEPOT,"delivering"],"repair":["maia","delivering",CIVIC_WORKSHOP,"complete"]}
 if not transitions.has(action):return false
 var t:Array=transitions[action]
 if t[0]!=worker or t[1]!=state.civic.stage or pos.distance_to(t[2])>.4:return false
 var next:=state.duplicate(true)
 next.civic=civic_row(t[3])
 return validate_snapshot(next) and apply_change(next)

# A single fixed fictional meteorite event; geometry is deterministic from this receipt.
const METEORITE_CENTER:=Vector2(20,-12)
const METEORITE_TRIGGER:=Vector2(14.9,-12)
const METEORITE_EVENT:="aurora_meteorite_01"
const METEORITE_WARN_SECONDS:=8.0
func meteorite_receipt()->Dictionary:
 return {"id":METEORITE_EVENT,"x":20,"z":-12,"radius":3,"impacted":true}
func meteorite_valid(data:Variant)->bool:
 if typeof(data)!=TYPE_DICTIONARY or not _has_exact_keys(data,["id","x","z","radius","impacted"]):return false
 if typeof(data.x)!=TYPE_INT or typeof(data.z)!=TYPE_INT or typeof(data.radius)!=TYPE_INT or typeof(data.impacted)!=TYPE_BOOL:return false
 return data==meteorite_receipt()
func meteorite_complete(event:String,center:Vector2,warning_elapsed:float,impact_reached:bool)->bool:
 if state.has("meteorite") or event!=METEORITE_EVENT or center!=METEORITE_CENTER or not is_finite(warning_elapsed) or warning_elapsed<METEORITE_WARN_SECONDS or not impact_reached:return false
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,7)
 if not next.has("works"):next.works=empty_works()
 if not next.has("health"):next.health={"player":empty_health(),"sair":empty_health()}
 next.meteorite=meteorite_receipt()
 return validate_snapshot(next) and apply_change(next)


# One fixed-site paid player commission, after the original civic repair.
# The purchased prefabricated units are independent of both old resource ledgers.
const COMMISSION_COST:=20
const COMMISSION_LOT:=Vector2(-6.5,49.0)
const COMMISSION_WORK:=Vector2(-6.5,46.65)
const COMMISSION_CLEAR_RADIUS:=2.8
const COMMISSION_PHASES:={
 "ordered":[1,1,0],
 "foundation":[1,0,1],
 "roof_loaded":[2,1,1],
 "complete":[2,0,2]
}
func commission_row(stage:String)->Dictionary:
 var units:Array=COMMISSION_PHASES.get(stage,[0,0,0])
 return {"stage":stage,"paid":COMMISSION_COST if stage!="idle" else 0,"supplied":units[0],"carried":units[1],"installed":units[2]}
func commission_snapshot()->Dictionary:
 return state.get("commission",commission_row("idle")).duplicate(true)
func commission_valid(data:Variant)->bool:
 if typeof(data)!=TYPE_DICTIONARY or not _has_exact_keys(data,["stage","paid","supplied","carried","installed"]):return false
 if typeof(data.stage)!=TYPE_STRING or not COMMISSION_PHASES.has(data.stage):return false
 for k in ["paid","supplied","carried","installed"]:
  if typeof(data[k])!=TYPE_INT:return false
 return data==commission_row(data.stage)
func commission_order(worker:String,player_pos:Vector2,worker_pos:Vector2,both_grounded:bool,visible_line:bool,confirmed:bool)->bool:
 if worker!="maia" or not both_grounded or not visible_line or not confirmed or not player_pos.is_finite() or not worker_pos.is_finite():return false
 if state.has("commission") or civic_snapshot().stage!="complete" or state.credits<COMMISSION_COST:return false
 if player_pos.distance_to(worker_pos)>1.9 or worker_pos.distance_to(CIVIC_WORKSHOP)>.4:return false
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,8)
 next.credits-=COMMISSION_COST
 next.revision+=1
 next.log.push_front({"text":"Encargaste el pabellón del Mirador · −20 Vélix.","year":1})
 next.commission=commission_row("ordered")
 return validate_snapshot(next) and apply_change(next)
func commission_action(worker:String,action:String,pos:Vector2,grounded:bool,site_clear:bool)->bool:
 if worker!="maia" or not grounded or not site_clear or not pos.is_finite() or not state.has("commission"):return false
 var transitions:Dictionary={"foundation":["ordered",COMMISSION_WORK,"foundation"],"load_roof":["foundation",CIVIC_WORKSHOP,"roof_loaded"],"finish":["roof_loaded",COMMISSION_WORK,"complete"]}
 if not transitions.has(action):return false
 var t:Array=transitions[action]
 if state.commission.stage!=t[0] or pos.distance_to(t[1])>.4:return false
 var next:=state.duplicate(true)
 next.commission=commission_row(t[2])
 return validate_snapshot(next) and apply_change(next)

# One finite community-supplies lot, intentionally separate from old repair,
# municipal, provision and pavilion ledgers. No passive regeneration/income.
const FAB_WOOD:=Vector2(-13.5,14.0)
const FAB_STONE:=Vector2(15.0,29.0)
const FAB_BENCH:=Vector2(-14.1,36.5)
const FAB_MARKET:=Vector2(9.45,24.65)
const FAB_RADIUS:=1.6
const FAB_SALE:=8
const FAB_POINTS:={ "wood":FAB_WOOD, "stone":FAB_STONE, "craft":FAB_BENCH, "sell":FAB_MARKET }
func fabrication_snapshot()->Dictionary:
 return state.get("fabrication",fabrication_row(false,false,false,false)).duplicate(true)
func fabrication_row(wood:bool,stone:bool,crafted:bool,sold:bool)->Dictionary:
 return {"wood_taken":wood,"stone_taken":stone,"crafted":crafted,"sold":sold,"wood":int(wood and not crafted),"stone":int(stone and not crafted),"kit":int(crafted and not sold),"market_received":int(sold)}
func fabrication_valid(data:Variant)->bool:
 if typeof(data)!=TYPE_DICTIONARY or not _has_exact_keys(data,["wood_taken","stone_taken","crafted","sold","wood","stone","kit","market_received"]):return false
 for k in ["wood_taken","stone_taken","crafted","sold"]:
  if typeof(data[k])!=TYPE_BOOL:return false
 for k in ["wood","stone","kit","market_received"]:
  if typeof(data[k])!=TYPE_INT:return false
 if not (data.wood_taken or data.stone_taken) or (data.crafted and not (data.wood_taken and data.stone_taken)) or (data.sold and not data.crafted):return false
 return data==fabrication_row(data.wood_taken,data.stone_taken,data.crafted,data.sold)
func fabrication_available(action:String)->bool:
 var f:=fabrication_snapshot()
 match action:
  "wood":return not f.wood_taken
  "stone":return not f.stone_taken
  "craft":return f.wood==1 and f.stone==1 and not f.crafted
  "sell":return f.kit==1 and not f.sold
 return false
func fabrication_position_valid(action:String,pos:Vector2)->bool:
 if not pos.is_finite() or not FAB_POINTS.has(action):return false
 if pos.distance_to(FAB_POINTS[action])>FAB_RADIUS:return false
 if action=="craft":return Rect2(-14.8,35.9,5.6,3.9).has_point(pos)
 if action=="sell":return Rect2(5.64,22.54,6.12,5.32).has_point(pos)
 return true
func fabrication_action(action:String,pos:Vector2,grounded:bool,visible_line:bool,confirmed:=false)->bool:
 if not grounded or not visible_line or not fabrication_available(action) or not fabrication_position_valid(action,pos) or (action=="sell" and not confirmed):return false
 var f:=fabrication_snapshot()
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,9)
 if not next.has("works"):next.works=empty_works()
 if not next.has("health"):next.health={"player":empty_health(),"sair":empty_health()}
 var message:String
 match action:
  "wood":f.wood_taken=true;message="Recogiste 1 recorte de madera para fabricar."
  "stone":f.stone_taken=true;message="Recogiste 1 fragmento de piedra para fabricar."
  "craft":f.crafted=true;message="Fabricaste 1 kit de materiales con 1 madera y 1 piedra."
  "sell":f.sold=true;next.credits+=FAB_SALE;message="Vendiste 1 kit de materiales al mercado · +8 Vélix."
 next.fabrication=fabrication_row(f.wood_taken,f.stone_taken,f.crafted,f.sold)
 next.revision+=1
 next.log.push_front({"text":message,"year":1})
 return validate_snapshot(next) and apply_change(next)

# One local, permanently available quest after the existing meteorite.
# The fixed safe survey point sits outside the deformed crater and no hazards repeat.
const IMPACT_QUEST_ID:="aurora_impact_survey_01"
const IMPACT_QUEST_POINT:=Vector2(15.0,-9.0)
const IMPACT_QUEST_RADIUS:=1.65
const IMPACT_QUEST_XP:=10
const T07_PATROL:=Rect2(-19.8,-15.8,6.6,7.6)
func impact_quest_row(stage:String)->Dictionary:
 return {"id":IMPACT_QUEST_ID,"stage":stage,"x":int(IMPACT_QUEST_POINT.x),"z":int(IMPACT_QUEST_POINT.y),"xp":IMPACT_QUEST_XP if stage=="recorded" else 0}
func impact_quest_snapshot()->Dictionary:
 return state.get("impact_quest",impact_quest_row("idle")).duplicate(true)
func impact_quest_valid(q:Variant)->bool:
 if typeof(q)!=TYPE_DICTIONARY or not _has_exact_keys(q,["id","stage","x","z","xp"]):return false
 if typeof(q.id)!=TYPE_STRING or typeof(q.stage)!=TYPE_STRING or q.stage not in ["accepted","recorded"]:return false
 for key in ["x","z","xp"]:
  if typeof(q[key])!=TYPE_INT:return false
 return q==impact_quest_row(q.stage)
func impact_quest_accept(worker:String,player_pos:Vector2,worker_pos:Vector2,both_grounded:bool,visible_line:bool,confirmed:bool)->bool:
 if worker!="t07" or not state.has("meteorite") or state.has("impact_quest") or not confirmed or not both_grounded or not visible_line:return false
 if not player_pos.is_finite() or not worker_pos.is_finite() or not T07_PATROL.has_point(worker_pos) or player_pos.distance_to(worker_pos)>1.9:return false
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,10)
 next.impact_quest=impact_quest_row("accepted")
 next.revision+=1
 next.log.push_front({"text":"Aceptaste la investigación Ecos del impacto de T-07.","year":1})
 return validate_snapshot(next) and apply_change(next)
func impact_quest_position_valid(pos:Vector2)->bool:
 return pos.is_finite() and pos.distance_to(IMPACT_QUEST_POINT)<=IMPACT_QUEST_RADIUS and pos.distance_to(METEORITE_CENTER)>4.0
func impact_quest_scan(id:String,pos:Vector2,grounded:bool,visible_line:bool)->bool:
 if id!=IMPACT_QUEST_ID or not state.has("meteorite") or impact_quest_snapshot().stage!="accepted" or not state.gear.has("scanner") or not grounded or not visible_line or not impact_quest_position_valid(pos):return false
 var next:=state.duplicate(true)
 next.impact_quest=impact_quest_row("recorded")
 next.xp+=IMPACT_QUEST_XP
 next.revision+=1
 next.log.push_front({"text":"Ecos del impacto · firma mineral local registrada · +10 XP.","year":1})
 return validate_snapshot(next) and apply_change(next)

# Schema 11 is opt-in only when the player explicitly submits a municipal work
# request through Ayuntamiento de Aurora. Reuses the exact finite civic ledger
# without duplicating credits, resources, XP, or allowing double activation.
const CITY_HALL_POINT:=Vector2(-3.8,12.2)
const CITY_HALL_RADIUS:=2.35
const CITY_HALL_OFFICER:="elena"
const CITY_HALL_WORK_ID:="civic_workshop_repair"
const CITY_HALL_OFFICER_BOUNDS:=Rect2(-4.8,10.6,2.0,3.8)
func city_hall_row(requested:bool)->Dictionary:
 if not requested:return {"work_id":"","requested_via":"","officer":""}
 return {"work_id":CITY_HALL_WORK_ID,"requested_via":"city_hall","officer":CITY_HALL_OFFICER}
func city_hall_snapshot()->Dictionary:
 return state.get("city_hall",city_hall_row(false)).duplicate(true)
func city_hall_valid(data:Variant)->bool:
 if typeof(data)!=TYPE_DICTIONARY or not _has_exact_keys(data,["work_id","requested_via","officer"]):return false
 return data==city_hall_row(true)
func city_hall_position_valid(pos:Vector2)->bool:
 return pos.is_finite() and pos.distance_to(CITY_HALL_POINT)<=CITY_HALL_RADIUS
func city_hall_request_civic_work(player_pos:Vector2,officer_pos:Vector2,grounded:bool,visible_line:bool,confirmed:bool)->bool:
 if not grounded or not visible_line or not confirmed or state.has("civic") or state.has("city_hall"):return false
 if not player_pos.is_finite() or not officer_pos.is_finite():return false
 if not (city_hall_position_valid(player_pos) or (player_pos.distance_to(officer_pos)<=2.0 and CITY_HALL_OFFICER_BOUNDS.has_point(officer_pos))):return false
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,11)
 if not next.has("works"):next.works=empty_works()
 if not next.has("health"):next.health={"player":empty_health(),"sair":empty_health()}
 next.civic=civic_row("requested")
 next.city_hall=city_hall_row(true)
 next.revision+=1
 next.log.push_front({"text":"Ayuntamiento: obra municipal del taller solicitada con Elena Solís.","year":1})
 return validate_snapshot(next) and apply_change(next)

# Schema 12 is opt-in only when the player confirms a real Vélix deposit or
# withdrawal at Banco de Aurora. Conserves wallet + bank total exactly; no
# loans, no interest, no real money, and sequence-guarded against duplicates.
const BANK_POINT:=Vector2(7.35,13.0)
const BANK_COUNTER_POINT:=Vector2(6.55,13.0)
const BANK_ACCESS_RADIUS:=2.45
const BANK_OFFICER:="mateo"
const BANK_OFFICER_BOUNDS:=Rect2(6.85,11.4,1.9,3.2)
# Access is on the west/customer side of the counter, through the west entrance.
const BANK_CUSTOMER_SIDE:=Rect2(4.05,11.75,2.66,2.5)
const BANK_MAX_TOTAL:=180+ECHO_REWARD+FAB_SALE
func bank_row(balance:int=0,deposits:int=0,withdrawals:int=0,seq:int=0)->Dictionary:
 return {"balance":balance,"deposits":deposits,"withdrawals":withdrawals,"seq":seq}
func bank_snapshot()->Dictionary:
 return state.get("bank",bank_row()).duplicate(true)
func bank_valid(data:Variant)->bool:
 if typeof(data)!=TYPE_DICTIONARY or not _has_exact_keys(data,["balance","deposits","withdrawals","seq"]):return false
 for key in ["balance","deposits","withdrawals","seq"]:
  if typeof(data[key])!=TYPE_INT:return false
 if data.balance<0 or data.balance>BANK_MAX_TOTAL or data.deposits<1 or data.deposits>2147483647 or data.withdrawals<0 or data.withdrawals>2147483647:return false
 if data.seq!=data.deposits+data.withdrawals or data.seq>2147483647:return false
 if data.withdrawals==0 and data.balance<data.deposits:return false
 return true
# Verify the existing human-readable bank receipts, not just counters. This
# is consistency validation, not authentication against arbitrary save editing.
func bank_history_valid(row:Dictionary,logs:Array)->bool:
 var bal:=0
 var deposits:=0
 var withdrawals:=0
 for i in range(logs.size()-1,-1,-1):
  var entry:Variant=logs[i]
  if not (entry is Dictionary) or not (entry.get("text") is String):return false
  var msg:String=entry.text
  var deposit:=msg.begins_with("Depositaste ")
  var withdraw:=msg.begins_with("Retiraste ")
  if not deposit and not withdraw:continue
  var prefix:="Depositaste " if deposit else "Retiraste "
  const suffix:=" Vélix del Banco de Aurora."
  var tail:=" Vélix en el Banco de Aurora." if deposit else suffix
  if not msg.ends_with(tail):return false
  var amount_text:=msg.substr(prefix.length(),msg.length()-prefix.length()-tail.length())
  if amount_text.length()<1 or amount_text.length()>str(BANK_MAX_TOTAL).length() or not amount_text.is_valid_int():return false
  var amount:=amount_text.to_int()
  if amount<1 or amount>BANK_MAX_TOTAL or amount_text!=str(amount):return false
  bal+=amount if deposit else -amount
  if bal<0 or bal>BANK_MAX_TOTAL:return false
  deposits+=int(deposit)
  withdrawals+=int(withdraw)
 return bal==row.balance and deposits==row.deposits and withdrawals==row.withdrawals
static func bank_position_valid(pos:Vector2)->bool:
 return pos.is_finite() and BANK_CUSTOMER_SIDE.has_point(pos) and pos.distance_to(BANK_COUNTER_POINT)<=BANK_ACCESS_RADIUS
func bank_transfer(kind:String,amount:int,expected_seq:int,player_pos:Vector2,officer_pos:Vector2,grounded:bool,visible_line:bool,confirmed:bool,expected_revision:int)->bool:
 if kind not in ["deposit","withdraw"] or amount<=0 or not grounded or not visible_line or not confirmed:return false
 if not player_pos.is_finite() or not officer_pos.is_finite():return false
 if not bank_position_valid(player_pos) or not BANK_OFFICER_BOUNDS.has_point(officer_pos):return false
 var current:Dictionary=bank_snapshot()
 if expected_seq!=current.seq or expected_revision!=state.revision or current.seq>=2147483647:return false
 if kind=="deposit" and amount>state.credits:return false
 if kind=="withdraw" and amount>current.balance:return false
 var next:=state.duplicate(true)
 next.schema_version=maxi(state.schema_version,12)
 if not next.has("works"):next.works=empty_works()
 if not next.has("health"):next.health={"player":empty_health(),"sair":empty_health()}
 var next_balance:int=current.balance+amount if kind=="deposit" else current.balance-amount
 next.credits=state.credits-amount if kind=="deposit" else state.credits+amount
 var next_deposits:int=current.deposits+(1 if kind=="deposit" else 0)
 var next_withdrawals:int=current.withdrawals+(1 if kind=="withdraw" else 0)
 next.bank=bank_row(next_balance,next_deposits,next_withdrawals,current.seq+1)
 next.revision+=1
 var msg:String=("Depositaste %d Vélix en el Banco de Aurora." if kind=="deposit" else "Retiraste %d Vélix del Banco de Aurora.") % amount
 next.log.push_front({"text":msg,"year":1})
 return validate_snapshot(next) and apply_change(next)

