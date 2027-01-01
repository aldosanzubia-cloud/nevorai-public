extends SceneTree
## Deterministic headless smoke test for adaptive third-person camera rig,
## touch joystick deadzone/curve, jump buffer, and coyote time.
## Headless simulation only; no device FPS or GPU timing is claimed.
const CameraRig = preload("res://scripts/aurora_camera_rig.gd")
var m

func _initialize() -> void:
 call_deferred("run")

func frames(n: int) -> void:
 for i in range(n):
  await physics_frame

func expect(ok: bool, msg: String) -> void:
 if not ok:
  push_error(msg)
  quit(1)
  assert(ok, msg)

func touch(i: int, p: Vector2, pressed: bool) -> void:
 var e := InputEventScreenTouch.new()
 e.index = i
 e.position = p
 e.pressed = pressed
 m.get_viewport().push_input(e, true)

func drag(i: int, p: Vector2, r: Vector2) -> void:
 var e := InputEventScreenDrag.new()
 e.index = i
 e.position = p
 e.relative = r
 m.get_viewport().push_input(e, true)

func run() -> void:
 # Pure math checks for touch deadzone and progressive curve.
 expect(CameraRig.shape_touch_move(Vector2(0.05, -0.05)) == Vector2.ZERO, "micro thumb jitter suppressed by deadzone")
 expect(CameraRig.shape_touch_move(Vector2(0.12, 0.0)) == Vector2.ZERO, "deadzone edge returns zero")
 var mid := CameraRig.shape_touch_move(Vector2(0.0, -0.50))
 expect(mid.y < 0.0 and mid.length() > 0.25 and mid.length() < 0.45, "progressive walk curve in mid-range: " + str(mid.length()))
 var full := CameraRig.shape_touch_move(Vector2(0.0, -1.2))
 expect(is_equal_approx(full.length(), 1.0) and full.y < -0.99, "full deflection reaches unit speed")
 expect(is_equal_approx(CameraRig.transition_blend("Idle", "Walk"), 0.12), "snappy start blend")
 expect(is_equal_approx(CameraRig.transition_blend("Walk", "Jog_Fwd"), 0.22), "smooth walk-to-jog blend")
 expect(is_equal_approx(CameraRig.transition_blend("Jog_Fwd", "Idle"), 0.24), "grounded stop blend")
 expect(is_equal_approx(CameraRig.clip_speed_scale("Jog_Fwd", 3.8, false), 0.55), "airborne jog cadence slowed cleanly")
 expect(is_equal_approx(CameraRig.clip_speed_scale("Idle", 0.0, false), 0.85), "airborne idle cadence bounded")

 m = load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(30)
 expect(m.avatar.is_on_floor(), "spawn grounded")
 expect(is_equal_approx(m.arm.spring_length, CameraRig.OUTDOOR_SPRING_LENGTH), "initial outdoor spring length")
 expect(is_equal_approx(m.camera.fov, CameraRig.BASE_FOV), "initial outdoor FOV")
 expect(absf(m.pivot.position.y - CameraRig.BASE_PIVOT_Y) < 0.005, "initial pivot height settled: " + str(m.pivot.position.y))

 var h: Control = m.touch_hud
 var rect: Rect2 = h.safe_rect
 var joy_origin := rect.position + rect.size * Vector2(0.20, 0.80)
 var look_origin := rect.position + rect.size * Vector2(0.75, 0.44)

 # 1. Real touch deadzone prevents accidental movement from tiny finger tremor.
 touch(1, joy_origin, true)
 drag(1, joy_origin + Vector2(3.0, -3.0) * h.scale_ui, Vector2(3.0, -3.0) * h.scale_ui)
 expect(m.touch_move == Vector2.ZERO, "tiny touch drag stays inside deadzone")
 touch(1, joy_origin, false)

 # 2. Smooth rotational camera convergence and abnormal touch spike clamping.
 var yaw0: float = m.yaw
 touch(2, look_origin, true)
 drag(2, look_origin + Vector2(60.0, 0.0) * h.scale_ui, Vector2(60.0, 0.0) * h.scale_ui)
 expect(absf(m.yaw - yaw0) > 0.25, "target yaw updates immediately")
 var yaw_before_smooth: float = m.pivot.rotation.y
 await frames(1)
 var step1_err: float = absf(wrapf(m.pivot.rotation.y - m.yaw, -PI, PI))
 expect(step1_err > 0.05 and absf(wrapf(m.pivot.rotation.y - yaw_before_smooth, -PI, PI)) > 0.02, "camera rotation eases smoothly rather than snapping")
 await frames(24)
 expect(absf(wrapf(m.pivot.rotation.y - m.yaw, -PI, PI)) < 0.01, "camera rotation converges to target yaw")

 var yaw_pre_spike: float = m.yaw
 drag(2, look_origin + Vector2(560.0, 0.0) * h.scale_ui, Vector2(500.0, 0.0) * h.scale_ui)
 var spike_delta: float = absf(m.yaw - yaw_pre_spike)
 expect(spike_delta <= 0.75 and spike_delta > 0.5, "abnormal single-frame touch spike is clamped: " + str(spike_delta))
 touch(2, look_origin, false)

 # Equivalent valid swipes must have the same angle even when coalesced.
 var partition_origin := rect.position + rect.size * Vector2(0.50, 0.62)
 var partition_delta:Vector2 = Vector2(300.0, 0.0) * h.scale_ui
 expect(rect.has_point(partition_origin+partition_delta) and not h.is_ui_hit(partition_origin), "valid in-bounds swipe fixture")
 var partition_yaw:float=m.yaw
 touch(33,partition_origin,true)
 drag(33,partition_origin+partition_delta,partition_delta)
 touch(33,partition_origin+partition_delta,false)
 var merged_yaw:float=m.yaw-partition_yaw
 partition_yaw=m.yaw
 touch(34,partition_origin,true)
 for k in range(3):
  drag(34,partition_origin+partition_delta*float(k+1)/3.0,partition_delta/3.0)
 touch(34,partition_origin+partition_delta,false)
 expect(absf(merged_yaw)>1.0 and absf((m.yaw-partition_yaw)-merged_yaw)<.0001,"in-bounds swipe coalescing preserves angle")

 # Direct update_look() still snaps immediately for resets.
 m.yaw = yaw0
 m.update_look()
 expect(is_equal_approx(m.pivot.rotation.y, yaw0), "update_look snaps immediately")

 # 3. Jogging outdoors dynamically opens spring length and FOV; turning banks subtly.
 Input.action_press("back")
 await frames(45)
 expect(m.body_speed > 2.9, "jog speed reached outdoors")
 expect(m.arm.spring_length > CameraRig.OUTDOOR_SPRING_LENGTH + 0.08, "jog opens outdoor spring arm: " + str(m.arm.spring_length))
 expect(m.camera.fov > CameraRig.BASE_FOV + 1.5 and m.camera.fov <= CameraRig.BASE_FOV + CameraRig.JOG_FOV_BOOST + 0.05, "jog smoothly widens FOV: " + str(m.camera.fov))
 Input.action_press("right")
 var max_bank := 0.0
 for i in range(12):
  await physics_frame
  max_bank = maxf(max_bank, absf(m.body_visual.rotation.z))
 Input.action_release("right")
 expect(max_bank > 0.005 and max_bank <= CameraRig.BODY_BANK_MAX + 0.001, "bounded turn banking during curved jog: " + str(max_bank))
 Input.action_release("back")
 await frames(45)
 expect(m.body_speed < 0.12 and absf(m.camera.fov - CameraRig.BASE_FOV) < 0.35 and absf(m.body_visual.rotation.z) < 0.005, "stopping restores baseline FOV and upright roll")

 # 4. Walking physically inside the market and clinic while rotating camera keeps framing safe and restores outside.
 Input.action_press("forward")
 var entered := false
 for i in range(220):
  await physics_frame
  if m.inside_market():
   entered = true
   break
 Input.action_release("forward")
 expect(entered and m.inside_interior(), "physically walked inside market")
 # Rotate camera continuously inside the market; SpringArm must stay safely bounded.
 touch(3, look_origin, true)
 for k in range(6):
  drag(3, look_origin + Vector2(36.0 * float(k + 1), 0.0) * h.scale_ui, Vector2(36.0, 0.0) * h.scale_ui)
  await frames(5)
  expect(m.arm.get_hit_length() < 3.99 and m.arm.get_hit_length() > 0.0, "market camera sweep stays inside walls")
 touch(3, look_origin, false)
 await frames(25)
 expect(m.arm.spring_length < 3.25 and m.arm.spring_length >= CameraRig.INDOOR_SPRING_LENGTH - 0.02, "market indoor framing pulls spring arm smoothly: " + str(m.arm.spring_length))
 expect(m.camera.fov < 63.5 and m.camera.fov >= CameraRig.INDOOR_FOV - 0.05, "market indoor framing tightens FOV: " + str(m.camera.fov))

 m.yaw = yaw0
 m.update_look()
 Input.action_press("back")
 var exited := false
 for i in range(180):
  await physics_frame
  if not m.inside_interior() and m.avatar.position.x < 3.6:
   exited = true
   break
 Input.action_release("back")
 expect(exited, "physically exited market")
 await frames(45)
 expect(m.arm.spring_length > 3.75, "exiting market restores outdoor spring length: " + str(m.arm.spring_length))
 expect(m.camera.fov > 64.4, "exiting market restores outdoor FOV: " + str(m.camera.fov))

 # Walk south to the clinic doorway (z=33.3), enter while rotating camera, then exit cleanly.
 Input.action_press("right")
 var aligned_clinic := false
 for i in range(260):
  await physics_frame
  if m.avatar.position.z >= 33.15:
   aligned_clinic = true
   break
 Input.action_release("right")
 await frames(12)
 expect(aligned_clinic, "aligned with clinic entrance: " + str(m.avatar.position))

 Input.action_press("forward")
 var entered_clinic := false
 for i in range(220):
  await physics_frame
  if m.inside_clinic():
   entered_clinic = true
   break
 Input.action_release("forward")
 expect(entered_clinic and m.inside_interior(), "physically walked inside clinic")
 touch(4, look_origin, true)
 for k in range(6):
  drag(4, look_origin + Vector2(-36.0 * float(k + 1), 0.0) * h.scale_ui, Vector2(-36.0, 0.0) * h.scale_ui)
  await frames(5)
  expect(m.arm.get_hit_length() < 3.99 and m.arm.get_hit_length() > 0.0, "clinic camera sweep stays inside walls")
 touch(4, look_origin, false)
 await frames(25)
 expect(m.arm.spring_length < 3.25 and m.arm.spring_length >= CameraRig.INDOOR_SPRING_LENGTH - 0.02, "clinic indoor framing pulls spring arm smoothly: " + str(m.arm.spring_length))
 expect(m.camera.fov < 63.5 and m.camera.fov >= CameraRig.INDOOR_FOV - 0.05, "clinic indoor framing tightens FOV: " + str(m.camera.fov))

 m.yaw = yaw0
 m.update_look()
 Input.action_press("back")
 var exited_clinic := false
 for i in range(200):
  await physics_frame
  if not m.inside_interior() and m.avatar.position.x < 3.6:
   exited_clinic = true
   break
 Input.action_release("back")
 expect(exited_clinic, "physically exited clinic")
 await frames(45)
 expect(m.arm.spring_length > 3.75, "exiting clinic restores outdoor spring length: " + str(m.arm.spring_length))
 expect(m.camera.fov > 64.4, "exiting clinic restores outdoor FOV: " + str(m.camera.fov))

 # 5. Jump buffer triggers cleanly on touchdown; mid-air double jump is prevented; landing tilt settles without sinking the visual root.
 await frames(15)
 expect(m.avatar.is_on_floor(), "grounded before jump buffer test")
 var ground_y: float = m.avatar.position.y
 m.jump_btn.pressed.emit()
 await frames(10)
 expect(not m.avatar.is_on_floor() and m.avatar.position.y > ground_y + 0.25, "first jump airborne")
 # Attempt mid-air jump near apex: must NOT double-jump while high off the floor.
 var vel_before_midair: float = m.avatar.velocity.y
 m.jump_btn.pressed.emit()
 await frames(1)
 expect(m.avatar.velocity.y <= vel_before_midair, "no mid-air double jump")
 # Wait until avatar is falling and close to touchdown, then buffer a jump.
 var buffered := false
 for i in range(50):
  await physics_frame
  if not m.avatar.is_on_floor() and m.avatar.velocity.y < -2.4 and m.avatar.position.y - ground_y < 0.22:
   m.jump_btn.pressed.emit()
   buffered = true
   break
 expect(buffered, "buffered jump armed shortly before landing")
 var rebounded := false
 for i in range(25):
  await physics_frame
  if m.avatar.velocity.y > 2.5:
   rebounded = true
   break
 expect(rebounded, "buffered jump fires automatically upon landing")
 var max_landing_pitch := 0.0
 for i in range(65):
  await physics_frame
  expect(absf(m.body_visual.position.y) < 0.00001, "visual root stays at physical support height")
  max_landing_pitch = maxf(max_landing_pitch, absf(m.body_visual.rotation.x))
 expect(m.avatar.is_on_floor(), "landed cleanly after buffered jump")
 expect(max_landing_pitch > 0.005 and max_landing_pitch <= CameraRig.BODY_PITCH_MAX + 0.001, "bounded airborne/landing tilt observed: " + str(max_landing_pitch))
 expect(absf(m.body_visual.rotation.x) < 0.005, "landing tilt recovers cleanly to zero")

 # 6. Coyote time allows jump within grace window after leaving floor, once only.
 expect(m.coyote_timer > 0.0, "coyote timer armed while grounded")
 m.avatar.position.y += 0.22
 await frames(2)
 expect(not m.avatar.is_on_floor() and m.coyote_timer > 0.0, "briefly airborne with active coyote grace window")
 m.jump_btn.pressed.emit()
 await frames(1)
 expect(m.avatar.velocity.y > 2.5 and m.coyote_timer == 0.0 and m.jump_buffer == 0.0, "coyote jump fires and consumes grace window")
 await frames(65)
 expect(m.avatar.is_on_floor(), "landed after coyote jump")

 # 7. Small-screen landscape (740x360 with notch safe rect) simultaneous 3-finger touch: move + look + jump.
 var small_size := Vector2(740, 360)
 var small_safe := Rect2(Vector2(20, 6), Vector2(700, 348))
 h.apply_layout(small_size, small_safe)
 m.sync_quality_layout()
 expect(small_safe.encloses(h.jump_btn.get_global_rect()) and small_safe.encloses(h.status_panel), "small screen HUD stays inside safe bounds")
 expect(not h.jump_btn.get_global_rect().intersects(h.offer_btn.get_global_rect()), "small screen buttons never overlap")
 var s_joy := small_safe.position + small_safe.size * Vector2(0.20, 0.80)
 var s_look := small_safe.position + small_safe.size * Vector2(0.62, 0.62)
 expect(not h.is_ui_hit(s_look), "small screen open look zone outside quality panel")
 var s_jump: Vector2 = h.jump_btn.get_global_rect().get_center()
 var yaw_small: float = m.yaw
 var y_small: float = m.avatar.position.y
 touch(30, s_joy, true)
 drag(30, s_joy + Vector2(0.0, -45.0) * h.scale_ui, Vector2(0.0, -45.0) * h.scale_ui)
 touch(31, s_look, true)
 drag(31, s_look + Vector2(28.0, 0.0) * h.scale_ui, Vector2(28.0, 0.0) * h.scale_ui)
 touch(32, s_jump, true)
 touch(32, s_jump, false)
 expect(m.move_id == 30 and m.look_id == 31 and m.touch_move.length() > 0.45 and absf(m.yaw - yaw_small) > 0.05 and m.jump_requested, "small screen simultaneous move + look + jump")
 await frames(10)
 expect(m.avatar.position.y > y_small + 0.15, "simultaneous jump executes cleanly on small screen")
 touch(31, s_look, false)
 touch(30, s_joy, false)
 await frames(60)
 expect(m.avatar.is_on_floor(), "landed cleanly after small screen multitouch")

 # 8. Focus loss clears pending jump buffer and coyote timer.
 m.jump_buffer = 0.1
 m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 expect(m.jump_buffer == 0.0 and m.coyote_timer == 0.0 and not m.jump_requested, "focus loss clears jump timers")

 # 9. Economy, saves, and stability untouched.
 expect(m.credits == 180 and m.receipts == 0 and m.gear.is_empty() and m.recovery_count == 0, "economy and stability untouched")
 print("PASS camera_feel_smoke: touch deadzone/curve, smooth look + spike clamp, jog/market/clinic adaptive framing + indoor sweeps, contextual blends, turn banking, grounded landing settle, jump buffer, coyote time, 740x360 simultaneous multitouch, focus cleanup; headless only, no device FPS claimed")
 quit(0)
