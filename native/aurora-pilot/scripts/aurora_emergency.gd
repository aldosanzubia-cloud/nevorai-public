extends CharacterBody3D
## Fictional local dispatch, no network or persistent ledger. Heal callable belongs to state layer.
const HOME:=Vector2(4.0,37.4)
const TURN:=Vector2(2.7,37.4)
const CLINIC:=Vector2(2.7,31.5)
const SOUTH:=Vector2(0.0,41.0)
const SOUTH_TURN:=Vector2(2.7,41.0)
const CALL_RANGE:=2.0
const AID_RANGE:=1.85
const SPEED:=1.8
var player:CharacterBody3D
var ground:Node3D
var health_can_aid:=Callable()
var health_aid:=Callable()
var phase:="idle"
var site:=-1
var route:Array[Vector2]=[]
var route_index:=0
var reached:=0
var dispatch_count:=0
var completed_count:=0
var traveled:=0.0
var last_message:=""
var visual:Node3D
var left_leg:Node3D
var right_leg:Node3D
var label:Label3D
var gait:=0.0
var art_loaded:=false
var medicalwear_loaded:=false
var close_head_art
var close_head_loaded:=false
var close_head_active:=false
var animation:AnimationPlayer
var rig_meshes:Array[MeshInstance3D]=[]
var near_meshes:Array[ArrayMesh]=[]
var mid_meshes:Array[ArrayMesh]=[]
var mid_triangles:=0
var selected_triangles:=0
var mid_active:=false
var mid_valid:=false
var animation_quality:Node
var far_idle:=false
var idle_pending:=0.0
var idle_settle:=0.0
var last_animation_mode:=2
const FAR_IDLE_INTERVAL:=1.0/15.0
const IDLE_SETTLE:=.25
var model_triangles:=0
var model_surfaces:=0
var marker_triangles:=0
var marker_surfaces:=0
var markers:Array[Node3D]=[]
var marker_labels:Array[Label3D]=[]
var blocked_time:=0.0
var waiting_time:=0.0
var emergency_enabled:=true
var ambulance:Node3D
func setup(avatar:CharacterBody3D,expansion:Node3D,can_aid:Callable=Callable(),aid:Callable=Callable())->void:
 player=avatar
 ground=expansion
 health_can_aid=can_aid
 health_aid=aid
 position=Vector3(HOME.x,ground.ground_height(HOME.x,HOME.y)+.06,HOME.y)
 name="ParamedicNara"
func _ready()->void:
 collision_layer=4;collision_mask=3;floor_snap_length=.28
 var c:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new()
 capsule.radius=.25;capsule.height=1.68;c.shape=capsule;c.position.y=.84;add_child(c)
 visual=Node3D.new();add_child(visual)
 build_model()
 label=Label3D.new();label.position.y=2.04;label.font_size=30;label.pixel_size=.0036;label.outline_size=6
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.visible=false;add_child(label)
 update_label()
 # Markers live in the static world, never under moving body.
 for i in range(2):
  var point:=point_for(i)
  var n:=Node3D.new();n.name="MedicalRendezvous%d" % i
  get_parent().add_child.call_deferred(n)
  n.position=Vector3(point.x,ground.ground_height(point.x,point.y)+.012,point.y)
  var mesh:=CylinderMesh.new();mesh.top_radius=.72;mesh.bottom_radius=.72;mesh.height=.02;mesh.radial_segments=12;mesh.rings=0
  piece(mesh,material(Color("#b6dcd7"),.12),Vector3.ZERO,n,true)
  cube(Vector3(.09,.023,.80),material(Color("#18675b"),.05),Vector3(0,.012,0),n,true)
  cube(Vector3(.80,.023,.09),material(Color("#18675b"),.05),Vector3(0,.013,0),n,true)
  var l:=Label3D.new();l.text="PUNTO MÉDICO · "+site_name(i);l.position.y=1.22;l.font_size=28;l.pixel_size=.0033;l.outline_size=6
  l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
  l.visible=false;n.add_child(l)
  markers.append(n);marker_labels.append(l)
func material(c:Color,metal:=0.0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=.72;return m
func piece(mesh:PrimitiveMesh,mat:StandardMaterial3D,at:Vector3,host:Node3D,marker:=false)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.position=at;host.add_child(n)
 for i in range(mesh.get_surface_count()):
  var a:=mesh.surface_get_arrays(i)
  var count:int=a[Mesh.ARRAY_INDEX].size()/3 if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size()/3
  if marker:marker_triangles+=count;marker_surfaces+=1
  else:model_triangles+=count;model_surfaces+=1
 return n
func cube(size_:Vector3,mat:StandardMaterial3D,at:Vector3,host:Node3D,marker:=false)->MeshInstance3D:
 var m:=BoxMesh.new();m.size=size_;return piece(m,mat,at,host,marker)
func tube(top:float,bottom:float,h:float,mat:StandardMaterial3D,at:Vector3,host:Node3D)->MeshInstance3D:
 var m:=CylinderMesh.new();m.top_radius=top;m.bottom_radius=bottom;m.radial_segments=8;m.rings=0;m.height=h;return piece(m,mat,at,host)
func build_model()->void:
 var packed=load("res://assets/nara-medic.glb")
 if packed is PackedScene:
  var rig=packed.instantiate()
  visual.add_child(rig)
  rig.scale=Vector3.ONE*.96
  animation=find_anim(rig)
  art_loaded=animation!=null and animation.has_animation("Idle") and animation.has_animation("Walk")
  if art_loaded:
   medicalwear_loaded=preload("res://scripts/aurora_nara_medicalwear.gd").apply(rig)
   for clip in ["Idle","Walk"]:animation.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
   animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
   animation.play("Idle")
   for mesh in rig.find_children("*","MeshInstance3D",true,false):
    if mesh.mesh==null:continue
    rig_meshes.append(mesh)
    for i in range(mesh.mesh.get_surface_count()):
     var a:Array=mesh.mesh.surface_get_arrays(i)
     model_triangles+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty() else a[Mesh.ARRAY_VERTEX].size())/3
     model_surfaces+=1
   selected_triangles=model_triangles
   prepare_mid()
   if medicalwear_loaded and mid_valid:
    close_head_art=preload("res://scripts/aurora_nara_close_head.gd").new()
    close_head_loaded=close_head_art.setup(rig.find_child("Original_V138_head",true,false) as MeshInstance3D)
   return
  visual.remove_child(rig)
  rig.free();animation=null
 build_fallback_model()
func find_anim(n:Node)->AnimationPlayer:
 if n is AnimationPlayer:return n
 for child in n.get_children():
  var a=find_anim(child)
  if a:return a
 return null
func prepare_mid()->void:
 # Godot 4.8 imported ArrayMesh stores generated index LODs in its serialized
 # surface data. Decode only a validated smaller first-half index list, keep
 # the exact skinned vertex streams and material references on the same node.
 # Fail open if the pinned importer changes format or lacks a usable list.
 for instance in rig_meshes:
  if not instance.mesh is ArrayMesh:return
  var original:=instance.mesh as ArrayMesh
  var data=original.get("_surfaces")
  if not data is Array or data.size()!=original.get_surface_count():return
  var mid:=ArrayMesh.new()
  for i in range(original.get_surface_count()):
   var a:Array=original.surface_get_arrays(i)
   var count:int=a[Mesh.ARRAY_VERTEX].size()
   var index_count:int=a[Mesh.ARRAY_INDEX].size()
   var lods=data[i].get("lods",[])
   if not lods is Array or lods.size()<2:return
   var unit:=2 if count<=65536 else 4
   var raw=lods[1]
   if not raw is PackedByteArray or raw.size()%(3*unit)!=0:return
   var n:int=raw.size()/unit
   if n<=0 or n>=index_count or n>index_count*.65:return
   var reduced:=PackedInt32Array()
   reduced.resize(n)
   for j in range(n):
    var k:int=raw.decode_u16(j*unit) if unit==2 else raw.decode_u32(j*unit)
    if k<0 or k>=count:return
    reduced[j]=k
   a[Mesh.ARRAY_INDEX]=reduced
   var flags:int=original.surface_get_format(i)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
   mid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},flags)
   mid.surface_set_material(i,original.surface_get_material(i))
   mid_triangles+=n/3
  mid.custom_aabb=original.get_aabb()
  near_meshes.append(original);mid_meshes.append(mid)
 mid_valid=near_meshes.size()==rig_meshes.size() and mid_meshes.size()==rig_meshes.size() and mid_triangles<model_triangles*.65
func select_mid(use_mid:bool)->void:
 use_mid=use_mid and mid_valid
 if use_mid==mid_active:return
 mid_active=use_mid
 for i in range(rig_meshes.size()):
  rig_meshes[i].mesh=mid_meshes[i] if mid_active else near_meshes[i]
 selected_triangles=mid_triangles if mid_active else model_triangles
func build_fallback_model()->void:
 # Original Nara design: sea-green uniform, white helmet and emergency field pack.
 var cloth:=material(Color("#17645b"));var dark:=material(Color("#243842"));var shell:=material(Color("#bbd4d0"));var accent:=material(Color("#f4c66e"))
 tube(.19,.23,.55,cloth,Vector3(0,1.02,0),visual)
 cube(Vector3(.31,.28,.18),shell,Vector3(0,1.04,.22),visual)
 cube(Vector3(.15,.16,.025),accent,Vector3(0,1.08,-.215),visual)
 cube(Vector3(.035,.11,.018),dark,Vector3(0,1.08,-.233),visual)
 cube(Vector3(.11,.035,.018),dark,Vector3(0,1.08,-.233),visual)
 tube(.11,.12,.13,dark,Vector3(0,1.36,0),visual)
 tube(.12,.18,.27,shell,Vector3(0,1.54,0),visual)
 cube(Vector3(.27,.092,.035),dark,Vector3(0,1.52,-.167),visual)
 for side in [-1,1]:
  var joint:=Node3D.new();joint.position=Vector3(side*.13,.70,0);visual.add_child(joint)
  if side==-1:left_leg=joint
  else:right_leg=joint
  tube(.075,.086,.50,dark,Vector3(0,-.25,0),joint)
  cube(Vector3(.17,.11,.25),shell,Vector3(0,-.59,-.045),joint)
  tube(.058,.073,.43,cloth,Vector3(side*.284,1.0,0),visual)
  cube(Vector3(.12,.13,.12),shell,Vector3(side*.284,.72,0),visual)
func point_for(i:int)->Vector2:return CLINIC if i==0 else SOUTH
func site_name(i:int)->String:return "Clínica" if i==0 else "Paseo Sur"
func horizontal()->Vector2:return Vector2(position.x,position.z)
func player_pos()->Vector2:return Vector2(player.position.x,player.position.z)
func player_distance()->float:return horizontal().distance_to(player_pos()) if is_instance_valid(player) else INF
func nearest_site()->int:return 0 if player_pos().distance_to(CLINIC)<=player_pos().distance_to(SOUTH) else 1
func rendezvous_ready()->bool:
 return phase=="waiting" and is_instance_valid(player) and player_distance()<=AID_RANGE and absf(position.y-player.position.y)<.55 and player.is_on_floor() and is_on_floor() and player_pos().distance_to(point_for(site))<=CALL_RANGE+.35
func aid_ready()->bool:
 return rendezvous_ready() and health_can_aid.is_valid() and bool(health_can_aid.call(self))
func responder_status_text()->String:
 if not is_instance_valid(player):return "Servicio médico no disponible."
 if phase=="idle":
  var i:=nearest_site()
  return "Médicos · punto %s a %.0f m" % [site_name(i),player_pos().distance_to(point_for(i))]
 if phase=="waiting":return "Nara en %s · %s" % [site_name(site),"Aceptar auxilio" if aid_ready() else ("No hay atención disponible" if rendezvous_ready() else "Acércate al punto médico")]
 if phase=="returning":return "Nara regresa a la clínica."
 return "Nara en camino · %.0f m al punto %s" % [horizontal().distance_to(point_for(site)),site_name(site)]
func status_text()->String:
 var status:=responder_status_text()
 if is_instance_valid(ambulance) and (phase!="idle" or ambulance.phase!="idle"):status+=" · "+ambulance.status_text()
 return status
func dispatch()->String:
 if phase!="idle":return "Ya hay un servicio activo. "+status_text()
 if not emergency_enabled:return "Servicio médico no disponible."
 var i:=nearest_site()
 var dist:=player_pos().distance_to(point_for(i))
 if dist>CALL_RANGE or not player.is_on_floor():return "Acércate a Punto médico · %s (%.0f m) para llamar." % [site_name(i),dist]
 site=i;route.assign([TURN,CLINIC] if i==0 else [TURN,SOUTH_TURN,SOUTH])
 route_index=0;phase="responding";blocked_time=0.0;waiting_time=0.0;dispatch_count+=1
 update_label()
 return "Llamada ficticia recibida: Nara va al punto "+site_name(site)+". Apoyo de ambulancia solicitado." if is_instance_valid(ambulance) and ambulance.enabled else "Llamada ficticia recibida: Nara va al punto "+site_name(site)+"."
func start_return()->void:
 # Every outward segment is an axis-aligned known corridor. Reverse reached
 # waypoints from current segment, even when cancelled before arrival.
 var back:Array[Vector2]=[]
 if phase=="waiting":route_index=route.size()-1
 for i in range(route_index-1,-1,-1):back.append(route[i])
 back.append(HOME)
 route=back;route_index=0;phase="returning";blocked_time=0.0;update_label()
func cancel()->String:
 if phase not in ["responding","waiting"]:return "No hay llamada médica pendiente."
 start_return()
 return "Servicio cancelado. Nara regresa a la clínica."
func accept_aid()->String:
 if not rendezvous_ready():return "Acércate a Nara en el punto médico."
 if not aid_ready():return "No hay atención médica necesaria o disponible."
 # Call ledger only once for a successful dispatch; no local credits/reward.
 if not health_aid.is_valid() or not bool(health_aid.call(self)):return "No se pudo confirmar la atención médica."
 completed_count+=1
 start_return()
 return "Nara: Atención completada. Cuídate."
func update_label()->void:
 if is_instance_valid(label):label.text="Nara · Paramédica\n"+({"idle":"En clínica","responding":"En camino","waiting":"Atención","returning":"De regreso"}.get(phase,""))
func _physics_process(dt:float)->void:
 if not is_instance_valid(player):return
 var before:=horizontal()
 var wish:=Vector2.ZERO
 if phase=="waiting":
  waiting_time+=dt
  if waiting_time>=60.0:start_return()
 if phase in ["responding","returning"] and route_index<route.size():
  var goal:=route[route_index]
  var delta:=goal-before
  var final_out:=phase=="responding" and route_index==route.size()-1
  # Stop near player only at intended destination, not when passing en route.
  var near_player_at_site:=final_out and before.distance_to(point_for(site))<1.6 and player_distance()<1.65 and player_pos().distance_to(point_for(site))<=CALL_RANGE
  if delta.length()<.14 or near_player_at_site:
   route_index+=1;reached+=1;blocked_time=0.0
   if route_index>=route.size():
    phase="waiting" if phase=="responding" else "idle"
    if phase=="idle":site=-1
    update_label()
  elif not delta.is_zero_approx():
   var dir:=delta.normalized()
   var step:=before+dir*.60
   if step.distance_to(player_pos())>.63: wish=dir*minf(SPEED,delta.length()/maxf(.001,dt))
   # If blocked by player on route, wait rather than teleport through scene.
 velocity.x=move_toward(velocity.x,wish.x,9*dt);velocity.z=move_toward(velocity.z,wish.y,9*dt)
 if not is_on_floor():velocity.y-=9.8*dt
 move_and_slide()
 var moved:=horizontal()-before
 traveled+=moved.length()
 if phase=="responding":
  blocked_time=blocked_time+dt if moved.length()<.001 else 0.0
  if blocked_time>12.0:start_return()
 if moved.length()>.001:visual.rotation.y=lerp_angle(visual.rotation.y,atan2(-moved.x,-moved.y),minf(1,dt*10))
 if art_loaded:
  var actual_speed:=moved.length()/maxf(dt,.001)
  var clip:="Walk" if actual_speed>.12 else "Idle"
  if animation.current_animation!=clip:
   flush_idle()
   far_idle=false;idle_settle=0.0
   animation.play(clip,.18)
  animation.speed_scale=clampf(actual_speed/1.65,.55,1.7) if clip=="Walk" else 1.0
 else:
  gait+=moved.length()*7.0
  var amp:=.39 if velocity.length()>.2 and moved.length()>.002 else 0.0
  left_leg.rotation.x=lerpf(left_leg.rotation.x,sin(gait)*amp,minf(1,dt*10))
  right_leg.rotation.x=lerpf(right_leg.rotation.x,-sin(gait)*amp,minf(1,dt*10))
 label.visible=player_distance()<9.0
 for i in range(marker_labels.size()):
  marker_labels[i].visible=player_pos().distance_to(point_for(i))<9.0


func flush_idle()->void:
 if idle_pending>0.0:
  animation.advance(idle_pending)
  idle_pending=0.0

func _process(dt:float)->void:
 if not art_loaded or not is_instance_valid(animation):return
 var camera:=get_viewport().get_camera_3d()
 var moden:int=2
 if is_instance_valid(animation_quality):moden=animation_quality.current_mode
 if moden!=last_animation_mode:far_idle=false;select_mid(false);last_animation_mode=moden
 var distances_available:=is_instance_valid(player) and is_instance_valid(camera)
 var d2:=0.0
 if distances_available:d2=minf(global_position.distance_squared_to(player.global_position),global_position.distance_squared_to(camera.global_position))
 # Explicit selected base mesh reduces index workload at distance. Alto and
 # either close observer retain the existing base geometry. Hysteresis
 # prevents changes when moving along the boundary.
 var use_mid:=false
 if distances_available and moden in [0,1] and mid_valid:
  var enter_m:=11.0 if moden==0 else 16.0
  var exit_m:=9.0 if moden==0 else 13.0
  use_mid=d2>exit_m*exit_m if mid_active else d2>=enter_m*enter_m
 select_mid(use_mid)
 # Separate Alto-only close head, conservative actual camera and player
 # distance thresholds; previous base/mid policy and animation untouched.
 if close_head_loaded:
  var pd:=global_position.distance_to(player.global_position) if distances_available else INF
  var cd:=global_position.distance_to(camera.global_position) if distances_available else INF
  close_head_active=close_head_art.update(moden,distances_available and is_instance_valid(animation_quality),pd,cd,mid_active)
  selected_triangles=mid_triangles if mid_active else model_triangles+(close_head_art.EXTRA_TRIANGLES if close_head_active else 0)
 var can_reduce:=distances_available and moden in [0,1] and animation.current_animation=="Idle"
 if can_reduce:
  idle_settle+=dt
  var enter_m:=12.0 if moden==0 else 15.0
  var exit_m:=10.0 if moden==0 else 12.0
  far_idle=idle_settle>=IDLE_SETTLE and (d2>exit_m*exit_m if far_idle else d2>=enter_m*enter_m)
 else:
  far_idle=false;idle_settle=0.0
 idle_pending+=dt
 if not far_idle or idle_pending>=FAR_IDLE_INTERVAL-1e-7:flush_idle()
