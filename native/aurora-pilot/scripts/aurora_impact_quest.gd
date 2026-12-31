extends Node3D
## One authored survey with explicit contact, no automatic loot or repeated event.
const State=preload("res://scripts/synthetic_state.gd")
var ledger
var player:CharacterBody3D
var robot:CharacterBody3D
var district:Node3D
var meteorite:Node3D
var offer_armed:=false
var marker:Node3D
var notice:Label3D
var signal_mesh:MeshInstance3D
var signal_material:StandardMaterial3D
var stage:=""
func setup(state,actor:CharacterBody3D,t07:CharacterBody3D,ground:Node3D,impact:Node3D)->void:
 ledger=state;player=actor;robot=t07;district=ground;meteorite=impact
 name="ImpactSurvey"
 sync()
func pos()->Vector2:return Vector2(player.position.x,player.position.z)
func impact_ready()->bool:return meteorite.phase=="complete" and ledger.state.has("meteorite")
func ray_clear(target:Vector3,exclude_robot:bool)->bool:
 var ray:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3(0,1.25,0),target,1)
 ray.exclude=[player.get_rid()]
 if exclude_robot:ray.exclude.append(robot.get_rid())
 return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func robot_ready()->bool:
 return impact_ready() and robot.talk_ready() and player.is_on_floor() and robot.is_on_floor() and ray_clear(robot.global_position+Vector3(0,1.12,0),true)
func reset_offer()->void:offer_armed=false
func update_offer(modal:bool)->void:
 if offer_armed and (modal or not robot_ready() or ledger.impact_quest_snapshot().stage!="idle"):reset_offer()
 sync()
func can_dialogue()->bool:return impact_ready() and robot_ready()
func accept_offer()->String:
 if not can_dialogue():reset_offer();return ""
 var current:String=ledger.impact_quest_snapshot().stage
 if current=="recorded":return "T-07: Tu informe mineral ya está archivado. Gracias, explorador."
 if current=="accepted":return "T-07: El punto de inspección te espera. Usa el escáner." if ledger.state.gear.has("scanner") else "T-07: Compra el escáner en el mostrador del mercado."
 if not offer_armed:
  offer_armed=true
  return "T-07: Investiga la firma mineral del impacto en zona segura. ¿Aceptas?"
 reset_offer()
 if not ledger.impact_quest_accept("t07",pos(),robot.horizontal(),player.is_on_floor() and robot.is_on_floor(),ray_clear(robot.global_position+Vector3(0,1.12,0),true),true):return "No se guardó la misión. Intenta otra vez."
 sync()
 return "Misión aceptada · Ecos del impacto" if ledger.state.gear.has("scanner") else "Misión aceptada · Mercado: compra el escáner (115 Vélix)."
func scan_ready()->bool:
 return impact_ready() and stage=="accepted" and ledger.state.gear.has("scanner") and player.is_on_floor() and ledger.impact_quest_position_valid(pos()) and ray_clear(marker.global_position+Vector3(0,.77,0),false)
func scan()->String:
 if not scan_ready():return ""
 if not ledger.impact_quest_scan(State.IMPACT_QUEST_ID,pos(),player.is_on_floor(),ray_clear(marker.global_position+Vector3(0,.77,0),false)):return "No se guardó el informe. Intenta otra vez."
 sync()
 return "Firma mineral alterada por impacto · Registro municipal · +10 XP"
func hint()->String:
 if not impact_ready():return ""
 match stage:
  "idle":return "Ecos del impacto · T-07 %.0f m" % pos().distance_to(robot.horizontal())
  "accepted":
   if not ledger.state.gear.has("scanner"):return "Ecos · Mercado %.0f m · Escáner 115 Vélix" % pos().distance_to(Vector2(5.0,25.96))
   return "Ecos · Escanea el punto" if scan_ready() else "Ecos · Inspección %.0f m" % pos().distance_to(State.IMPACT_QUEST_POINT)
  "recorded":return "Ecos · Informe mineral registrado" if pos().distance_to(State.IMPACT_QUEST_POINT)<6.0 else ""
 return ""
func sync()->void:
 var new_stage:String=ledger.impact_quest_snapshot().stage
 if new_stage==stage:return
 stage=new_stage
 if not impact_ready() or stage=="idle":return
 if not is_instance_valid(marker):build_marker()
 var recorded:=stage=="recorded"
 signal_material.albedo_color=Color("#38bbaa") if recorded else Color("#e9a547")
 signal_material.emission=signal_material.albedo_color
 notice.text="REGISTRO MUNICIPAL · Firma mineral" if recorded else "ECOS DEL IMPACTO · Inspección"
func build_marker()->void:
 marker=Node3D.new();marker.name="SurveyMarker";add_child(marker)
 var p:=State.IMPACT_QUEST_POINT
 marker.position=Vector3(p.x,district.ground_height(p.x,p.y),p.y)
 var base_mat:=StandardMaterial3D.new();base_mat.albedo_color=Color("#526260");base_mat.roughness=.78
 signal_material=StandardMaterial3D.new();signal_material.roughness=.65
 signal_material.emission_enabled=true;signal_material.emission_energy_multiplier=.25
 var foot:=CylinderMesh.new();foot.top_radius=.18;foot.bottom_radius=.22;foot.height=.12;foot.radial_segments=8;foot.rings=0
 part(foot,base_mat,Vector3(0,.06,0))
 var stem:=CylinderMesh.new();stem.top_radius=.045;stem.bottom_radius=.06;stem.height=.56;stem.radial_segments=6;stem.rings=0
 part(stem,base_mat,Vector3(0,.40,0))
 var beacon:=CylinderMesh.new();beacon.top_radius=.14;beacon.bottom_radius=.20;beacon.height=.22;beacon.radial_segments=6;beacon.rings=0
 signal_mesh=part(beacon,signal_material,Vector3(0,.79,0))
 notice=Label3D.new();notice.font_size=27;notice.outline_size=5;notice.pixel_size=.0035;notice.billboard=BaseMaterial3D.BILLBOARD_ENABLED;notice.position=Vector3(0,1.18,0);marker.add_child(notice)
func part(mesh:PrimitiveMesh,material:Material,p:Vector3)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.position=p;n.material_override=material;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 marker.add_child(n);return n
