extends Node3D
## One original fictional energy incursion, optional sandbox defense.
## No weapons, real-world operations, save changes or irreversible losses.
const Volunteer=preload("res://scripts/aurora_incursion_volunteer.gd")
const Recovery=preload("res://scripts/aurora_incursion_recovery.gd")
const RecoveryCoop=preload("res://scripts/aurora_recovery_coop.gd")
const RALLY:=Vector2(-12.8,47.0)
const RUNES:Array[Vector2]=[Vector2(-16.0,44.3),Vector2(-20.0,48.0)]
const ALLY_START:=Vector2(-16.5,50.8)
const ALLY_RUNE:=Vector2(-20.0,51.9)
const PROJECTION:=Vector2(-21.0,46.0)
# The civic volunteer tends a separate refuge beacon, not another required seal.
const SUPPORT_INVITE:=Vector2(-12.0,51.0)
const SUPPORT_START:=Vector2(-12.8,53.0)
const SUPPORT_BEACON:=Vector2(-15.2,52.8)
const SUPPORT_BONUS:=8.0
const HUD_RANGE:=13.0
const ALERT_DELAY:=8.0
const ALERT_WINDOW:=48.0
const DEFENSE_LIMIT:=24.0
const COOLDOWN:=12.0
const ACTION_RANGE:=1.7
const DISPLAY_RANGE:=18.0
var player:CharacterBody3D
var district:Node3D
var quality:Node
var phase:="idle"
var phase_elapsed:=0.0
var remaining:=0.0
var sealed:Array[bool]=[false,false]
var ally_ready:=false
var ally_travelled:=0.0
var completed:=0
var attempts:=0
var ignored:=0
var paused:=false
var objective_paused:=false
var driving:=false
var volunteer:CharacterBody3D
var support:CharacterBody3D
var recovery:Node3D
var recovery_coop:Node3D
var support_ready:=false
var support_recruited:=false
var support_travelled:=0.0
var support_invite_marker:Node3D
var support_beacon_marker:Node3D
var display_root:Node3D
var rally_marker:Node3D
var rune_markers:Array[Node3D]=[]
var ally_marker:Node3D
var projection:Node3D
var labels:Array[Label3D]=[]
var states:Array[StandardMaterial3D]=[]
var rotating:Node3D
var _last_label_text:=""

func setup(hero:CharacterBody3D,terrain:Node3D,quality_node:Node,cooperation_guard:=Callable())->void:
 name="LocalIncursion"
 player=hero;district=terrain;quality=quality_node
 recovery=Recovery.new();add_child(recovery);recovery.setup(player,district)
 recovery_coop=RecoveryCoop.new();add_child(recovery_coop);recovery_coop.setup(player,district,quality,cooperation_guard)
 display_root=Node3D.new();display_root.name="IncursionArt"
 add_child(display_root)
 rally_marker=make_marker("Rally",RALLY,Color("#ffb96b"),"ALERTA EXTRAPLANETARIA")
 for i in range(RUNES.size()):
  rune_markers.append(make_marker("Rune"+str(i+1),RUNES[i],Color("#73cafa"),"SELLO "+str(i+1)))
 ally_marker=make_marker("AllyRune",ALLY_RUNE,Color("#95dcb6"),"SELLO ALIADO")
 support_invite_marker=make_marker("SupportInvite",SUPPORT_INVITE,Color("#f4bc83"),"AYUDA OPCIONAL · LIOR")
 support_beacon_marker=make_marker("RefugeBeacon",SUPPORT_BEACON,Color("#f4bc83"),"BALIZA DE REFUGIO")
 projection=Node3D.new();projection.name="AstralProjection";display_root.add_child(projection)
 projection.position=feet(PROJECTION)+Vector3.UP*1.40
 var gem:=PrismMesh.new();gem.size=Vector3(.88,1.85,.95)
 var outer:=material(Color("#9170b8"),.5)
 piece(projection,gem,outer,Vector3.ZERO)
 rotating=Node3D.new();projection.add_child(rotating)
 for i in range(3):
  var frag:=PrismMesh.new();frag.size=Vector3(.26,.60,.40)
  var angle:=float(i)*TAU/3.0
  var n:=piece(rotating,frag,material(Color("#c78ceb"),.40),Vector3(cos(angle)*.95,.28,sin(angle)*.95))
  n.rotation.z=.32*(-1 if i==1 else 1)
 var title:=label(projection,"PROYECCIÓN DEL UMBRAL",Vector3.UP*1.36)
 title.modulate=Color("#eccafb")
 update_visuals()

func material(color:Color,energy:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=color
 m.emission_enabled=true;m.emission=color;m.emission_energy_multiplier=energy
 m.roughness=.82
 return m
func piece(parent:Node3D,mesh:PrimitiveMesh,mat:StandardMaterial3D,at:Vector3)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 n.position=at;parent.add_child(n);return n
func label(parent:Node3D,value:String,at:Vector3)->Label3D:
 var n:=Label3D.new()
 n.text=value;n.position=at;n.font_size=32;n.pixel_size=.0033;n.outline_size=6
 n.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 parent.add_child(n);return n
func make_marker(value:String,p:Vector2,color:Color,caption:String)->Node3D:
 var root:=Node3D.new();root.name=value;display_root.add_child(root);root.position=feet(p)
 var ring:=TorusMesh.new();ring.inner_radius=.42;ring.outer_radius=.62;ring.rings=10;ring.ring_segments=5
 var mat:=material(color,.35);states.append(mat)
 piece(root,ring,mat,Vector3.UP*.10)
 var gem:=PrismMesh.new();gem.size=Vector3(.30,.68,.32)
 piece(root,gem,mat,Vector3.UP*.53)
 labels.append(label(root,caption,Vector3.UP*1.14))
 return root
func feet(p:Vector2)->Vector3:return Vector3(p.x,district.ground_height(p.x,p.y)+.045,p.y)
func player_point()->Vector2:return Vector2(player.position.x,player.position.z)
func in_range(p:Vector2)->bool:
 if paused or driving or not player.is_on_floor() or player_point().distance_to(p)>ACTION_RANGE:return false
 var target:=feet(p)
 if absf(player.position.y-target.y)>.55:return false
 var ray:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.1,target+Vector3.UP*.62,1)
 ray.exclude=[player.get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func ready_action()->String:
 if phase=="alert" and in_range(RALLY):return "join"
 if phase!="active":
  if paused or driving:return ""
  var repair_action:String=recovery.ready_action()
  if not repair_action.is_empty():return repair_action
  return recovery_coop.ready_action()
 if paused or driving:return ""
 # A higher-priority task may hide the timer. Cancel is still available.
 if objective_paused:return "cancel" if in_range(RALLY) else ""
 for i in range(RUNES.size()):
  if not sealed[i] and in_range(RUNES[i]):return "seal"+str(i)
 if in_range(RALLY):return "cancel"
 if not support_recruited and in_range(SUPPORT_INVITE) and player_point().distance_to(SUPPORT_START)>1.05:return "recruit"
 return ""

func action_title(action:String)->String:
 return {"join":"Unirse a la defensa","seal0":"Sellar eco 1","seal1":"Sellar eco 2","cancel":"Abandonar defensa","recruit":"Convocar a Lior","recovery_collect":"Recoger repuestos","recovery_return":"Devolver repuestos","recovery_repair":"Restaurar baliza","recovery_calibrate":"Calibrar con Sena"}.get(action,"")
func interact()->String:
 var action:=ready_action()
 if action=="recovery_calibrate":return recovery_coop.interact()
 if action.begins_with("recovery_"):
  var result:String=recovery.interact(action)
  if action=="recovery_repair" and not result.is_empty() and recovery_coop.begin():
   return result+" · Sena irá a la consola."
  return result
 if action=="join":
  var helper:=Volunteer.new();add_child(helper)
  if not helper.setup(player,district,quality,ALLY_START,ALLY_RUNE):
   remove_child(helper);helper.free();return ""
  volunteer=helper
  phase="active";phase_elapsed=0.0;remaining=DEFENSE_LIMIT
  attempts+=1;sealed=[false,false];ally_ready=false;ally_travelled=0.0
  objective_paused=false;support_recruited=false;support_ready=false;support_travelled=0.0
  update_visuals()
  return "Izel: Yo ayudaré con el tercer sello. Sella los otros dos. Si quieres más tiempo, convoca a Lior al sur."
 if action=="recruit":
  var helper:=Volunteer.new();add_child(helper)
  if not helper.setup(player,district,quality,SUPPORT_START,SUPPORT_BEACON,true):
   remove_child(helper);helper.free();return ""
  support=helper;support_recruited=true
  update_visuals()
  return "Lior: Iré a la baliza. Al activarla, ganaremos 8 s para cerrar los sellos."
 if action=="cancel":
  finish("aborted");return "Defensa abandonada · Puedes seguir explorando."
 if action in ["seal0","seal1"]:
  var index:=int(action.right(1))
  sealed[index]=true
  update_visuals()
  if sealed[0] and sealed[1] and ally_ready:
   finish("success");return "¡Defensa completada! · Incursión contenida."
  return "Sello "+str(index+1)+" activo · "+("Espera a Izel." if sealed[0] and sealed[1] else "Busca el otro sello.")
 return ""

func finish(outcome:String)->void:
 if phase!="active" and phase!="alert":return
 phase=outcome;phase_elapsed=0.0;remaining=0.0
 if outcome=="success":completed+=1
 elif outcome=="ignored":ignored+=1
 if outcome in ["failed","ignored"]:
  var old_generation:int=recovery.damaged
  recovery.impact()
  if old_generation!=recovery.damaged:recovery_coop.clear_cycle()
 if is_instance_valid(volunteer):
  ally_travelled=volunteer.travelled
  remove_child(volunteer);volunteer.queue_free()
 volunteer=null
 if is_instance_valid(support):
  support_travelled=support.travelled
  remove_child(support);support.queue_free()
 support=null
 objective_paused=false
 update_visuals()

func hint()->String:
 if phase!="active":
  var co_op:String=recovery_coop.hint()
  if not co_op.is_empty():return co_op
  var restoration:String=recovery.hint()
  if not restoration.is_empty():return restoration
 if phase=="active" and player_point().distance_to(RALLY)>HUD_RANGE:return "Defensa en pausa · Regresa al Umbral %.0f m" % player_point().distance_to(RALLY)
 if player_point().distance_to(RALLY)>HUD_RANGE:return ""
 if phase=="alert":return "Incursión local · Defensa opcional %.0f m" % player_point().distance_to(RALLY)
 if phase=="active":
  var suffix:=" · Lior +8s" if support_ready else (" · Lior →" if is_instance_valid(support) else "")
  return "Defensa %d/2 · Izel %s · %ds%s" % [int(sealed[0])+int(sealed[1]),"lista" if ally_ready else "en ruta",ceili(remaining),suffix]
 if phase=="success":return "Incursión contenida · Defensas logradas: %d" % completed
 if phase=="failed":return "Defensa fallida · Próxima alerta en %d s" % ceili(maxf(0.0,COOLDOWN-phase_elapsed))
 if phase=="ignored":return "Alerta disipada · Sin misión obligatoria"
 if phase=="aborted":return "Defensa abandonada · Exploración libre"
 return ""

func step(dt:float,blocked:bool,vehicle:bool,other_activity:=false,priority_hidden:=false)->void:
 paused=blocked;driving=vehicle
 recovery.step(blocked or priority_hidden or other_activity or phase=="active",vehicle)
 recovery_coop.step(dt,blocked or priority_hidden or other_activity or phase=="active",vehicle)
 objective_paused=phase=="active" and (priority_hidden or player_point().distance_to(RALLY)>HUD_RANGE)
 if phase=="active" and (vehicle or other_activity):
  finish("aborted");return
 if blocked or objective_paused:
  if is_instance_valid(volunteer):volunteer.step(dt,true)
  if is_instance_valid(support):support.step(dt,true)
  if objective_paused:update_visuals()
  return
 if dt<=0.0 or dt>.1:return
 phase_elapsed+=dt
 if phase=="idle" and phase_elapsed>=ALERT_DELAY:
  phase="alert";remaining=ALERT_WINDOW;phase_elapsed=0.0
 elif phase=="alert":
  remaining=maxf(0.0,ALERT_WINDOW-phase_elapsed)
  if remaining<=0:finish("ignored")
 elif phase=="active":
  remaining=maxf(0.0,DEFENSE_LIMIT+ (SUPPORT_BONUS if support_ready else 0.0)-phase_elapsed)
  if is_instance_valid(volunteer):
   volunteer.step(dt,false)
   ally_travelled=volunteer.travelled
   ally_ready=volunteer.arrived()
  else:finish("failed")
  if phase=="active" and is_instance_valid(support):
   support.step(dt,false)
   support_travelled=support.travelled
   if not support_ready and support.arrived():
    support_ready=true
    remaining=maxf(0.0,DEFENSE_LIMIT+SUPPORT_BONUS-phase_elapsed)
  if phase=="active":
   if sealed[0] and sealed[1] and ally_ready:finish("success")
   elif remaining<=0.0:finish("failed")
 elif phase in ["success","failed","aborted","ignored"] and phase_elapsed>=COOLDOWN:
  phase="alert";phase_elapsed=0.0;remaining=ALERT_WINDOW
  sealed=[false,false];ally_ready=false;ally_travelled=0.0
  support_recruited=false;support_ready=false;support_travelled=0.0
 if display_root.visible and is_instance_valid(rotating):
  rotating.rotation.y=fmod(rotating.rotation.y+dt*.52,TAU)
  var seals:=int(sealed[0])+int(sealed[1])+int(ally_ready) if phase=="active" else 0
  var scale_target:=1.0-.15*float(seals)
  projection.scale=projection.scale.lerp(Vector3.ONE*scale_target,minf(1.0,dt*4.0))
 update_visuals()

func set_color(index:int,color:Color)->void:
 var m:=states[index]
 if m.albedo_color==color:return
 m.albedo_color=color;m.emission=color
func update_visuals()->void:
 var near:=player_point().distance_to(RALLY)<=DISPLAY_RANGE and not driving
 display_root.visible=near and phase in ["alert","active"]
 rally_marker.visible=phase in ["alert","active"]
 var words:="ALERTA EXTRAPLANETARIA" if phase=="alert" else "REGRESO · ABANDONAR"
 if _last_label_text!=words:
  labels[0].text=words;_last_label_text=words
 for i in range(rune_markers.size()):
  rune_markers[i].visible=phase=="active"
  set_color(i+1,Color("#83e2b5") if sealed[i] else Color("#73cafa"))
  var caption:="SELLO %d · ACTIVO" % (i+1) if sealed[i] else "SELLO "+str(i+1)
  if labels[i+1].text!=caption:labels[i+1].text=caption
 ally_marker.visible=phase=="active"
 set_color(3,Color("#83e2b5") if ally_ready else Color("#d4c78a"))
 var caption:="SELLO ALIADO · ACTIVO" if ally_ready else "SELLO DE IZEL"
 if labels[3].text!=caption:labels[3].text=caption
 support_invite_marker.visible=phase=="active" and not support_recruited
 support_beacon_marker.visible=phase=="active" and is_instance_valid(support)
 set_color(5,Color("#83e2b5") if support_ready else Color("#f4bc83"))
 var beacon_text:="BALIZA ACTIVA · +8 s" if support_ready else "BALIZA DE REFUGIO"
 if labels[5].text!=beacon_text:labels[5].text=beacon_text
 projection.visible=phase in ["alert","active"]
