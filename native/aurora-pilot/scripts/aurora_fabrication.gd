extends Node3D
## Finite recycled materials: light props, existing bench/cashier, no new bodies.
const State=preload("res://scripts/synthetic_state.gd")
var store
var player:CharacterBody3D
var terrain:Node3D
var sites:Dictionary={}
var markers:Dictionary={}
var wood:Node3D
var stone:Node3D
var kit:Node3D
var delivered:Node3D
var quote_seconds:=0.0
var last_snapshot:Dictionary={}
func setup(state,actor:CharacterBody3D,district:Node3D,buildings:Node3D,market_floor:float)->void:
 store=state;player=actor;terrain=district
 name="FabricacionComunitaria"
 sites.wood=location("RecortesMadera",State.FAB_WOOD,terrain.ground_height(State.FAB_WOOD.x,State.FAB_WOOD.y))
 sites.stone=location("FragmentosPiedra",State.FAB_STONE,terrain.ground_height(State.FAB_STONE.x,State.FAB_STONE.y))
 sites.craft=location("BancoFabricacion",State.FAB_BENCH,buildings.floor_top("workshop")+1.23)
 sites.sell=location("ComercioSuministros",Vector2(State.FAB_MARKET.x,23.45),market_floor+1.14)
 var timber=mat(Color(.81,.65,.48),"wood_floor")
 var rock=mat(Color(.65,.65,.61),"concrete_pavement_02")
 var trim=mat(Color(.25,.58,.52),"")
 wood=Node3D.new();sites.wood.add_child(wood)
 for i in range(2):
  var p=box(wood,Vector3((i-.5)*.38,.12,0),Vector3(.30,.22,.70),timber)
  p.rotation.y= -.18 if i==0 else .16
 stone=Node3D.new();sites.stone.add_child(stone)
 for i in range(2):
  var p=box(stone,Vector3((i-.5)*.35,.10,0),Vector3(.30,.20,.38),rock)
  p.rotation.y= -.28 if i==0 else .32
 kit=Node3D.new();sites.craft.add_child(kit);kit.position.y=-.055
 crate(kit,timber,trim)
 delivered=Node3D.new();sites.sell.add_child(delivered);delivered.position=Vector3(.45,-.085,-.22)
 crate(delivered,timber,trim)
 markers.wood=label(sites.wood,"RECORTES · 1 madera",.84)
 markers.stone=label(sites.stone,"FRAGMENTOS · 1 piedra",.84)
 markers.craft=label(sites.craft,"BANCO DE FABRICACIÓN",.48)
 markers.sell=label(sites.sell,"MERCADO · Suministros",.55)
 sync()
func location(id:String,pos:Vector2,y:float)->Node3D:
 var n:=Node3D.new();n.name=id;add_child(n);n.position=Vector3(pos.x,y,pos.y);return n
func mat(color:Color,stem:String)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=.85
 if not stem.is_empty():
  m.albedo_texture=load("res://assets/scans/"+stem+"-color.jpg")
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m
func box(parent:Node3D,pos:Vector3,size:Vector3,material:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=size;n.mesh=b;n.material_override=material
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 n.position=pos;parent.add_child(n);return n
func crate(parent:Node3D,timber:Material,trim:Material)->void:
 box(parent,Vector3(0,.13,0),Vector3(.46,.25,.32),timber)
 for x in [-.14,.14]:box(parent,Vector3(x,.145,0),Vector3(.045,.28,.34),trim)
func label(parent:Node3D,title:String,y:float)->Label3D:
 var n:=Label3D.new();n.text=title;n.position=Vector3(0,y,0);n.billboard=BaseMaterial3D.BILLBOARD_ENABLED;n.font_size=30;n.outline_size=5;n.pixel_size=.0035;parent.add_child(n);return n
func sync()->void:
 var f:Dictionary=store.fabrication_snapshot()
 if f==last_snapshot:return
 last_snapshot=f
 wood.visible=not f.wood_taken;markers.wood.visible=wood.visible
 stone.visible=not f.stone_taken;markers.stone.visible=stone.visible
 kit.visible=f.crafted and not f.sold
 delivered.visible=f.sold
 markers.craft.text="KIT FABRICADO · Llévalo al mercado" if f.crafted and not f.sold else ("BANCO · Trabajo concluido" if f.sold else "BANCO · 1 madera + 1 piedra")
 markers.sell.visible=f.crafted
 markers.sell.text="MERCADO · 1 kit recibido" if f.sold else "MERCADO · Compra 1 kit"
func pos()->Vector2:return Vector2(player.position.x,player.position.z)
func line_clear(action:String)->bool:
 if not sites.has(action):return false
 var target:Vector3=sites[action].global_position+Vector3(0,.40 if action in ["wood","stone"] else .05,0)
 var ray:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3(0,1.25,0),target,1)
 ray.exclude=[player.get_rid()]
 return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func ready_action()->String:
 if not player.is_on_floor():return ""
 for a in ["wood","stone","craft","sell"]:
  if store.fabrication_available(a) and store.fabrication_position_valid(a,pos()) and line_clear(a):return a
 return ""
func reset_quote()->void:quote_seconds=0.0
func update_quote(dt:float,modal:bool)->void:
 if quote_seconds>0.0:
  quote_seconds=maxf(0.0,quote_seconds-dt)
  if modal or ready_action()!="sell":reset_quote()
func action_title(a:String)->String:
 return {"wood":"Recoger recortes","stone":"Recoger fragmentos","craft":"Fabricar kit","sell":"Confirmar +8 Vélix" if quote_seconds>0.0 else "Vender kit"}[a]
func interact(a:String)->String:
 if a!=ready_action():reset_quote();return ""
 if a=="sell" and quote_seconds<=0.0:
  quote_seconds=8.0
  return "Mercado: 1 kit por 8 Vélix. Confirma la venta."
 var consent:=a=="sell" and quote_seconds>0.0
 reset_quote()
 if not store.fabrication_action(a,pos(),player.is_on_floor(),line_clear(a),consent):return "No se guardó. Intenta de nuevo."
 sync()
 return {"wood":"Recorte guardado · 1 madera de fabricación","stone":"Fragmento guardado · 1 piedra de fabricación","craft":"Kit terminado · Véndelo en el mercado","sell":"Kit entregado al mercado · +8 Vélix"}[a]
func hint()->String:
 var f:Dictionary=store.fabrication_snapshot()
 if f.sold:return ""
 if not f.wood_taken:return "Fabricación · Recortes %.0f m" % pos().distance_to(State.FAB_WOOD)
 if not f.stone_taken:return "Fabricación · Fragmentos %.0f m" % pos().distance_to(State.FAB_STONE)
 if not f.crafted:return "Fabricación · Banco del taller %.0f m" % pos().distance_to(State.FAB_BENCH)
 return "Kit listo · Mercado %.0f m" % pos().distance_to(State.FAB_MARKET)
