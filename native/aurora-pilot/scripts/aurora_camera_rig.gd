extends RefCounted
## Smooth third-person camera rig, touch-locomotion shaping, and character body feel.
## Presentation and feel only: never alters physics colliders, economy, or saves.

const BASE_PIVOT_Y := 1.26
const OUTDOOR_SPRING_LENGTH := 4.0
const ROVER_SPRING_LENGTH := 5.2
const INDOOR_SPRING_LENGTH := 2.85
# Small rooms need a shorter collision-aware third-person arm without
# changing the existing marketplace/clinic or outdoor camera.
const COMPACT_SPRING_LENGTH := 1.55
const JOG_EXTRA_LENGTH := 0.22
const BASE_FOV := 65.0
const INDOOR_FOV := 62.5
const COMPACT_FOV := 64.0
const JOG_FOV_BOOST := 3.5

const ROTATION_SMOOTH := 18.0
const SPRING_SMOOTH_IN := 12.0
const SPRING_SMOOTH_OUT := 7.0
const FOV_SMOOTH := 7.5
const VERTICAL_SMOOTH := 14.0
const VERTICAL_OFFSET_MAX := 0.14

const TOUCH_DEADZONE := 0.12
const TOUCH_RESPONSE_CURVE := 1.35

const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.12

const BODY_BANK_MAX := 0.08
const BODY_PITCH_MAX := 0.06
const BODY_FEEL_SMOOTH := 12.0

var smoothed_yaw := 0.0
var smoothed_pitch := 0.0
var smoothed_spring_length := OUTDOOR_SPRING_LENGTH
var smoothed_fov := BASE_FOV
var smoothed_world_y := 0.0
var initialized := false

var body_bank := 0.0
var body_pitch := 0.0
var last_body_speed := 0.0

static func shape_touch_move(raw:Vector2)->Vector2:
 var mag := raw.length()
 if mag <= TOUCH_DEADZONE:
  return Vector2.ZERO
 var clamped := minf(mag, 1.0)
 var remapped := clampf((clamped - TOUCH_DEADZONE) / (1.0 - TOUCH_DEADZONE), 0.0, 1.0)
 var curved := pow(remapped, TOUCH_RESPONSE_CURVE)
 return (raw / mag) * curved

static func transition_blend(from_clip:String, to_clip:String)->float:
 if from_clip == "Idle" and to_clip == "Walk":
  return 0.12
 if to_clip == "Idle":
  return 0.24
 if (from_clip == "Walk" and to_clip == "Jog_Fwd") or (from_clip == "Jog_Fwd" and to_clip == "Walk"):
  return 0.22
 return 0.18

static func clip_speed_scale(clip:String, body_speed:float, on_floor:bool)->float:
 if not on_floor:
  return 0.85 if clip == "Idle" else 0.55
 if clip == "Idle":
  return 1.0
 return clampf(body_speed / (1.65 if clip == "Walk" else 3.7), 0.55, 1.25)

func reset(pivot:Node3D, arm:SpringArm3D, camera:Camera3D, target_yaw:float, target_pitch:float, avatar_y:float, indoor:=false, body_visual:Node3D=null, compact_indoor:=false)->void:
 smoothed_yaw = target_yaw
 smoothed_pitch = target_pitch
 smoothed_spring_length = COMPACT_SPRING_LENGTH if compact_indoor else (INDOOR_SPRING_LENGTH if indoor else OUTDOOR_SPRING_LENGTH)
 smoothed_fov = COMPACT_FOV if compact_indoor else (INDOOR_FOV if indoor else BASE_FOV)
 smoothed_world_y = avatar_y
 initialized = true
 body_bank = 0.0
 body_pitch = 0.0
 last_body_speed = 0.0
 if is_instance_valid(pivot):
  pivot.rotation = Vector3(smoothed_pitch, smoothed_yaw, 0.0)
  pivot.position.y = BASE_PIVOT_Y
 if is_instance_valid(arm):
  arm.spring_length = smoothed_spring_length
 if is_instance_valid(camera):
  camera.fov = smoothed_fov
 if is_instance_valid(body_visual):
  body_visual.rotation.x = 0.0
  body_visual.rotation.z = 0.0
  body_visual.position.y = 0.0

func snap_orientation(pivot:Node3D, target_yaw:float, target_pitch:float)->void:
 smoothed_yaw = target_yaw
 smoothed_pitch = target_pitch
 if is_instance_valid(pivot):
  pivot.rotation = Vector3(smoothed_pitch, smoothed_yaw, 0.0)

func update_body_feel(dt:float, body_visual:Node3D, body_speed:float, turn_delta:float, vertical_velocity:float, on_floor:bool)->void:
 if not is_instance_valid(body_visual):
  return
 var safe_dt := clampf(dt, 0.001, 0.1)
 var feel_alpha := 1.0 - exp(-BODY_FEEL_SMOOTH * safe_dt)
 var speed_ratio := clampf(body_speed / 3.9, 0.0, 1.0)
 var target_bank := 0.0
 if on_floor and body_speed > 0.35:
  target_bank = clampf(-turn_delta * 0.65 * speed_ratio, -BODY_BANK_MAX, BODY_BANK_MAX)
 body_bank = lerpf(body_bank, target_bank, feel_alpha)

 var target_pitch := 0.0
 if on_floor:
  var accel := (body_speed - last_body_speed) / safe_dt
  target_pitch = clampf(-accel * 0.0055, -0.045, 0.045)
 else:
  target_pitch = clampf(-vertical_velocity * 0.015, -BODY_PITCH_MAX, BODY_PITCH_MAX)
 body_pitch = lerpf(body_pitch, target_pitch, feel_alpha)

 # Maintain the visual root at capsule-floor height. Tilts ease out after
 # landing instead of compressing the entire skinned mesh into the ground.
 body_visual.rotation.x = body_pitch
 body_visual.rotation.z = body_bank
 last_body_speed = body_speed

# Advance view orientation exactly once, before camera-relative steering.
func step_orientation(dt:float, pivot:Node3D, target_yaw:float, target_pitch:float)->void:
 if not is_instance_valid(pivot):
  return
 var safe_dt := clampf(dt, 0.0, 0.1)
 var rot_alpha := 1.0 - exp(-ROTATION_SMOOTH * safe_dt)
 smoothed_yaw = lerp_angle(smoothed_yaw, target_yaw, rot_alpha)
 smoothed_pitch = lerpf(smoothed_pitch, target_pitch, rot_alpha)
 pivot.rotation = Vector3(smoothed_pitch, smoothed_yaw, 0.0)

func update(dt:float, pivot:Node3D, arm:SpringArm3D, camera:Camera3D, target_yaw:float, target_pitch:float, avatar_y:float, body_speed:float, indoor:bool, compact_indoor:=false,vehicle:=false)->void:
 if not is_instance_valid(pivot) or not is_instance_valid(arm) or not is_instance_valid(camera):
  return
 if not initialized:
  reset(pivot, arm, camera, target_yaw, target_pitch, avatar_y, indoor,null,compact_indoor)
  return
 var safe_dt := clampf(dt, 0.0, 0.1)
 var vert_alpha := 1.0 - exp(-VERTICAL_SMOOTH * safe_dt)
 smoothed_world_y = lerpf(smoothed_world_y, avatar_y, vert_alpha)
 var vert_offset := clampf(smoothed_world_y - avatar_y, -VERTICAL_OFFSET_MAX, VERTICAL_OFFSET_MAX)
 pivot.position.y = BASE_PIVOT_Y + vert_offset

 var speed_ratio := clampf((body_speed - 1.6) / (3.9 - 1.6), 0.0, 1.0)
 var target_length := ROVER_SPRING_LENGTH if vehicle else (COMPACT_SPRING_LENGTH if compact_indoor else (INDOOR_SPRING_LENGTH if indoor else (OUTDOOR_SPRING_LENGTH + JOG_EXTRA_LENGTH * speed_ratio)))
 var spring_rate := SPRING_SMOOTH_IN if target_length < smoothed_spring_length else SPRING_SMOOTH_OUT
 smoothed_spring_length = lerpf(smoothed_spring_length, target_length, 1.0 - exp(-spring_rate * safe_dt))
 arm.spring_length = smoothed_spring_length

 var target_fov := COMPACT_FOV if compact_indoor else (INDOOR_FOV if indoor else (BASE_FOV + JOG_FOV_BOOST * speed_ratio))
 smoothed_fov = lerpf(smoothed_fov, target_fov, 1.0 - exp(-FOV_SMOOTH * safe_dt))
 camera.fov = smoothed_fov
