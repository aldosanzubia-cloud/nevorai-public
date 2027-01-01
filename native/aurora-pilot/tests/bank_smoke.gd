extends SceneTree
## Comprehensive regression suite for Banco de Aurora:
## - Grounded futuristic branch geometry, exact colliders, reused scan materials
## - Banker NPC Mateo Vidal autonomous movement & Spanish contextual dialogue
## - Compact tactile UI across 5 screen layouts, zero overlap, drag-off & dup-ID guards
## - Two-step confirmed Vélix deposits/withdrawals with exact total conservation
## - Invalid/duplicate rejection, reload persistence, anti-forgery, schema 1..11 compatibility
const State = preload("res://scripts/synthetic_state.gd")

var m
var walked := 0.0

func _initialize():
 call_deferred("run")

func check(ok: bool, msg: String):
 if not ok:
  push_error(msg)
  quit(1)
  assert(ok, msg)

func touch(i: int, p: Vector2, pressed: bool):
 var e := InputEventScreenTouch.new()
 e.index = i
 e.position = p
 e.pressed = pressed
 m.get_viewport().push_input(e, true)

func drag(i: int, p: Vector2, r: Vector2):
 var e := InputEventScreenDrag.new()
 e.index = i
 e.position = p
 e.relative = r
 m.get_viewport().push_input(e, true)

func tap(i: int, b: Button):
 var c: Vector2 = b.get_global_rect().get_center()
 touch(i, c, true)
 touch(i, c, false)

func frames(n: int):
 for i in range(n):
  await physics_frame

func walk(dir: Vector2, stop: Callable):
 var h: Control = m.touch_hud
 var p: Vector2 = h.safe_rect.position + h.safe_rect.size * Vector2(0.20, 0.82)
 var r: Vector2 = dir * 70.0 * h.scale_ui
 touch(16, p, true)
 drag(16, p + r, r)
 check(m.move_id == 16, "touch joystick active")
 var got := false
 var last: Vector3 = m.avatar.position
 for i in range(900):
  await physics_frame
  var step := last.distance_to(m.avatar.position)
  check(step < 0.30 and m.recovery_count == 0, "continuous movement without recovery")
  walked += step
  last = m.avatar.position
  if stop.call():
   got = true
   break
 touch(16, p + r, false)
 await frames(15)
 check(got and m.avatar.is_on_floor(), "walk milestone failed at " + str(m.avatar.position))

func walk_x(x: float):
 var more: bool = x > m.avatar.position.x
 await walk(Vector2(0, -1 if more else 1), func(): return m.avatar.position.x >= x if more else m.avatar.position.x <= x)

func walk_z(z: float):
 var more: bool = z > m.avatar.position.z
 await walk(Vector2(1 if more else -1, 0), func(): return m.avatar.position.z >= z if more else m.avatar.position.z <= z)

func load_world(path: String):
 m = load("res://main.tscn").instantiate()
 m.local_save_test_path = path
 root.add_child(m)
 await frames(45)

func check_state_ledger_and_legacy():
 var s = State.new()
 var counter := State.BANK_COUNTER_POINT
 var officer := Vector2(7.85, 13.0)

 # Invalid / abusive operations must always be rejected.
 check(not s.bank_transfer("loan", 10, 0, counter, officer, true, true, true, s.state.revision), "loan kind rejected")
 check(not s.bank_transfer("interest", 10, 0, counter, officer, true, true, true, s.state.revision), "interest kind rejected")
 check(not s.bank_transfer("deposit", 0, 0, counter, officer, true, true, true, s.state.revision), "zero deposit rejected")
 check(not s.bank_transfer("deposit", -25, 0, counter, officer, true, true, true, s.state.revision), "negative deposit rejected")
 check(not s.bank_transfer("deposit", 181, 0, counter, officer, true, true, true, s.state.revision), "overdraft deposit rejected")
 check(not s.bank_transfer("withdraw", 10, 0, counter, officer, true, true, true, s.state.revision), "overdraft withdraw rejected")
 check(not s.bank_transfer("deposit", 25, 0, counter, officer, true, true, false, s.state.revision), "unconfirmed deposit rejected")
 check(not s.bank_transfer("deposit", 25, 0, counter, officer, false, true, true, s.state.revision), "airborne deposit rejected")
 check(not s.bank_transfer("deposit", 25, 0, counter, officer, true, false, true, s.state.revision), "blocked line deposit rejected")
 check(not s.bank_transfer("deposit", 25, 0, Vector2(0.0, 25.0), officer, true, true, true, s.state.revision), "distant deposit rejected")
 check(not s.bank_transfer("deposit", 25, 1, counter, officer, true, true, true, s.state.revision), "wrong initial seq rejected")
 check(s.state.schema_version == 3 and s.state.credits == 180 and s.state.revision == 0, "rejected ops keep state untouched")

 # Anti-forgery validation checks on schema 12.
 var forged: Dictionary = s.state.duplicate(true)
 forged.schema_version = 12
 forged.works = s.empty_works()
 forged.health = {"player": s.empty_health(), "sair": s.empty_health()}
 forged.credits = 180
 forged.bank = s.bank_row(50, 1, 0, 1)
 forged.revision = 1
 forged.log.push_front({"text": "forged extra velix", "year": 1})
 check(not s.validate_snapshot(forged), "forged inflated total wealth rejected")

 var forged_neg: Dictionary = forged.duplicate(true)
 forged_neg.credits = 200
 forged_neg.bank = s.bank_row(-20, 1, 0, 1)
 check(not s.validate_snapshot(forged_neg), "forged negative bank balance rejected")

 var forged_zero_dep: Dictionary = forged.duplicate(true)
 forged_zero_dep.credits = 180
 forged_zero_dep.bank = s.bank_row(0, 0, 1, 1)
 check(not s.validate_snapshot(forged_zero_dep), "forged withdraw without deposit rejected")

 var forged_zero_bal: Dictionary = forged.duplicate(true)
 forged_zero_bal.credits = 180
 forged_zero_bal.bank = s.bank_row(0, 1, 0, 1)
 check(not s.validate_snapshot(forged_zero_bal), "forged zero-value deposit rejected")

 # Legacy schema 3 save stays byte-for-byte untouched on load and upgrades cleanly on deposit.
 var legacy3 := "user://bank_legacy3_" + str(Time.get_ticks_usec()) + ".save"
 var w3 = State.new()
 w3.enable_local_save(legacy3)
 check(w3.buy_scanner(), "legacy3 buy scanner")
 var b3 := FileAccess.get_file_as_bytes(legacy3)
 var st3: Dictionary = w3.state.duplicate(true)
 check(st3.schema_version == 3 and st3.credits == 65, "legacy3 baseline")

 var r3 = State.new()
 r3.enable_local_save(legacy3)
 check(r3.save_status == "Partida local recuperada", "legacy3 recovered")
 check(FileAccess.get_file_as_bytes(legacy3) == b3 and r3.state == st3, "legacy3 untouched on load")
 check(r3.bank_transfer("deposit", 25, 0, counter, officer, true, true, true, r3.state.revision), "legacy3 opt-in deposit")
 check(r3.state.schema_version == 12 and r3.state.credits == 40 and r3.bank_snapshot().balance == 25, "legacy3 conserved 40+25=65")
 check(not r3.bank_transfer("deposit", 10, 0, counter, officer, true, true, true, r3.state.revision), "duplicate seq 0 rejected")
 var b3_up := FileAccess.get_file_as_bytes(legacy3)
 var r3_again = State.new()
 r3_again.enable_local_save(legacy3)
 check(r3_again.state == r3.state and FileAccess.get_file_as_bytes(legacy3) == b3_up, "legacy3 upgraded reload exact")
 for suffix in ["", ".bak"]:
  DirAccess.remove_absolute(legacy3 + suffix)

 # Legacy schema 11 save (with Ayuntamiento + civic) upgrades to schema 12 without losing city_hall/civic.
 var legacy11 := "user://bank_legacy11_" + str(Time.get_ticks_usec()) + ".save"
 var w11 = State.new()
 w11.enable_local_save(legacy11)
 check(w11.city_hall_request_civic_work(State.CITY_HALL_POINT, Vector2(-3.10, 11.85), true, true, true), "schema11 setup")
 var b11 := FileAccess.get_file_as_bytes(legacy11)
 var r11 = State.new()
 r11.enable_local_save(legacy11)
 check(FileAccess.get_file_as_bytes(legacy11) == b11 and r11.state.schema_version == 11, "schema11 untouched on load")
 check(r11.bank_transfer("deposit", 50, 0, counter, officer, true, true, true, r11.state.revision), "schema11 + bank deposit")
 check(r11.state.schema_version == 12 and r11.state.has("city_hall") and r11.state.has("civic"), "city_hall and civic preserved under schema12")
 check(r11.state.credits == 130 and r11.bank_snapshot().balance == 50, "schema11+12 conserved 130+50=180")
 var r11_reload = State.new()
 r11_reload.enable_local_save(legacy11)
 check(r11_reload.state == r11.state, "schema11+12 reload exact")
 for suffix in ["", ".bak"]:
  DirAccess.remove_absolute(legacy11 + suffix)

func check_bank_ui_layouts():
 var cases := [
  [Vector2(1280, 720), Rect2(0, 0, 1280, 720), false],
  [Vector2(844, 390), Rect2(36, 0, 772, 368), false],
  [Vector2(740, 360), Rect2(24, 0, 692, 344), false],
  [Vector2(390, 780), Rect2(0, 44, 390, 702), true],
  [Vector2(320, 650), Rect2(0, 34, 320, 592), true],
 ]
 var ui: Control = m.bank_ui
 var btns: Array[Button] = [ui.deposit_tab, ui.withdraw_tab, ui.amount_buttons[0], ui.amount_buttons[1], ui.amount_buttons[2], ui.amount_all_button, ui.confirm_button, ui.clear_button, ui.close_button]
 var labels: Array[Label] = [ui.heading, ui.balance_label, ui.confirm_label]
 for c in cases:
  var vp: Vector2 = c[0]
  var safe: Rect2 = c[1]
  m.touch_hud.apply_layout(vp, safe)
  m.sync_quality_layout()
  check(safe.encloses(ui.panel_rect.grow(-1.0)), "bank modal outside safe area on " + str(vp))
  for i in range(btns.size()):
   var r1: Rect2 = btns[i].get_global_rect()
   check(ui.panel_rect.encloses(r1.grow(-1.0)), "button outside bank panel on " + str(vp) + ": " + btns[i].name)
   check(r1.size.y >= 43.5 and r1.size.x >= 56.0, "button too small on " + str(vp) + ": " + btns[i].name + " " + str(r1.size))
   for j in range(i + 1, btns.size()):
    var r2: Rect2 = btns[j].get_global_rect()
    check(not r1.grow(-0.5).intersects(r2.grow(-0.5)), "buttons overlap on " + str(vp) + ": " + btns[i].name + " / " + btns[j].name)
   for l in labels:
    var rl: Rect2 = l.get_global_rect()
    check(not r1.grow(-0.5).intersects(rl.grow(-0.5)), "label overlaps button on " + str(vp) + ": " + btns[i].name)
 # Restore default viewport layout.
 m.touch_hud.apply_layout(Vector2(1280, 720), Rect2(0, 0, 1280, 720))
 m.sync_quality_layout()

func run():
 check_state_ledger_and_legacy()

 var path := "user://bank_smoke_" + str(Time.get_ticks_usec()) + ".save"
 await load_world(path)
 check(m.bank != null and m.bank_ui != null, "bank nodes instantiated")
 check(m.pilot_state.state.schema_version == 3, "lazy schema on clean start")

 # Geometry, grounding, and Compatibility budget checks.
 check(m.bank.structure_triangles == 108 and m.bank.accent_triangles == 108, "branch tri budget: %d + %d" % [m.bank.structure_triangles, m.bank.accent_triangles])
 check(is_instance_valid(m.bank.banker_art) and m.bank.banker_art.triangle_levels == [10554,5670,2834,1360] and m.bank.banker_triangles in m.bank.banker_art.triangle_levels and m.bank.banker_materials == 2, "banker budget: %d tris / %d mat" % [m.bank.banker_triangles, m.bank.banker_materials])
 check(m.bank.collider_count == 10, "exact branch collider count")
 check(m.bank.branch_sign.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "non-billboard bank sign")
 for ix in range(5):
  for iz in range(5):
   var wx: float = State.BANK_POINT.x + lerpf(-1.5, 1.5, float(ix) / 4.0)
   var wz: float = State.BANK_POINT.y + lerpf(-1.6, 1.6, float(iz) / 4.0)
   check(m.bank.plinth_base_y <= m.expansion.ground_height(wx, wz), "bank plinth grounded at (%0.2f,%0.2f)" % [wx, wz])
 for node in m.bank.find_children("*", "", true, false):
  check(not (node is Light3D), "no extra light inside bank")
  if node is GeometryInstance3D:
   var expected_caster:int=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if node==m.bank.structure_mesh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   check(node.cast_shadow==expected_caster, "only the original bank structural mesh casts a roof/wall shadow")

 # Verify Mateo Vidal grounded and subtle station shift when idle.
 await frames(240)
 check(m.bank.banker.is_on_floor() and m.bank.banker_travelled > 0.15, "Mateo grounded & active behind counter: " + str(m.bank.banker_travelled))

 # Physically walk via real touch joystick to Banco de Aurora at (7.35, 13.0) from west entrance.
 await walk_x(3.8)
 await walk_z(13.0)
 await walk_x(6.20)
 await frames(15)
 check(m.bank.branch_ready() and m.bank.talk_ready(), "player reached Banco de Aurora physically at " + str(m.avatar.position))

 # Contextual Spanish dialogue with Mateo Vidal.
 check(m.talk_btn.visible and m.talk_btn.text == "Hablar con Mateo Vidal", "talk_btn text: " + str(m.talk_btn.text))
 tap(30, m.talk_btn)
 await frames(4)
 check(m.bank.banker_greetings == 1 and "Mateo Vidal" in m.dialogue_label.text and "180" in m.dialogue_label.text, "Mateo dialogue: " + m.dialogue_label.text)

 # Open Bank UI via real touch on offer_btn ("Abrir Banco").
 check(m.offer_btn.visible and m.offer_btn.text == "Abrir Banco", "offer_btn text: " + str(m.offer_btn.text))
 tap(31, m.offer_btn)
 await frames(4)
 check(m.bank_ui.opened, "Bank UI opened")
 check(not m.touch_hud.visible and not m.quality.panel.visible and not m.phone.open_button.visible, "HUD hidden while Bank modal open")

 # Verify compact tactile UI layouts on 5 screen sizes.
 check_bank_ui_layouts()

 # Verify modal blocks touch joystick, jump, and right-mouse camera drag.
 var yaw_before: float = m.yaw
 var pos_before: Vector3 = m.avatar.position
 touch(40, Vector2(200, 560), true)
 drag(40, Vector2(290, 560), Vector2(90, 0))
 touch(40, Vector2(290, 560), false)
 var rm := InputEventMouseMotion.new()
 rm.button_mask = MOUSE_BUTTON_MASK_RIGHT
 rm.relative = Vector2(95, 18)
 rm.position = Vector2(640, 360)
 m.get_viewport().push_input(rm, true)
 m.jump_requested = true
 await frames(6)
 check(is_equal_approx(m.yaw, yaw_before), "camera blocked while Bank open")
 check(m.avatar.position.distance_to(pos_before) < 0.02 and m.avatar.is_on_floor(), "movement/jump blocked while Bank open")

 # Touch guard 1: dragging off a button cancels the press.
 var p25: Vector2 = m.bank_ui.amount_buttons[1].get_global_rect().get_center()
 touch(50, p25, true)
 drag(50, Vector2(10, 10), Vector2(10, 10) - p25)
 touch(50, Vector2(10, 10), false)
 await frames(2)
 check(m.bank_ui.pending_amount == 0, "drag-off canceled amount selection")

 # Touch guard 2: duplicate touch index cannot retarget to another button.
 var bg_pt: Vector2 = m.bank_ui.panel_rect.position + Vector2(6, 6)
 touch(51, bg_pt, true)
 touch(51, p25, true)
 touch(51, p25, false)
 await frames(2)
 check(m.bank_ui.pending_amount == 0, "duplicate touch index cannot retarget")

 # Two-step confirmation: selecting 50 does NOT transfer yet; canceling clears cleanly.
 tap(52, m.bank_ui.amount_buttons[2])
 await frames(2)
 check(m.bank_ui.pending_amount == 50 and not m.bank_ui.confirm_button.disabled, "50 armed for confirmation")
 check(m.pilot_state.state.credits == 180 and m.pilot_state.bank_snapshot().balance == 0, "no transfer before confirm")
 tap(53, m.bank_ui.clear_button)
 await frames(2)
 check(m.bank_ui.pending_amount == 0 and m.bank_ui.confirm_button.disabled, "cancel cleared pending amount")

 # Confirmed deposit #1: 50 VÉL (180 -> 130 wallet, 50 bank).
 tap(54, m.bank_ui.amount_buttons[2])
 await frames(2)
 tap(55, m.bank_ui.confirm_button)
 await frames(4)
 check(m.pilot_state.state.schema_version == 12, "schema upgraded to 12")
 check(m.pilot_state.state.credits == 130 and m.pilot_state.bank_snapshot().balance == 50, "deposit 50 exact: %d/%d" % [m.pilot_state.state.credits, m.pilot_state.bank_snapshot().balance])
 check(m.pilot_state.state.credits + m.pilot_state.bank_snapshot().balance == 180, "total conserved after deposit 50")
 check(m.pilot_state.bank_snapshot().seq == 1 and m.pilot_state.state.revision == 1, "seq and revision == 1")

 # Confirmed deposit #2: 25 VÉL (130 -> 105 wallet, 75 bank).
 tap(56, m.bank_ui.amount_buttons[1])
 await frames(2)
 tap(57, m.bank_ui.confirm_button)
 await frames(4)
 check(m.pilot_state.state.credits == 105 and m.pilot_state.bank_snapshot().balance == 75, "deposit 25 exact")
 check(m.pilot_state.bank_snapshot().seq == 2 and m.pilot_state.state.revision == 2, "seq and revision == 2")

 # Switch to Withdraw mode via touch and withdraw 25 VÉL (105 -> 130 wallet, 50 bank).
 tap(58, m.bank_ui.withdraw_tab)
 await frames(2)
 check(m.bank_ui.mode == "withdraw", "switched to withdraw mode")
 tap(59, m.bank_ui.amount_buttons[1])
 await frames(2)
 tap(60, m.bank_ui.confirm_button)
 await frames(4)
 check(m.pilot_state.state.credits == 130 and m.pilot_state.bank_snapshot().balance == 50, "withdraw 25 exact")
 check(m.pilot_state.state.credits + m.pilot_state.bank_snapshot().balance == 180, "total conserved after withdraw")
 check(m.pilot_state.bank_snapshot().deposits == 2 and m.pilot_state.bank_snapshot().withdrawals == 1 and m.pilot_state.bank_snapshot().seq == 3, "exact bank counters")

 # Duplicate/stale sequence request through Bank controller is rejected cleanly.
 var stale_res: Dictionary = m.bank.request_transfer("deposit", 10, 2, m.pilot_state.state.revision)
 check(not stale_res.ok and m.pilot_state.state.credits == 130 and m.pilot_state.bank_snapshot().balance == 50, "stale seq transfer rejected")

 # Close Bank modal via touch and verify HUD restored cleanly.
 tap(61, m.bank_ui.close_button)
 await frames(4)
 check(not m.bank_ui.opened, "Bank UI closed")
 check(m.touch_hud.visible and m.quality.panel.visible and m.phone.open_button.visible, "HUD restored after closing Bank")

 # Reload persistence verification (exact state & bytes, zero duplication).
 var saved_state: Dictionary = m.pilot_state.state.duplicate(true)
 var saved_bytes := FileAccess.get_file_as_bytes(path)
 root.remove_child(m)
 m.free()
 await load_world(path)
 check(m.pilot_state.state == saved_state, "reloaded bank state exact match")
 check(FileAccess.get_file_as_bytes(path) == saved_bytes, "reloaded bank bytes exact match")
 check(m.pilot_state.state.credits == 130 and m.pilot_state.bank_snapshot().balance == 50 and m.pilot_state.state.credits + m.pilot_state.bank_snapshot().balance == 180, "conserved across reload")

 print("PASS bank_smoke: walked %.2fm, branch %d+%d tris, Mateo %d selected tris/2 mats, conserved 130+50=180 across reload" % [walked, m.bank.structure_triangles, m.bank.accent_triangles, m.bank.banker_triangles])
 root.remove_child(m)
 m.free()
 for suffix in ["", ".bak"]:
  DirAccess.remove_absolute(path + suffix)
 quit(0)
