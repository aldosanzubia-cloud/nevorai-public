extends CharacterBody3D
const ID:="0-0:street:0"
const HOME:=Vector2(4.0,21.3)
const BUY_AT:=Vector2(4.15,24.68)
const SPEED:=1.45
var store
var player:CharacterBody3D
var visual:Node3D
var animation:AnimationPlayer
var nameplate:Label3D
var phase:="going"
var dwell:=0.0
var detour_x:=INF
var art_loaded:=false
var waiting_shortage:=false
# Render-only cadence. Physics, AI, economy, collisions and audio remain at
# their original tick rates. The hero and any moving NPC retain full cadence.
var animation_quality:Node
var far_idle:=false
var idle_pending:=0.0
var idle_settle:=0.0
var last_animation_mode:=2
const FAR_IDLE_INTERVAL:=1.0/15.0
const IDLE_SETTLE:=.25
func configure(state,explorer:CharacterBody3D)->void:
 store=state
 player=explorer
func _ready()->void:
 name="SairVey"
 collision_layer=4
 collision_mask=3
 floor_snap_length=.18
 position=Vector3(HOME.x,.16,HOME.y)
 # Restoring a validated local checkpoint: a completed purchase is never replayed.
 var loaded_goal:String=store.resident_snapshot().goal if store!=null else "market"
 if loaded_goal=="return":
  position=Vector3(BUY_AT.x,.16,BUY_AT.y)
  phase="returning"
 elif loaded_goal=="rest":phase="rest"
 var c:=CollisionShape3D.new()
 var s:=CapsuleShape3D.new()
 s.radius=.21;s.height=1.65;c.shape=s;c.position.y=.825
 add_child(c)
 visual=Node3D.new();add_child(visual)
 var packed=load("res://assets/sair-vey.glb")
 if packed is PackedScene:
  var rig=packed.instantiate()
  visual.add_child(rig);rig.scale=Vector3.ONE*.95
  animation=find_anim(rig)
  art_loaded=animation!=null and animation.has_animation("Idle") and animation.has_animation("Walk")
  if art_loaded:
   animation.get_animation("Walk").loop_mode=Animation.LOOP_LINEAR
   animation.get_animation("Idle").loop_mode=Animation.LOOP_LINEAR
   animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
   animation.play("Idle")
  else:
   rig.queue_free();animation=null
 if not art_loaded:
  var m:=MeshInstance3D.new();var b:=CapsuleMesh.new();b.height=1.50;b.radius=.22;m.mesh=b;m.position.y=.75;var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.19,.41,.27);m.material_override=mat;visual.add_child(m)
 nameplate=Label3D.new();nameplate.text="Sair Vey · Recolector forestal";nameplate.position.y=1.95;nameplate.billboard=BaseMaterial3D.BILLBOARD_ENABLED;nameplate.font_size=30;nameplate.outline_size=8;nameplate.pixel_size=.0035
 add_child(nameplate)
func find_anim(n:Node)->AnimationPlayer:
 if n is AnimationPlayer:return n
 for child in n.get_children():
  var a=find_anim(child)
  if a:return a
 return null
func horizontal()->Vector2:return Vector2(position.x,position.z)
func talk_ready()->bool:
 return is_instance_valid(player) and horizontal().distance_to(Vector2(player.position.x,player.position.z))<=1.75 and abs(position.y-player.position.y)<.5
func dialogue()->String:
 if not talk_ready() or not store.resident_greet(ID,true):return ""
 var r:Dictionary=store.resident_snapshot()
 if r.market_receipt==null:
  if waiting_shortage:return "Sair Vey: Por ahora no hay provisiones disponibles. Voy a esperar."
  return "Sair Vey: Voy por provisiones para descansar después del trabajo."
 if r.goal=="return":return "Sair Vey: Compré %d provisiones con mis propios fondos; ahora regreso." % r.market_receipt.provisions
 return "Sair Vey: Ya regresé con %d provisiones. Nos vemos en el barrio." % r.market_receipt.provisions
func _physics_process(dt:float)->void:
 if store==null or not is_instance_valid(player):return
 var before:=horizontal()
 var goal:=BUY_AT if phase in ["going","waiting"] else HOME
 var to_goal:=goal-before
 var wish:=Vector2.ZERO
 if phase=="going" or phase=="returning":
  if to_goal.length()>.09:
   var p:=Vector2(player.position.x,player.position.z)
   var step:=before+to_goal.normalized()*.48
   if is_finite(detour_x) and abs(p.y-before.y)>.75:detour_x=INF
   if step.distance_to(p)<.62 and not is_finite(detour_x):
    detour_x=3.3 if p.x>=before.x else 4.75
   var dir:=Vector2(detour_x,before.y+clampf(to_goal.y,-.7,.7))-before if is_finite(detour_x) else to_goal
   if is_finite(detour_x) and abs(before.x-detour_x)<.09 and step.distance_to(p)>.75:detour_x=INF
   if dir.length()>.01 and (before+dir.normalized()*.42).distance_to(p)>.47:
    wish=dir.normalized()*minf(SPEED*(.82 if store.health_condition("sair")=="fatigued" else 1.0),dir.length()/maxf(dt,.001))
  else:
   detour_x=INF
   if phase=="going":phase="waiting";dwell=0
 if phase=="waiting":
  if horizontal().distance_to(BUY_AT)>.16:phase="going";dwell=0
  elif is_on_floor():
   dwell+=dt
   if dwell>=1.0:
    if store.resident_purchase(ID,horizontal(),true):
     phase="returning";waiting_shortage=false
    else:
     phase="waiting";dwell=0.0;waiting_shortage=true
 if phase=="returning" and horizontal().distance_to(HOME)<=.12 and is_on_floor():
  if store.resident_returned(ID,horizontal(),true):phase="rest";wish=Vector2.ZERO
 velocity.x=move_toward(velocity.x,wish.x,9.0*dt)
 velocity.z=move_toward(velocity.z,wish.y,9.0*dt)
 if not is_on_floor():velocity.y-=9.8*dt
 move_and_slide()
 var moved:=horizontal()-before
 var speed:=moved.length()/maxf(dt,.001)
 if speed>.12:visual.rotation.y=atan2(-moved.x,-moved.y)
 if art_loaded:
  var clip="Walk" if speed>.12 else "Idle"
  if animation.current_animation!=clip:
   # Preserve elapsed time in the old loop before starting its crossfade.
   _flush_idle()
   far_idle=false
   idle_settle=0.0
   animation.play(clip,.18)
  animation.speed_scale=clampf(speed/1.65,.55,1.7) if clip=="Walk" else 1.0
 nameplate.visible=horizontal().distance_to(Vector2(player.position.x,player.position.z))<=8.0

func _flush_idle()->void:
 if idle_pending>0.0:
  animation.advance(idle_pending)
  idle_pending=0.0

func _process(dt:float)->void:
 if not art_loaded or not is_instance_valid(animation):return
 # Fail open to full cadence without a current camera, quality driver or
 # player. Use both distances to prevent a near-camera low-frequency pose.
 var camera:=get_viewport().get_camera_3d()
 var mode:int=2
 if is_instance_valid(animation_quality):mode=animation_quality.current_mode
 if mode!=last_animation_mode:far_idle=false;last_animation_mode=mode
 var can_reduce:=mode in [0,1] and is_instance_valid(player) and is_instance_valid(camera) and animation.current_animation=="Idle"
 if can_reduce:
  idle_settle+=dt
  var d2:=minf(global_position.distance_squared_to(player.global_position),global_position.distance_squared_to(camera.global_position))
  var enter_m:=12.0 if mode==0 else 15.0
  var exit_m:=10.0 if mode==0 else 12.0
  # Gate after the .18s crossfade has completed. No low-rate walking.
  far_idle=idle_settle>=IDLE_SETTLE and (d2>exit_m*exit_m if far_idle else d2>=enter_m*enter_m)
 else:
  far_idle=false
  idle_settle=0.0
 idle_pending+=dt
 if not far_idle or idle_pending>=FAR_IDLE_INTERVAL-1e-7:
  _flush_idle()
