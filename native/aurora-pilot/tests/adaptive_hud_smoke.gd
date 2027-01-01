extends SceneTree
## Deterministic headless regression suite for Adaptive Android HUD.
## Verifies landscape/portrait safe areas (740x360, 844x390, 390x780, 320x650),
## compact collapsible settings menu, zero accidental panel-toggle actions,
## 3-finger simultaneous multitouch, and Market/Clinic physical routes.
## Headless verification only; no handset FPS or GPU performance is claimed.
var m
var jump_hits := 0
var offer_hits := 0
var talk_hits := 0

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

func touch(i: int, p: Vector2, pressed: bool, canceled := false) -> void:
 var e := InputEventScreenTouch.new()
 e.index = i
 e.position = p
 e.pressed = pressed
 e.canceled = canceled
 m.get_viewport().push_input(e, true)

func drag(i: int, p: Vector2, r: Vector2) -> void:
 var e := InputEventScreenDrag.new()
 e.index = i
 e.position = p
 e.relative = r
 m.get_viewport().push_input(e, true)

func tap(p: Vector2, i: int) -> void:
 touch(i, p, true)
 touch(i, p, false)

func verify_fixture(v: Vector2, safe: Rect2, label: String) -> void:
 var h: Control = m.touch_hud
 var q = m.quality
 var ph: Control = m.phone
 var portrait := safe.size.y > safe.size.x
 q.set_menu_open(false)
 q.set_diagnostics(false)
 h.apply_layout(v, safe)
 h.set_modal(false)
 h.offer_btn.visible = true
 h.talk_btn.visible = true
 m.sync_quality_layout()
 await frames(4)

 expect(h.portrait == portrait, label + ": orientation matches safe rect")
 expect(not q.menu_open and not q.quality_button.is_visible_in_tree(), label + ": settings starts collapsed")

 var compact_q: Rect2 = q.panel.get_global_rect()
 expect(safe.encloses(compact_q), label + ": compact settings inside safe area " + str(compact_q))
 expect(compact_q.size.x < 74.0 and compact_q.size.y < 66.0, label + ": compact icon footprint " + str(compact_q.size))

 var status_r: Rect2 = h.status_panel
 var phone_r: Rect2 = ph.open_button.get_global_rect()
 var dlg_r: Rect2 = h.dialogue.get_global_rect()
 var joy_r := Rect2(h.idle_center - Vector2.ONE * h.joystick_radius, Vector2.ONE * h.joystick_radius * 2.0)
 var actions: Array = [h.jump_btn, h.offer_btn, h.talk_btn]

 expect(safe.encloses(status_r), label + ": status panel inside safe area")
 expect(safe.encloses(phone_r), label + ": phone button inside safe area")
 expect(safe.encloses(joy_r), label + ": idle joystick inside safe area")
 expect(not compact_q.intersects(status_r), label + ": compact settings clear of status")
 expect(not compact_q.intersects(phone_r), label + ": compact settings clear of phone")
 expect(not phone_r.intersects(status_r), label + ": phone clear of status")
 expect(not phone_r.intersects(dlg_r), label + ": phone clear of dialogue")
 expect(not phone_r.intersects(joy_r), label + ": phone clear of joystick")
 expect(not compact_q.intersects(joy_r), label + ": compact settings clear of joystick")

 var min_touch_h := 44.0 if portrait else minf(safe.size.y / 8.15, 44.0)
 expect(phone_r.size.y >= min_touch_h, label + ": phone target height ergonomic " + str(phone_r.size))
 for i in range(actions.size()):
  var a: Button = actions[i]
  var ar: Rect2 = a.get_global_rect()
  expect(safe.encloses(ar), label + ": action inside safe area " + a.text)
  expect(ar.size.y >= min_touch_h, label + ": ergonomic action height " + a.text + " " + str(ar.size))
  expect(ar.position.x >= safe.position.x + safe.size.x * 0.45, label + ": action outside joystick zone " + a.text)
  expect(not ar.intersects(status_r), label + ": action clear of status " + a.text)
  expect(not ar.intersects(phone_r), label + ": action clear of phone " + a.text)
  expect(not ar.intersects(compact_q), label + ": action clear of compact settings " + a.text)
  expect(not ar.intersects(joy_r), label + ": action clear of joystick " + a.text)
  for j in range(i + 1, actions.size()):
   expect(not ar.intersects(actions[j].get_global_rect()), label + ": actions do not overlap")

 # Upper-right camera zone on 740x360/844x390 is freed when settings is collapsed.
 if not portrait:
  var upper_right_look := safe.position + safe.size * Vector2(0.75, 0.35)
  expect(not h.is_ui_hit(upper_right_look) and not compact_q.has_point(upper_right_look), label + ": upper-right camera zone unobstructed when collapsed")

 # Expand settings via real touch and verify zero accidental actions/camera/movement.
 var yaw_before: float = m.yaw
 var pos_before: Vector3 = m.avatar.position
 var j_before := jump_hits
 var o_before := offer_hits
 var t_before := talk_hits
 var toggle_pt: Vector2 = q.menu_button.get_global_rect().get_center()

 # Off-target drag on settings toggle must cancel without moving camera.
 touch(40, toggle_pt, true)
 drag(40, toggle_pt + Vector2(-80.0, 40.0), Vector2(-80.0, 40.0))
 touch(40, toggle_pt + Vector2(-80.0, 40.0), false)
 expect(not q.menu_open and is_equal_approx(m.yaw, yaw_before) and m.look_id < 0 and m.move_id < 0, label + ": off-target settings drag cancels safely")

 # Real tap opens settings drawer.
 tap(toggle_pt, 41)
 await frames(4)
 expect(q.menu_open and q.quality_button.is_visible_in_tree() and q.diagnostics_button.is_visible_in_tree(), label + ": real tap expands settings drawer")
 expect(jump_hits == j_before and offer_hits == o_before and talk_hits == t_before and is_equal_approx(m.yaw, yaw_before) and m.avatar.position.distance_to(pos_before) < 0.02 and not m.jump_requested, label + ": opening settings causes no accidental input")

 # Verify expanded drawer + synthetic 3-line diagnostics readout stays inside safe bounds with zero overlap.
 q.set_diagnostics(true)
 q.diagnostics_label.text = "29.8 FPS · p95 33.1 ms\nMedia local · n=240\ngl_compatibility / opengl3"
 q._fit_diagnostic_panel()
 await frames(4)
 var expanded_q: Rect2 = q.panel.get_global_rect()
 expect(safe.encloses(expanded_q), label + ": expanded settings + diagnostics inside safe area " + str(expanded_q))
 expect(not expanded_q.intersects(status_r), label + ": expanded settings clear of status " + str(expanded_q) + " vs " + str(status_r))
 expect(not expanded_q.intersects(phone_r), label + ": expanded settings clear of phone " + str(expanded_q) + " vs " + str(phone_r))
 expect(not expanded_q.intersects(joy_r), label + ": expanded settings clear of joystick")
 for a in actions:
  expect(not expanded_q.intersects(a.get_global_rect()), label + ": expanded settings clear of action " + a.text + " " + str(expanded_q) + " vs " + str(a.get_global_rect()))

 # Opening phone while settings drawer is open auto-collapses settings and hides HUD cleanly.
 tap(phone_r.get_center(), 42)
 await frames(3)
 expect(ph.opened and not q.menu_open and not h.visible and not q.panel.visible, label + ": phone modal auto-collapses settings and hides HUD")
 expect(safe.encloses(ph.panel_rect), label + ": phone modal inside safe area " + str(ph.panel_rect))
 var pbtns: Array = [ph.medical_button, ph.security_button, ph.close_button]
 for i in range(pbtns.size()):
  var pb: Button = pbtns[i]
  expect(safe.encloses(pb.get_global_rect()) and ph.panel_rect.encloses(pb.get_global_rect()), label + ": phone button enclosed " + pb.text)
  expect(pb.size.y >= min_touch_h, label + ": phone modal button height adequate " + str(pb.size))
  for j in range(i + 1, pbtns.size()):
   expect(not pb.get_global_rect().intersects(pbtns[j].get_global_rect()), label + ": phone modal buttons do not overlap")
 expect(ph.panel_rect.encloses(ph.status.get_global_rect()), label + ": phone status enclosed")
 tap(ph.close_button.get_global_rect().get_center(), 43)
 await frames(3)
 expect(not ph.opened and h.visible and q.panel.visible and not q.menu_open, label + ": closing phone restores compact HUD")
 expect(jump_hits == j_before and offer_hits == o_before and talk_hits == t_before and not m.jump_requested, label + ": phone open/close causes no accidental gameplay action")

 # Clean up diagnostics for next fixture and verify trade modal fits safely too.
 q.set_diagnostics(false)
 await frames(3)
 h.set_modal(true)
 expect(safe.encloses(h.trade_panel), label + ": trade panel inside safe area")
 expect(safe.encloses(h.confirm_btn.get_global_rect()) and safe.encloses(h.cancel_btn.get_global_rect()), label + ": trade buttons inside safe area")
 expect(not h.confirm_btn.get_global_rect().intersects(h.cancel_btn.get_global_rect()), label + ": trade buttons do not overlap")
 h.set_modal(false)
 await frames(2)

func verify_three_finger_multitouch(v: Vector2, safe: Rect2, label: String) -> void:
 var h: Control = m.touch_hud
 var q = m.quality
 q.set_menu_open(false)
 q.set_diagnostics(false)
 h.apply_layout(v, safe)
 h.set_modal(false)
 m.sync_quality_layout()
 await frames(4)
 expect(m.avatar.is_on_floor(), label + ": grounded before 3-finger test")

 var joy_pt: Vector2 = h.idle_center
 var look_pt := safe.position + safe.size * (Vector2(0.72, 0.45) if safe.size.y > safe.size.x else Vector2(0.75, 0.35))
 expect(not h.is_ui_hit(look_pt), label + ": camera zone unobstructed for 3-finger test")
 var jump_pt: Vector2 = h.jump_btn.get_global_rect().get_center()
 var yaw0: float = m.yaw
 var y0: float = m.avatar.position.y

 touch(60, joy_pt, true)
 drag(60, joy_pt + Vector2(0.0, -56.0) * h.scale_ui, Vector2(0.0, -56.0) * h.scale_ui)
 touch(61, look_pt, true)
 drag(61, look_pt + Vector2(26.0, 0.0) * h.scale_ui, Vector2(26.0, 0.0) * h.scale_ui)
 touch(62, jump_pt, true)
 touch(62, jump_pt, false)
 expect(m.move_id == 60 and m.look_id == 61 and m.touch_move.length() > 0.55 and absf(m.yaw - yaw0) > 0.05 and m.jump_requested, label + ": simultaneous 3-finger move + camera + jump captured")
 await frames(10)
 expect(m.avatar.position.y > y0 + 0.15, label + ": simultaneous jump executed")
 touch(61, look_pt, false)
 touch(60, joy_pt, false)
 await frames(60)
 expect(m.avatar.is_on_floor() and m.move_id < 0 and m.look_id < 0, label + ": clean landing and release after 3-finger multitouch")

func run() -> void:
 m = load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(30)
 var h: Control = m.touch_hud
 h.jump_btn.pressed.connect(func(): jump_hits += 1)
 h.offer_btn.pressed.connect(func(): offer_hits += 1)
 h.talk_btn.pressed.connect(func(): talk_hits += 1)

 # 1. Mandatory screen fixtures with notch / gesture safe areas.
 var fixtures := [
  [Vector2(740, 360), Rect2(Vector2(18, 5), Vector2(704, 350)), "740x360"],
  [Vector2(844, 390), Rect2(Vector2(22, 6), Vector2(800, 372)), "844x390"],
  [Vector2(390, 780), Rect2(Vector2(0, 44), Vector2(390, 702)), "390x780"],
  [Vector2(320, 650), Rect2(Vector2(0, 28), Vector2(320, 594)), "320x650"],
 ]
 for fx in fixtures:
  await verify_fixture(fx[0], fx[1], fx[2])

 # 2. Simultaneous 3-finger multitouch (joystick + camera + jump) on small landscape & portrait.
 var yaw_home: float = m.yaw
 await verify_three_finger_multitouch(Vector2(740, 360), Rect2(Vector2(18, 5), Vector2(704, 350)), "740x360")
 m.yaw = yaw_home; m.update_look()
 await verify_three_finger_multitouch(Vector2(390, 780), Rect2(Vector2(0, 44), Vector2(390, 702)), "390x780")
 m.yaw = yaw_home; m.update_look()
 await verify_three_finger_multitouch(Vector2(320, 650), Rect2(Vector2(0, 28), Vector2(320, 594)), "320x650")

 # 3. Physical Market and Clinic entry/exit under 740x360 small-screen touch HUD with camera rotation.
 var small_v := Vector2(740, 360)
 var small_safe := Rect2(Vector2(18, 5), Vector2(704, 350))
 h.apply_layout(small_v, small_safe)
 m.sync_quality_layout()
 m.yaw = -PI / 2.0
 m.update_look()
 await frames(6)

 var joy_pt: Vector2 = h.idle_center
 var look_pt := small_safe.position + small_safe.size * Vector2(0.75, 0.35)
 # Enter Market via real touch joystick.
 touch(70, joy_pt, true)
 drag(70, joy_pt + Vector2(0.0, -70.0) * h.scale_ui, Vector2(0.0, -70.0) * h.scale_ui)
 var entered_market := false
 for i in range(240):
  await physics_frame
  if m.inside_market():
   entered_market = true
   break
 touch(70, joy_pt, false)
 expect(entered_market, "740x360 touch route entered market")
 # Rotate camera inside Market using freed upper-right zone.
 touch(71, look_pt, true)
 drag(71, look_pt + Vector2(45.0, 0.0) * h.scale_ui, Vector2(45.0, 0.0) * h.scale_ui)
 await frames(12)
 touch(71, look_pt, false)
 expect(m.arm.get_hit_length() < 3.99 and m.arm.get_hit_length() > 0.0, "market indoor camera safe under small HUD")

 # Exit Market and walk south to Clinic, enter, rotate camera, and exit.
 m.yaw = -PI / 2.0; m.update_look()
 touch(72, joy_pt, true)
 drag(72, joy_pt + Vector2(0.0, 70.0) * h.scale_ui, Vector2(0.0, 70.0) * h.scale_ui)
 var exited_market := false
 for i in range(200):
  await physics_frame
  if not m.inside_market() and m.avatar.position.x < 3.6:
   exited_market = true
   break
 touch(72, joy_pt, false)
 expect(exited_market, "740x360 touch route exited market")

 touch(73, joy_pt, true)
 drag(73, joy_pt + Vector2(70.0, 0.0) * h.scale_ui, Vector2(70.0, 0.0) * h.scale_ui)
 var at_clinic := false
 for i in range(280):
  await physics_frame
  if m.avatar.position.z >= 33.15:
   at_clinic = true
   break
 touch(73, joy_pt, false)
 expect(at_clinic, "740x360 touch route aligned with clinic")

 touch(74, joy_pt, true)
 drag(74, joy_pt + Vector2(0.0, -70.0) * h.scale_ui, Vector2(0.0, -70.0) * h.scale_ui)
 var entered_clinic := false
 for i in range(240):
  await physics_frame
  if m.inside_clinic():
   entered_clinic = true
   break
 touch(74, joy_pt, false)
 expect(entered_clinic, "740x360 touch route entered clinic")

 touch(75, look_pt, true)
 drag(75, look_pt + Vector2(-45.0, 0.0) * h.scale_ui, Vector2(-45.0, 0.0) * h.scale_ui)
 await frames(12)
 touch(75, look_pt, false)
 expect(m.arm.get_hit_length() < 3.99 and m.arm.get_hit_length() > 0.0, "clinic indoor camera safe under small HUD")

 m.yaw = -PI / 2.0; m.update_look()
 touch(76, joy_pt, true)
 drag(76, joy_pt + Vector2(0.0, 70.0) * h.scale_ui, Vector2(0.0, 70.0) * h.scale_ui)
 var exited_clinic := false
 for i in range(200):
  await physics_frame
  if not m.inside_clinic() and m.avatar.position.x < 3.6:
   exited_clinic = true
   break
 touch(76, joy_pt, false)
 expect(exited_clinic, "740x360 touch route exited clinic")

 expect(m.credits == 180 and m.receipts == 0 and m.gear.is_empty() and m.recovery_count == 0, "adaptive HUD preserves economy, saves, and stability")
 print("PASS adaptive_hud_smoke: 740x360, 844x390, 390x780, 320x650 safe areas, collapsible compact settings icon, zero accidental panel triggers, 3-finger multitouch in landscape+portrait, physical Market+Clinic routes; headless only, no real FPS claimed")
 quit(0)
