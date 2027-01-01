extends Node3D
## Independent walkable showcase of the station core. Uses only local V41
## movement/camera/HUD and meshes; no main-world state, economy or services.
const CameraRig = preload("res://scripts/aurora_camera_rig.gd")
const TouchHUD = preload("res://scripts/aurora_touch_hud.gd")
const StationScene = preload("res://scenes/aurora_police_station.tscn")
const SPAWN := Vector3(-.8,.08,8.2)

var station: Node3D
var avatar: CharacterBody3D
var body_visual: Node3D
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var animation_player: AnimationPlayer
var touch_hud: Control
var camera_rig = CameraRig.new()
var yaw := 0.0
var pitch := -.19
var move_id := -1
var look_id := -1
var touch_origin := Vector2.ZERO
var look_previous := Vector2.ZERO
var touch_move := Vector2.ZERO
var jump_requested := false
var jump_held := false
var recovery_count := 0
var walked_inside := false
var walked_exit := false

func _ready() -> void:
 var environment := WorldEnvironment.new()
 var env := Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("#a8c1cf")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#d2e2ed")
 env.ambient_light_energy=1.0
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 environment.environment=env
 add_child(environment)
 # Neutral directional light already used throughout the game; no new
 # shadow casters / spot or Omni lights in the reusable building itself.
 var sunlight := DirectionalLight3D.new()
 sunlight.rotation_degrees=Vector3(-52,-35,0)
 sunlight.light_energy=1.12
 sunlight.shadow_enabled=false
 add_child(sunlight)
 var plaza:=StaticBody3D.new()
 plaza.name="DemoPlazaFloor"
 plaza.collision_layer=1
 plaza.collision_mask=2
 plaza.position=Vector3(0,-.20,0)
 var box:=BoxShape3D.new()
 box.size=Vector3(30,.40,30)
 var shape:=CollisionShape3D.new()
 shape.shape=box
 plaza.add_child(shape)
 var mesh:=BoxMesh.new()
 mesh.size=box.size
 var floor_vis:=MeshInstance3D.new()
 floor_vis.mesh=mesh
 floor_vis.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=Color("#82969b")
 mat.roughness=.86
 floor_vis.material_override=mat
 plaza.add_child(floor_vis)
 add_child(plaza)
 station=StationScene.instantiate()
 add_child(station)
 _make_avatar()
 station.set_observer(avatar,camera)
 var layer:=CanvasLayer.new()
 add_child(layer)
 touch_hud=TouchHUD.new()
 layer.add_child(touch_hud)
 touch_hud.offer_btn.visible=false
 touch_hud.talk_btn.visible=false
 touch_hud.trade_title.visible=false
 touch_hud.confirm_btn.visible=false
 touch_hud.cancel_btn.visible=false
 touch_hud.jump_btn.pressed.connect(func(): jump_requested=true)
 touch_hud.dialogue.text=""
 get_viewport().size_changed.connect(clear_touch)
 _update_hud()

func _find_animation(node: Node) -> AnimationPlayer:
 if node is AnimationPlayer:return node
 for child in node.get_children():
  var result:=_find_animation(child)
  if result!=null:return result
 return null

func _make_avatar() -> void:
 avatar=CharacterBody3D.new()
 avatar.name="Explorer"
 avatar.collision_layer=2
 avatar.collision_mask=5
 avatar.floor_snap_length=.18
 avatar.floor_max_angle=deg_to_rad(45)
 avatar.position=SPAWN
 add_child(avatar)
 var shape:=CollisionShape3D.new()
 var capsule:=CapsuleShape3D.new()
 capsule.radius=.23
 capsule.height=1.65
 shape.shape=capsule
 shape.position.y=.825
 avatar.add_child(shape)
 body_visual=Node3D.new()
 avatar.add_child(body_visual)
 var hero:=preload("res://assets/explorer-lod.glb").instantiate()
 hero.scale=Vector3.ONE*.95
 body_visual.add_child(hero)
 animation_player=_find_animation(hero)
 if is_instance_valid(animation_player):
  for clip in ["Idle","Walk","Jog_Fwd"]:
   if animation_player.has_animation(clip):
    animation_player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
  if animation_player.has_animation("Idle"):animation_player.play("Idle")
 pivot=Node3D.new()
 pivot.position.y=1.26
 avatar.add_child(pivot)
 arm=SpringArm3D.new()
 arm.spring_length=4.0
 arm.collision_mask=1
 var cam_shape:=SphereShape3D.new()
 cam_shape.radius=.14
 arm.shape=cam_shape
 pivot.add_child(arm)
 camera=Camera3D.new()
 camera.current=true
 camera.fov=65
 camera.near=.08
 camera.far=90
 arm.add_child(camera)
 camera_rig.reset(pivot,arm,camera,yaw,pitch,avatar.position.y,false,body_visual)

func _physics_process(dt: float) -> void:
 if not is_instance_valid(avatar):return
 var intent:=touch_move
 if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):intent.x-=1.0
 if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):intent.x+=1.0
 if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):intent.y-=1.0
 if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):intent.y+=1.0
 intent=intent.limit_length()
 camera_rig.step_orientation(dt,pivot,yaw,pitch)
 var target:=Vector3(intent.x,0,intent.y).rotated(Vector3.UP,camera_rig.smoothed_yaw)*3.9
 var accel:=18.0 if avatar.is_on_floor() else 11.0
 avatar.velocity.x=move_toward(avatar.velocity.x,target.x,accel*dt)
 avatar.velocity.z=move_toward(avatar.velocity.z,target.z,accel*dt)
 var pressed:=Input.is_physical_key_pressed(KEY_SPACE)
 if (jump_requested or (pressed and not jump_held)) and avatar.is_on_floor():
  avatar.velocity.y=3.6
 elif not avatar.is_on_floor():
  avatar.velocity.y-=9.8*dt
 jump_requested=false
 jump_held=pressed
 var old:=avatar.position
 avatar.move_and_slide()
 if avatar.position.y < -2.0:
  avatar.position=SPAWN
  avatar.velocity=Vector3.ZERO
  recovery_count+=1
  clear_touch()
  camera_rig.reset(pivot,arm,camera,yaw,pitch,avatar.position.y,false,body_visual)
 var moved:=Vector2(avatar.position.x-old.x,avatar.position.z-old.z)
 var speed:=moved.length()/maxf(dt,.001) if moved.length()<.5 else 0.0
 if speed>.12:
  var heading:=atan2(-moved.x,-moved.y)
  body_visual.rotation.y=lerp_angle(body_visual.rotation.y,heading,1.0-exp(-14.0*dt))
 if is_instance_valid(animation_player):
  var clip:="Idle" if speed<.12 else ("Jog_Fwd" if speed>2.9 else "Walk")
  if animation_player.has_animation(clip):
   if animation_player.current_animation!=clip:animation_player.play(clip,.15)
   animation_player.speed_scale=CameraRig.clip_speed_scale(clip,speed,avatar.is_on_floor())
 var inside:bool=station.inside_building(avatar.global_position)
 if inside:walked_inside=true
 elif walked_inside:walked_exit=true
 camera_rig.update(dt,pivot,arm,camera,yaw,pitch,avatar.position.y,speed,inside,station.inside_compact_room(avatar.global_position))
 _update_hud()

func _update_hud() -> void:
 if not is_instance_valid(touch_hud):return
 var place:String=station.zone_name(avatar.global_position)
 var caption:="COMISARÍA · Visita de prueba\n"+place
 if touch_hud.status.text!=caption:touch_hud.status.text=caption

func clear_touch() -> void:
 move_id=-1
 look_id=-1
 touch_move=Vector2.ZERO
 look_previous=Vector2.ZERO
 if is_instance_valid(touch_hud):
  touch_hud.clear_actions()
  touch_hud.set_joystick(false)

func _notification(what: int) -> void:
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED:
  clear_touch()
  jump_requested=false

func _input(event: InputEvent) -> void:
 if not is_instance_valid(touch_hud):return
 var rect:Rect2=touch_hud.safe_rect
 if event is InputEventScreenTouch:
  if event.canceled:
   clear_touch()
   return
  if touch_hud.handle_touch_button(event):
   get_viewport().set_input_as_handled()
   return
  if event.pressed:
   if not event.position.is_finite() or not rect.has_point(event.position) or touch_hud.is_ui_hit(event.position):return
   if event.position.x<rect.position.x+rect.size.x*.45 and event.position.y>rect.position.y+rect.size.y*.40 and move_id<0:
    move_id=event.index
    touch_origin=event.position
    touch_hud.set_joystick(true,touch_origin)
   elif event.position.x>=rect.position.x+rect.size.x*.45 and look_id<0:
    look_id=event.index
    look_previous=event.position
  elif event.index==move_id:
   move_id=-1
   touch_move=Vector2.ZERO
   touch_hud.set_joystick(false)
  elif event.index==look_id:
   look_id=-1
 elif event is InputEventScreenDrag:
  if touch_hud.held_actions.has(event.index):return
  if not event.position.is_finite():return
  if event.index==move_id:
   touch_move=CameraRig.shape_touch_move((event.position-touch_origin)/maxf(16.0,65.0*touch_hud.scale_ui))
   touch_hud.set_joystick(true,touch_origin,touch_move)
  elif event.index==look_id:
   var rel:Vector2=(event.position-look_previous).limit_length(140.0*touch_hud.scale_ui)
   look_previous=event.position
   yaw-=rel.x*.005/maxf(.2,touch_hud.scale_ui)
   pitch=clampf(pitch-rel.y*.005/maxf(.2,touch_hud.scale_ui),-.65,.16)
 elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT)!=0:
  yaw-=event.relative.x*.005
  pitch=clampf(pitch-event.relative.y*.005,-.65,.16)
