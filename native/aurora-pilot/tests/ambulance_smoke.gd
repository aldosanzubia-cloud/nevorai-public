extends SceneTree
## Regression suite for Aurora Clinic Ambulance service:
## - Futuristic vehicle geometry, near/far LOD switching, zero extra lights/shadows
## - Real phone touch dispatch, physical route from clinic bay to safe stop
## - Wheel rotation, alternating emergency beacons, procedural siren & mute respect
## - Coordinated Nara + existing health recovery (zero duplicated rewards/credits)
## - Duplicate suppression, en-route cancellation, storm compatibility, save reload
const Ambulance = preload("res://scripts/aurora_ambulance.gd")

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

func step_frame():
 var old_amb: Vector3 = m.ambulance.position
 await physics_frame
 var step: float = m.ambulance.position.distance_to(old_amb)
 check(step < 0.28 and m.ambulance.position.y > -1.0 and m.recovery_count == 0, "continuous grounded ambulance motion, no teleport: " + str(step))

func frames(n: int):
 for i in range(n):
  await step_frame()

func walk(dir: Vector2, stop: Callable, limit := 1400):
 var h: Control = m.touch_hud
 var p: Vector2 = h.safe_rect.position + h.safe_rect.size * Vector2(0.20, 0.82)
 var r: Vector2 = dir * 70.0 * h.scale_ui
 touch(18, p, true)
 drag(18, p + r, r)
 check(m.move_id == 18, "touch joystick active")
 var got := false
 var last: Vector3 = m.avatar.position
 for i in range(limit):
  await step_frame()
  var s: float = last.distance_to(m.avatar.position)
  check(s < 0.30 and m.recovery_count == 0, "continuous player walk")
  walked += s
  last = m.avatar.position
  if stop.call():
   got = true
   break
 touch(18, p + r, false)
 await frames(12)
 check(got and m.avatar.is_on_floor(), "walk milestone failed at " + str(m.avatar.position))

func walk_x(x: float):
 var more: bool = x > m.avatar.position.x
 await walk(Vector2(0, -1 if more else 1), func(): return m.avatar.position.x >= x if more else m.avatar.position.x <= x)

func walk_z(z: float):
 var more: bool = z > m.avatar.position.z
 await walk(Vector2(1 if more else -1, 0), func(): return m.avatar.position.z >= z if more else m.avatar.position.z <= z)

func wait_until(cond: Callable, limit: int, label: String):
 for i in range(limit):
  await step_frame()
  if cond.call():
   return
 check(false, "timeout waiting for " + label + " (amb=" + m.ambulance.phase + " at " + str(m.ambulance.position) + ", nara=" + m.emergency.phase + ")")

func load_world(path: String):
 m = load("res://main.tscn").instantiate()
 m.local_save_test_path = path
 root.add_child(m)
 await frames(35)

func run():
 var path := "user://ambulance_smoke_" + str(Time.get_ticks_usec()) + ".save"
 await load_world(path)
 var amb = m.ambulance
 var medic = m.emergency
 check(is_instance_valid(amb) and is_instance_valid(medic) and medic.ambulance == amb, "ambulance wired to emergency")
 check(is_instance_valid(m.bank) and is_instance_valid(m.city_hall), "bank and city hall preserved")

 # 1. Geometry, Compatibility rendering budget, and procedural siren contract.
 check(amb.near_triangles == 708 and amb.far_triangles == 300 and amb.model_surfaces == 8, "exact ambulance LOD budgets: %d/%d/%d" % [amb.near_triangles, amb.far_triangles, amb.model_surfaces])
 check(amb.far_triangles < amb.near_triangles * 0.5, "meaningful far LOD reduction")
 check(amb.side_signs.size() == 2 and amb.side_signs[0].billboard == BaseMaterial3D.BILLBOARD_DISABLED, "non-billboard side badges")
 check(is_instance_valid(amb.siren_stream) and amb.siren_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and amb.siren_stream.data.size() > 30000, "original procedural looping siren")
 for node in amb.find_children("*", "", true, false):
  check(not (node is Light3D), "no dynamic Light3D in ambulance")
  if node is GeometryInstance3D:
   check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow caster in ambulance")
 check(amb.phase == "idle" and amb.horizontal().distance_to(Ambulance.HOME) < 0.25 and amb.is_on_floor(), "grounded at clinic bay")

 # 2. Verify explicit LOD selection in Ahorro (far) vs Alto (near).
 m.quality.set_mode(0, false)
 await process_frame
 await process_frame
 check(amb.far_lod_active and amb.selected_triangles == 300, "far LOD active at spawn in Ahorro mode")
 m.quality.set_mode(2, false)
 await process_frame
 await process_frame
 check(not amb.far_lod_active and amb.selected_triangles == 708, "near LOD restored in Alto mode")

 # 3. Induce real fatigue in state layer (same existing health ledger, 0 credits altered).
 var credits0: int = m.pilot_state.state.credits
 check(m.pilot_state.health_exposure("player", 150.0, 0.9, true, false), "real fatigue episode recorded")
 check(m.pilot_state.health_condition("player") == "fatigued" and m.pilot_state.state.credits == credits0, "fatigued without credit side effect")

 # 4. Walk via touch joystick to Clinic medical rendezvous (2.7, 31.5) during rain.
 m.weather.elapsed = 36.0
 m.weather.apply_phase(36.0)
 m.weather.set_process(false)
 await walk_x(2.7)
 await walk_z(31.5)

 # 5. Open in-game phone via real touch and dispatch medical assistance.
 tap(21, m.phone.open_button)
 await frames(3)
 check(m.phone.opened and not m.phone.medical_button.disabled, "phone opened for dispatch")
 tap(22, m.phone.medical_button)
 await frames(4)
 check(medic.phase == "responding" and amb.phase == "responding", "coordinated ambulance + Nara dispatch")
 check("Ambulancia" in m.phone.status.text and "Clínica" in m.phone.status.text, "Spanish phone alert: " + m.phone.status.text)
 check(amb.siren_active and amb.siren_activations == 1, "procedural siren activated")

 # Duplicate dispatch strictly rejected while active.
 check("activo" in medic.dispatch() and medic.dispatch_count == 1 and amb.dispatch_count == 1, "duplicate dispatch blocked")

 # Verify siren respects global audio mute (mode 0) and restores on mode 2.
 m.audio.set_mode(0, false)
 await frames(2)
 check(amb.siren_player.volume_db <= -75.0, "siren respects audio mute")
 m.audio.set_mode(2, false)
 await frames(2)
 check(amb.siren_player.volume_db > -25.0, "siren restores gain on normal audio")

 # Close phone and wait for both ambulance and Nara to arrive at safe stops.
 tap(23, m.phone.close_button)
 await frames(3)
 check(not m.phone.opened, "phone closed cleanly")
 await wait_until(func(): return amb.phase == "waiting" and medic.phase == "waiting", 1200, "clinic arrival")
 check(amb.arrivals == 1 and amb.horizontal().distance_to(Ambulance.CLINIC_STOP) < 0.35, "ambulance arrived at safe clinic stop")
 check(amb.position.z > 32.0, "ambulance parked clear of crosswalk")
 check(amb.wheel_spin > 10.0 and amb.beacon_flashes >= 2 and amb.traveled > 10.0, "wheels spun, beacons flashed, real distance traveled")
 check(not amb.siren_active, "siren silenced upon arrival")

 # Accept real health recovery via existing contextual offer_btn ("Recibir auxilio").
 check(m.offer_btn.visible and m.offer_btn.text == "Recibir auxilio", "contextual aid button: " + str(m.offer_btn.text))
 tap(24, m.offer_btn)
 await frames(4)
 check(m.pilot_state.health_condition("player") == "well" and m.pilot_state.health_snapshot("player").vitality == 100, "health restored via existing ledger")
 check(m.pilot_state.health_snapshot("player").treatments == 1, "exactly one treatment")
 check(m.pilot_state.state.credits == credits0 and m.pilot_state.state.xp == 0 and m.pilot_state.state.revision == 0, "no duplicate rewards or money")
 check(amb.phase == "returning" and medic.phase == "returning", "coordinated return after aid")
 await wait_until(func(): return amb.phase == "idle" and medic.phase == "idle", 1200, "return to clinic bay")
 check(amb.horizontal().distance_to(Ambulance.HOME) < 0.35, "ambulance returned to clinic bay")

 # 6. Walk to Paseo Sur (0.0, 41.0), dispatch via phone, then cancel en route.
 await walk_x(0.0)
 await walk_z(41.0)
 tap(25, m.phone.open_button)
 await frames(3)
 tap(26, m.phone.medical_button)
 await frames(45)
 check(amb.phase == "responding" and amb.siren_active and amb.dispatch_count == 2, "second dispatch active en route")
 check(m.phone.cancel_available and not m.phone.security_button.disabled, "cancel button active in phone")
 tap(27, m.phone.security_button)
 await frames(4)
 check("cancelado" in m.phone.status.text and amb.phase == "returning" and medic.phase == "returning", "cancellation routed both back")
 check(amb.cancel_count == 1 and not amb.siren_active, "cancel silenced siren")
 tap(28, m.phone.close_button)
 await wait_until(func(): return amb.phase == "idle" and medic.phase == "idle", 1200, "cancel return to clinic bay")
 check(m.pilot_state.health_snapshot("player").treatments == 1 and m.pilot_state.state.credits == credits0, "cancel granted no fake treatment or credits")

 # 7. Verify save persistence and clean reload.
 var amb_traveled: float = amb.traveled
 var amb_flashes: int = amb.beacon_flashes
 var amb_siren: int = amb.siren_activations
 var saved_state: Dictionary = m.pilot_state.state.duplicate(true)
 var saved_bytes := FileAccess.get_file_as_bytes(path)
 root.remove_child(m)
 m.free()
 await load_world(path)
 check(m.pilot_state.state == saved_state and FileAccess.get_file_as_bytes(path) == saved_bytes, "save preserved exact across reload")
 check(m.ambulance.phase == "idle" and m.ambulance.horizontal().distance_to(Ambulance.HOME) < 0.35, "ambulance boots cleanly at bay after reload")

 print("PASS ambulance_smoke: walked %.2fm, near %d / far %d tris (%d surfs), traveled %.2fm, flashes %d, siren %d, cancel & reload exact" % [walked, m.ambulance.near_triangles, m.ambulance.far_triangles, m.ambulance.model_surfaces, amb_traveled, amb_flashes, amb_siren])
 root.remove_child(m)
 m.free()
 for suffix in ["", ".bak"]:
  DirAccess.remove_absolute(path + suffix)
 quit(0)
