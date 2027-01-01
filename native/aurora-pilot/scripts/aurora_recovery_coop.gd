extends Node3D
## A physically completed, optional second phase of the existing restoration.
## No inventory changes, rewards, collisions on the pedestal or save writes.
const Technician=preload("res://scripts/aurora_recovery_technician.gd")
const START:=Vector2(-23.3,49.6)
const DESTINATION:=Vector2(-23.3,53.5)
const SERVICE_POINT:=Vector2(-22.25,53.0)
const ACTION_RANGE:=.95
const SHOW_RANGE:=15.0
var player:CharacterBody3D
var district:Node3D
var quality:Node
var technician:CharacterBody3D
var service_root:Node3D
var indicator:StandardMaterial3D
var title:Label3D
var phase:="idle"
var travelled:=0.0
var calibrated:=false
var calibrations:=0
var paused:=false
var driving:=false
var blocked_now:=Callable()

func setup(hero:CharacterBody3D,terrain:Node3D,quality_node:Node,guard:=Callable())->void:
 name="RecoveryCooperation"
 player=hero;district=terrain;quality=quality_node;blocked_now=guard

func feet(p:Vector2)->Vector3:return Vector3(p.x,district.ground_height(p.x,p.y)+.035,p.y)
func point()->Vector2:return Vector2(player.position.x,player.position.z)
func material(color:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=.84
 return m
func piece(mesh:PrimitiveMesh,mat:StandardMaterial3D,p:Vector3)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.position=p
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 service_root.add_child(n);return n
func box(size:Vector3,mat:StandardMaterial3D,p:Vector3)->void:
 var mesh:=BoxMesh.new();mesh.size=size;piece(mesh,mat,p)
func build()->void:
 if is_instance_valid(service_root):return
 service_root=Node3D.new();service_root.name="ServicePedestal";add_child(service_root)
 service_root.position=feet(SERVICE_POINT)
 var base:=material(Color("#4a5658"))
 var trim:=material(Color("#b99167"))
 var ring:=CylinderMesh.new();ring.top_radius=.22;ring.bottom_radius=.27;ring.height=.12;ring.radial_segments=10;ring.rings=1
 piece(ring,base,Vector3.UP*.045)
 box(Vector3(.22,.48,.22),base,Vector3.UP*.32)
 box(Vector3(.34,.09,.31),trim,Vector3.UP*.59)
 indicator=material(Color("#e2b075"));indicator.emission_enabled=true;indicator.emission=indicator.albedo_color;indicator.emission_energy_multiplier=.32
 var beacon:=PrismMesh.new();beacon.size=Vector3(.18,.24,.19)
 piece(beacon,indicator,Vector3.UP*.75)
 title=Label3D.new();title.text="CONSOLA · SIN CALIBRAR";title.position.y=1.1
 title.font_size=30;title.pixel_size=.003;title.outline_size=6;title.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 service_root.add_child(title)

func clear_cycle()->void:
 # Replacing a generation must never accumulate secondary actors or artifacts.
 if is_instance_valid(technician):
  remove_child(technician);technician.queue_free()
 technician=null
 calibrated=false;travelled=0.0;phase="idle"
 if is_instance_valid(service_root):service_root.visible=false
 if is_instance_valid(indicator):
  indicator.albedo_color=Color("#e2b075");indicator.emission=indicator.albedo_color
  title.text="CONSOLA · SIN CALIBRAR"

func begin()->bool:
 if phase!="idle" or is_instance_valid(technician):return false
 var npc:=Technician.new();add_child(npc)
 if not npc.setup(player,district,quality,START,DESTINATION):
  remove_child(npc);npc.queue_free();return false
 technician=npc
 build();phase="en_route";sync_visuals()
 return true

func ready_action()->String:
 if not is_inside_tree() or paused or driving or phase!="ready" or calibrated or not is_instance_valid(technician) or not technician.arrived():return ""
 if blocked_now.is_valid() and bool(blocked_now.call()):return ""
 if not player.is_on_floor() or point().distance_to(SERVICE_POINT)>ACTION_RANGE:return ""
 var foot:=feet(SERVICE_POINT)
 if absf(player.position.y-foot.y)>.55 or absf(player.position.y-technician.position.y)>.55:return ""
 # Both the console and the physically present technician must be visible
 # across world geometry, not merely within a horizontal distance.
 for destination in [foot+Vector3.UP*.62,technician.global_position+Vector3.UP*.95]:
  var q:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.1,destination,1)
  q.exclude=[player.get_rid(),technician.get_rid()]
  if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():return ""
 return "recovery_calibrate"

func interact()->String:
 if ready_action()!="recovery_calibrate":return ""
 phase="calibrated";calibrated=true;calibrations+=1
 technician.calibrated=true
 indicator.albedo_color=Color("#80e6bf");indicator.emission=indicator.albedo_color
 title.text="CONSOLA · SEÑAL ENLAZADA"
 return "Sena: Ajuste completado. Entre los dos recuperamos la señal de la pradera."

func hint()->String:
 if paused or driving or phase=="idle" or point().distance_to(SERVICE_POINT)>2.1:return ""
 if phase=="en_route":return "Sena en ruta · Deja paso a la técnica"
 if phase=="ready":return "Sena lista · Calibra la consola"
 if phase=="calibrated":return "Reconstrucción cooperativa · Señal enlazada"
 return ""

func step(dt:float,blocked:bool,vehicle:bool)->void:
 paused=blocked;driving=vehicle
 if is_instance_valid(technician) and dt>0.0 and dt<=.1:
  technician.step(dt,paused or driving)
  travelled=technician.travelled
  if not paused and not driving and not calibrated:
   phase="ready" if technician.arrived() else "en_route"
 sync_visuals()

func sync_visuals()->void:
 if is_instance_valid(service_root):service_root.visible=phase!="idle" and not driving and point().distance_to(SERVICE_POINT)<=SHOW_RANGE
