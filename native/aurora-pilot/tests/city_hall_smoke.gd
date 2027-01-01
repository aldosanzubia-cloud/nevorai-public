extends SceneTree
## Regression suite for Ayuntamiento de Aurora:
## - Extensible institutional registry (active + planned institutions)
## - Physical municipal desk & officer NPC (Elena Solís) budget and routine
## - Real touch walk, dialogue, live simulation report, adaptive modal layout
## - Municipal work request reusing finite civic ledger with zero duplication
## - Reload persistence, anti-forgery validation, and legacy save compatibility
const State = preload("res://scripts/synthetic_state.gd")
const Institutions = preload("res://scripts/aurora_institutions.gd")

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

func frames(n: int):
 for i in range(n):
  await physics_frame

func walk(dir: Vector2, stop: Callable):
 var h: Control = m.touch_hud
 var p: Vector2 = h.safe_rect.position + h.safe_rect.size * Vector2(0.20, 0.82)
 var r: Vector2 = dir * 70.0 * h.scale_ui
 touch(14, p, true)
 drag(14, p + r, r)
 check(m.move_id == 14, "touch joystick active")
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
 touch(14, p + r, false)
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

func check_institutions_catalog():
 var cat: Array[Dictionary] = Institutions.catalog()
 var expected_ids := ["city_hall", "clinic", "bank", "security", "civil_protection", "fire_service", "education", "spaceport"]
 var seen := {}
 var responsibilities := {}
 for row in cat:
  seen[row.id] = row.status
  check(not String(row.responsibility).is_empty(), "empty responsibility for " + str(row.id))
  check(not responsibilities.has(row.responsibility), "duplicate responsibility: " + str(row.responsibility))
  responsibilities[row.responsibility] = true
 for id in expected_ids:
  check(seen.has(id), "missing institution in catalog: " + id)
 check(seen["city_hall"] == "active" and seen["clinic"] == "active", "active institutions mismatch")
 check(Institutions.get_institution("bank").officer=="Mateo Vidal","bank officer registry")
 check(seen["bank"] == "active" and seen["spaceport"] == "planned", "bank active, spaceport planned")

func check_anti_forgery_and_legacy():
 var s = State.new()
 # Reject forged schema 11 without civic ledger.
 var forged: Dictionary = s.state.duplicate(true)
 forged.schema_version = 11
 forged.works = s.empty_works()
 forged.health = {"player": s.empty_health(), "sair": s.empty_health()}
 forged.city_hall = s.city_hall_row(true)
 forged.revision = 1
 forged.log.push_front({"text": "forged", "year": 1})
 check(not s.validate_snapshot(forged), "forged city_hall without civic rejected")

 # Reject forged city_hall with wrong work_id.
 var forged2: Dictionary = forged.duplicate(true)
 forged2.civic = s.civic_row("requested")
 forged2.city_hall.work_id = "fake_work"
 check(not s.validate_snapshot(forged2), "forged city_hall work_id rejected")

 # Reject out-of-range request.
 check(not s.city_hall_request_civic_work(Vector2(10.0, 25.0), State.CITY_HALL_POINT, true, true, true), "distant request rejected")
 check(not s.city_hall_request_civic_work(State.CITY_HALL_POINT, State.CITY_HALL_POINT, true, true, false), "unconfirmed request rejected")

 # Legacy schema 3 save stays byte-for-byte untouched on load, and opts into schema 11 cleanly.
 var legacy_path := "user://city_hall_legacy_" + str(Time.get_ticks_usec()) + ".save"
 var writer = State.new()
 writer.enable_local_save(legacy_path)
 check(writer.buy_scanner(), "legacy synthetic buy_scanner")
 var old_bytes := FileAccess.get_file_as_bytes(legacy_path)
 var old_state: Dictionary = writer.state.duplicate(true)
 check(old_state.schema_version == 3 and old_state.credits == 65, "legacy schema 3 baseline")

 var reader = State.new()
 reader.enable_local_save(legacy_path)
 check(reader.save_status == "Partida local recuperada", "legacy save recovered")
 check(FileAccess.get_file_as_bytes(legacy_path) == old_bytes, "legacy save untouched on load")
 check(reader.state == old_state, "legacy state identical on load")
 check(reader.city_hall_request_civic_work(State.CITY_HALL_POINT, Vector2(-3.8, 11.45), true, true, true), "legacy opt-in to schema 11")
 check(reader.state.schema_version == 11, "upgraded to schema 11")
 check(reader.state.credits == old_state.credits and reader.state.xp == old_state.xp and reader.state.gear == old_state.gear, "old economy preserved on upgrade")
 check(reader.state.revision == old_state.revision + 1, "single revision increment on upgrade")
 var upgraded_bytes := FileAccess.get_file_as_bytes(legacy_path)
 var reloaded = State.new()
 reloaded.enable_local_save(legacy_path)
 check(reloaded.state == reader.state and FileAccess.get_file_as_bytes(legacy_path) == upgraded_bytes, "upgraded legacy save reloads identically")
 for suffix in ["", ".bak"]:
  DirAccess.remove_absolute(legacy_path + suffix)

func check_modal_layouts():
 var cases := [
  [Vector2(1280, 720), Rect2(0, 0, 1280, 720), false],
  [Vector2(844, 390), Rect2(36, 0, 772, 368), false],
  [Vector2(740, 360), Rect2(24, 0, 692, 344), false],
  [Vector2(390, 780), Rect2(0, 44, 390, 702), true],
  [Vector2(320, 650), Rect2(0, 34, 320, 592), true],
 ]
 for c in cases:
  var vp: Vector2 = c[0]
  var safe: Rect2 = c[1]
  var is_port: bool = c[2]
  m.touch_hud.apply_layout(vp, safe)
  m.sync_quality_layout()
  var ui: Control = m.city_hall_ui
  var pr: Rect2 = ui.panel_rect
  check(safe.encloses(pr.grow(-1.0)), "city hall modal outside safe area on " + str(vp))
  var r_req: Rect2 = ui.request_button.get_global_rect()
  var r_cls: Rect2 = ui.close_button.get_global_rect()
  check(not r_req.intersects(r_cls), "city hall buttons overlap on " + str(vp))
  var min_h := 43.5 if is_port else 37.5
  check(r_req.size.y >= min_h and r_cls.size.y >= min_h, "city hall button too short on " + str(vp))
 # Restore default viewport layout.
 m.touch_hud.apply_layout(Vector2(1280, 720), Rect2(0, 0, 1280, 720))
 m.sync_quality_layout()

func run():
 check_institutions_catalog()
 check_anti_forgery_and_legacy()

 var path := "user://city_hall_" + str(Time.get_ticks_usec()) + ".save"
 await load_world(path)
 check(m.city_hall != null and m.city_hall_ui != null, "city hall nodes instantiated")
 check(m.pilot_state.state.schema_version == 3, "lazy schema migration on clean start")

 # Geometry and Compatibility rendering budget checks.
 check(m.city_hall.desk_triangles > 0 and m.city_hall.desk_triangles <= 120, "desk tri budget: " + str(m.city_hall.desk_triangles))
 check(is_instance_valid(m.city_hall.officer_art) and m.city_hall.officer_art.triangle_levels == [10554,5670,2834,1360] and m.city_hall.officer_triangles in m.city_hall.officer_art.triangle_levels, "officer tri budget: " + str(m.city_hall.officer_triangles))
 check(m.city_hall.officer_materials == 2, "officer material budget: " + str(m.city_hall.officer_materials))
 for node in m.city_hall.find_children("*", "", true, false):
  check(not (node is Light3D), "no extra light inside city hall")
  if node is GeometryInstance3D:
   if node==m.city_hall.municipal_hall.structural_mesh:
    check(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"single opaque municipal hall structural caster")
   else:
    check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no extra shadow caster in city hall")

 # Verify Elena's autonomous routine (station dwell + patrol movement) while player is at spawn.
 await frames(260)
 check(m.city_hall.officer_travelled > 0.50, "Elena autonomous routine moved: " + str(m.city_hall.officer_travelled))

 # Verify Elena's rain response.
 m.weather.elapsed = 36.0
 m.weather.apply_phase(36.0)
 await frames(45)
 check(m.city_hall.officer_rain_active and m.city_hall.officer_station == 0, "Elena outdoor rain duty routine active")
 m.weather.elapsed = 0.0
 m.weather.apply_phase(0.0)
 await frames(20)

 # Physically walk via real touch joystick to the Ayuntamiento at (-3.8, 12.2).
 await walk_x(-1.8)
 await walk_z(12.2)
 await walk_x(-2.45)
 await frames(15)
 check(m.city_hall.desk_ready() or m.city_hall.talk_ready(), "player reached Ayuntamiento physically at " + str(m.avatar.position))

 # Wait briefly if Elena is at station 1 so she pauses/is within talk range or walk slightly toward her.
 if not m.city_hall.talk_ready():
  var target_z: float = clampf(m.city_hall.officer.position.z, 11.4, 13.7)
  await walk_z(target_z)
  await frames(10)
 check(m.city_hall.talk_ready(), "Elena talk_ready at " + str(m.avatar.position) + " vs " + str(m.city_hall.officer.position))
 check(m.talk_btn.visible and m.talk_btn.text == "Hablar con Elena Solís", "talk_btn text: " + str(m.talk_btn.text))

 # Tap talk button to speak with Elena Solís.
 var p_talk: Vector2 = m.talk_btn.get_global_rect().get_center()
 touch(31, p_talk, true)
 touch(31, p_talk, false)
 await frames(4)
 check(m.city_hall.officer_greetings == 1 and "Elena Solís" in m.dialogue_label.text, "Elena dialogue triggered: " + m.dialogue_label.text)

 # A stale signal with a physically nearby player must not activate the work.
 var before_closed:Dictionary=m.pilot_state.state.duplicate(true)
 m.city_hall_ui.work_requested.emit()
 check(m.pilot_state.state==before_closed and not m.city_hall_ui.opened,"closed modal signal cannot request")

 # Open Ayuntamiento via real touch on offer_btn ("Abrir Ayuntamiento").
 check(m.offer_btn.visible and m.offer_btn.text == "Abrir Ayuntamiento", "offer_btn text: " + str(m.offer_btn.text))
 var p_open: Vector2 = m.offer_btn.get_global_rect().get_center()
 touch(32, p_open, true)
 touch(32, p_open, false)
 await frames(4)
 check(m.city_hall_ui.opened, "City Hall UI opened")
 check(not m.touch_hud.visible and not m.quality.panel.visible and not m.phone.open_button.visible, "HUD hidden while City Hall modal open")

 # Verify live report matches actual simulation state (no invented numbers).
 var report: String = m.city_hall_ui.report_label.text
 check(str(m.pilot_state.state.credits) in report, "live credits in report")
 check(m.weather.weather_name in report, "live weather in report")
 check("Vélix en cartera" in report, "wallet explicitly distinct from deposited account")
 var next_page:Vector2=m.city_hall_ui.next_button.get_global_rect().get_center()
 touch(33,next_page,true);touch(33,next_page,false)
 await frames(2)
 check("Sin iniciar" in m.city_hall_ui.report_label.text, "live civic stage in next report page")

 # Test adaptive layouts across desktop, landscape phones, and portrait phones.
 check_modal_layouts()

 # Verify modal blocks touch drag, jump, and right-mouse camera drag.
 var yaw_before: float = m.yaw
 var pos_before: Vector3 = m.avatar.position
 touch(40, Vector2(200, 560), true)
 drag(40, Vector2(280, 560), Vector2(80, 0))
 touch(40, Vector2(280, 560), false)
 var rm := InputEventMouseMotion.new()
 rm.button_mask = MOUSE_BUTTON_MASK_RIGHT
 rm.relative = Vector2(90, 20)
 rm.position = Vector2(640, 360)
 m.get_viewport().push_input(rm, true)
 m.jump_requested = true
 await frames(6)
 check(is_equal_approx(m.yaw, yaw_before), "camera blocked while City Hall open")
 check(m.avatar.position.distance_to(pos_before) < 0.02 and m.avatar.is_on_floor(), "movement/jump blocked while City Hall open")

 # Pointer ownership prevents a duplicate press from changing an action,
 # and drag-away cancels the original request even if it returns inside.
 var before_pointer:Dictionary=m.pilot_state.state.duplicate(true)
 var request_rect:Rect2=m.city_hall_ui.request_button.get_global_rect()
 var close_rect:Rect2=m.city_hall_ui.close_button.get_global_rect()
 var req_p:=request_rect.get_center()
 var cls_p:=close_rect.get_center()
 touch(48,cls_p,true);touch(48,req_p,true);touch(48,req_p,false)
 check(m.city_hall_ui.opened and m.pilot_state.state==before_pointer,"duplicate ID cannot retarget close to request")
 var background:Vector2=m.city_hall_ui.panel_rect.position+Vector2(1,1)
 touch(49,background,true);touch(49,req_p,true);touch(49,req_p,false)
 check(m.pilot_state.state==before_pointer,"background ownership cannot retarget request")
 touch(50,req_p,true);drag(50,background,background-req_p);drag(50,req_p,req_p-background);touch(50,req_p,false)
 check(m.pilot_state.state==before_pointer,"drag outside then return cannot request")
 # Request municipal workshop repair via real touch on City Hall button.
 check(not m.city_hall_ui.request_button.disabled, "request button enabled when idle")
 var p_req: Vector2 = m.city_hall_ui.request_button.get_global_rect().get_center()
 touch(41, p_req, true)
 touch(41, p_req, false)
 await frames(5)
 check(m.pilot_state.state.schema_version == 11, "schema upgraded to 11 on municipal request")
 check(m.pilot_state.civic_snapshot().stage in ["requested", "hauling"], "civic stage activated: " + str(m.pilot_state.civic_snapshot().stage))
 check(m.pilot_state.city_hall_snapshot() == m.pilot_state.city_hall_row(true), "city_hall persisted")
 check(m.pilot_state.state.credits == 180 and m.pilot_state.state.xp == 0 and m.pilot_state.state.revision == 1, "no duplicate cost/reward")
 check(m.city_hall_ui.request_button.disabled, "request button disabled after request")

 # Verify duplicate request via both Ayuntamiento and Oren is rejected.
 var dup_res: Dictionary = m.city_hall.request_municipal_workshop_repair()
 check(not dup_res.ok, "duplicate city hall request rejected")
 check(not m.pilot_state.civic_activate("oren", State.CIVIC_SOURCE, State.CIVIC_SOURCE, true, true), "duplicate Oren activation rejected")
 check(m.pilot_state.state.revision == 1 and m.pilot_state.state.log.size() == 2, "no duplicate logs or revisions")

 # Close Ayuntamiento via touch on close button.
 var p_close: Vector2 = m.city_hall_ui.close_button.get_global_rect().get_center()
 touch(42, p_close, true)
 touch(42, p_close, false)
 await frames(4)
 check(not m.city_hall_ui.opened, "City Hall closed via touch")
 check(m.touch_hud.visible and m.quality.panel.visible and m.phone.open_button.visible, "HUD restored after closing City Hall")

 # Confirm Oren physically responds to the City Hall request and reaches hauling.
 var hauled := false
 for i in range(320):
  await physics_frame
  if m.pilot_state.civic_snapshot().stage == "hauling":
   hauled = true
   break
 check(hauled, "Oren physically picked up 3 units after City Hall request")
 await frames(35)
 check(m.civic_workers.oren.horizontal().distance_to(State.CIVIC_SOURCE) > 0.45, "Oren physically hauling")

 # Save and reload into a fresh world; verify exact persistence and zero duplication.
 var saved_state: Dictionary = m.pilot_state.state.duplicate(true)
 var saved_bytes := FileAccess.get_file_as_bytes(path)
 root.remove_child(m)
 m.free()
 await load_world(path)
 check(m.pilot_state.state == saved_state, "reloaded state exact match")
 check(FileAccess.get_file_as_bytes(path) == saved_bytes, "reloaded bytes exact match")
 check(m.pilot_state.state.schema_version == 11 and m.pilot_state.state.revision == 1 and m.pilot_state.state.credits == 180, "no duplication after reload")

 # Verify Oren continues and finishes depositing to stocked after reload.
 var stocked := false
 for i in range(1600):
  await physics_frame
  if m.pilot_state.civic_snapshot().stage == "stocked":
   stocked = true
   break
 check(stocked, "Oren reached depot stocked after reload")
 check(m.pilot_state.civic_snapshot().stock == 3 and m.pilot_state.state.credits == 180 and m.pilot_state.state.xp == 0, "finite 3-unit conservation after reload")

 print("PASS city_hall_smoke: walked %.2fm, desk %d tris, Elena %d tris/%d mats, Oren hauled & stocked across reload" % [walked, m.city_hall.desk_triangles, m.city_hall.officer_triangles, m.city_hall.officer_materials])
 root.remove_child(m)
 m.free()
 for suffix in ["", ".bak"]:
  DirAccess.remove_absolute(path + suffix)
 quit(0)
