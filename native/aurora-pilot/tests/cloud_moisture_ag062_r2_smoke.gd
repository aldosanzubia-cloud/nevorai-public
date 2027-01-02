extends SceneTree
## AG-062-CIELO R2 verification test at 30/60 Hz:
## - Watertight closed zenith pole (0.0m gap), 360 tris / 1 surface, 0 rebuilds.
## - Integer-periodic 360 deg UV & textureLod (no az*1.5 seam), 0/1/3 shader taps.
## - Exact Ahorro (0) V78 baseline parity (sky, ambient, sun, road, sw_override=false, puddles).
## - Independent wet->dry transition at t=66s, 77.5s, 78->0 restoration.
## - Strict <=5 Hz scheduled updates in every 1.0s window (separate from profile refreshes).
## - Menu + Focus suspension in BOTH orders, crossing 30s/43s discharges (0 replay, 0 stuck pulse).
## - Real touch walk into/out of physical shelter during storm + V77/V78 tornado wind compatibility.

var hz: int = 60
var checks: int = 0
var failures: int = 0
var m: Node
var host: Node
var save_path: String = ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		hz = clampi(int(args[0]), 30, 60)
	Engine.physics_ticks_per_second = hz
	save_path = "user://ag062_r2_smoke_%d_%d.save" % [hz, Time.get_ticks_usec()]
	call_deferred("_run")


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		push_error("FAIL [%dHz]: %s" % [hz, msg])


func tick(n: int = 1) -> void:
	for _i in range(n):
		await physics_frame


func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func touch(pos: Vector2, pressed: bool, idx: int = 41) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	root.push_input(e, true)


func tap(btn: Button) -> void:
	ok(is_instance_valid(btn) and btn.is_visible_in_tree() and not btn.disabled, "visible enabled button: " + (btn.name if is_instance_valid(btn) else "null"))
	var c := btn.get_global_rect().get_center()
	touch(c, true, 42)
	await tick(1)
	touch(c, false, 42)
	await tick(3)


func walk_to(target: Vector2) -> void:
	var hud = m.touch_hud
	var anchor: Vector2 = hud.safe_rect.position + Vector2(0.18, 0.84) * hud.safe_rect.size
	var prev := Vector2.ZERO
	touch(anchor, true, 41)
	for _step in range(hz * 22):
		var delta := target - flat(m.avatar.position)
		if delta.length() < 0.16:
			break
		var direction := Vector3(delta.x, 0.0, delta.y).rotated(Vector3.UP, -m.camera_rig.smoothed_yaw)
		var d: Vector2 = flat(direction).normalized() * 68.0 * hud.scale_ui * clampf(delta.length() * 1.55, 0.42, 1.0)
		var ev := InputEventScreenDrag.new()
		ev.index = 41
		ev.position = anchor + d
		ev.relative = d - prev
		root.push_input(ev, true)
		prev = d
		await tick(1)
		ok(m.move_id == 41 and m.recovery_count == 0 and m.avatar.position.is_finite(), "real touch joystick step without recovery")
	touch(anchor + prev, false, 41)
	await tick(ceili(hz * 0.35))
	ok(flat(m.avatar.position).distance_to(target) < 0.45 and m.avatar.is_on_floor(), "walked to " + str(target) + " actual " + str(m.avatar.position))


func _verify_mesh_and_shaders(w: Node, q: Node) -> void:
	var c: Node3D = w.cloud_canopy
	ok(is_instance_valid(c), "cloud canopy mounted")
	ok(c.triangles == 360 and c.triangles <= 600 and c.surfaces == 1 and c.surfaces <= 2, "exact 360 tris / 1 surface within 600/2 cap")
	ok(c.mesh_rebuild_count == 1, "dome mesh built once")
	ok(is_equal_approx(c.zenith_gap_meters, 0.0), "zero zenith pole hole")
	ok(c.find_children("*", "CollisionObject3D", true, false).is_empty(), "zero colliders on canopy")
	ok(c.find_children("*", "Light3D", true, false).is_empty(), "zero extra lights on canopy")
	ok(c.dome_mesh_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow casting on canopy")

	# Inspect actual dome vertex array to prove watertight apex closure
	var arr: Array = c.dome_mesh_node.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	ok(verts.size() == 360 * 3, "exact 360 triangles in vertex buffer")
	var apex_hits := 0
	var max_y := -INF
	for v in verts:
		max_y = maxf(max_y, v.y)
		if v.distance_to(Vector3(0.0, c.DOME_RADIUS, 0.0)) < 0.0001:
			apex_hits += 1
	ok(apex_hits == c.SEGMENTS and is_equal_approx(max_y, c.DOME_RADIUS), "watertight zenith pole fan closed to exact apex")

	# Verify integer-periodic azimuth and distinct 1-tap vs 3-tap shader sources
	var eq_code: String = c.EQUIL_SHADER_CODE
	var hi_code: String = c.ALTO_SHADER_CODE
	ok(not ("* 1.5" in eq_code) and not ("* 1.5" in hi_code), "no non-integer 1.5 azimuth multiplier")
	ok("textureLod(" in eq_code and "textureLod(" in hi_code, "branch-cut seam-free textureLod sampling")
	ok("az * 2.0" in hi_code and eq_code.count("textureLod(") == 1 and hi_code.count("textureLod(") == 3, "true 1-tap Equilibrado vs 3-tap Alto shader")

	# Verify mode switching tap counts and active geometry
	q.set_mode(0, false)
	ok(c.active_triangles == 0 and c.active_surfaces == 0 and c.active_texture_reads_per_fragment == 0 and not c.dome_mesh_node.visible, "Ahorro disables canopy completely")
	q.set_mode(1, false)
	ok(c.active_triangles == 360 and c.active_surfaces == 1 and c.active_texture_reads_per_fragment == 1 and c.dome_mesh_node.visible, "Equilibrado uses 1-tap shader")
	q.set_mode(2, false)
	ok(c.active_triangles == 360 and c.active_surfaces == 1 and c.active_texture_reads_per_fragment == 3 and c.dome_mesh_node.visible, "Alto uses 3-tap shader")
	ok(c.mesh_rebuild_count == 1, "mode switches never rebuild dome mesh")


func _verify_ahorro_v78_parity(w: Node, q: Node) -> void:
	var e: Environment = m.district_environment
	var s: ProceduralSkyMaterial = e.sky.sky_material as ProceduralSkyMaterial
	var ctx: Node = m.world.get_node("OriginalWorldContext")
	var sw: MeshInstance3D = ctx.get_node("Context_paving_1_0") as MeshInstance3D
	var road0: StandardMaterial3D = w._surfaces[0].mat
	var dry_road: Color = w._surfaces[0].dry_color
	var pm: StandardMaterial3D = w._puddle_material

	q.set_mode(0, false)
	for t in [4.0, 17.5, 38.0, 66.0, 77.5, 78.0]:
		w.elapsed = t
		w.apply_phase(t)
		var ph: float = fposmod(t, 78.0)
		var g: float = smoothstep(10.0, 22.0, ph) * (1.0 - smoothstep(49.0, 66.0, ph))
		var wet: float = smoothstep(20.0, 37.0, ph) * (1.0 - smoothstep(57.0, 78.0, ph))
		var exp_top := Color(0.19, 0.36, 0.55).lerp(Color(0.22, 0.28, 0.34), g)
		var exp_hor := Color(0.72, 0.83, 0.82).lerp(Color(0.48, 0.55, 0.61), g)
		var exp_amb_base := Color(0.73, 0.81, 0.92).lerp(Color(0.68, 0.70, 0.73), g)
		var exp_amb := exp_amb_base.lerp(exp_hor.lightened(0.18), 0.24)
		var exp_sun := Color(1.0, 0.92, 0.79).lerp(Color(0.83, 0.86, 0.89), g)
		var exp_road := dry_road.lerp(Color(dry_road.r * 0.53, dry_road.g * 0.58, dry_road.b * 0.65, dry_road.a), wet)
		var exp_pud_a := smoothstep(0.22, 0.92, wet) * 0.36
		ok(s.sky_top_color.is_equal_approx(exp_top), "Ahorro exact V78 sky_top at t=" + str(t))
		ok(s.sky_horizon_color.is_equal_approx(exp_hor), "Ahorro exact V78 sky_horizon at t=" + str(t))
		ok(is_equal_approx(s.sky_curve, 0.15), "Ahorro exact V78 sky_curve=0.15 at t=" + str(t))
		ok(e.ambient_light_color.is_equal_approx(exp_amb), "Ahorro exact V78 ambient at t=" + str(t))
		ok(w._sun.light_color.is_equal_approx(exp_sun), "Ahorro exact V78 sun color at t=" + str(t))
		ok(road0.albedo_color.is_equal_approx(exp_road), "Ahorro exact V78 road albedo at t=" + str(t))
		ok(sw.get_surface_override_material(0) == null, "Ahorro never overrides sidewalk material at t=" + str(t))
		ok(is_equal_approx(pm.roughness, 0.25) and is_equal_approx(pm.metallic_specular, 0.50), "Ahorro exact V78 puddle roughness/spec at t=" + str(t))
		ok(is_equal_approx(pm.albedo_color.a, exp_pud_a) and w._puddles.visible == (exp_pud_a > 0.008), "Ahorro exact V78 puddle alpha/vis at t=" + str(t))
		ok(w.cloud_canopy.active_triangles == 0 and not w.cloud_canopy.dome_mesh_node.visible, "Ahorro keeps canopy off at t=" + str(t))


func _verify_wet_dry_independent(w: Node, q: Node) -> void:
	var e: Environment = m.district_environment
	var s: ProceduralSkyMaterial = e.sky.sky_material as ProceduralSkyMaterial
	var ctx: Node = m.world.get_node("OriginalWorldContext")
	var sw: MeshInstance3D = ctx.get_node("Context_paving_1_0") as MeshInstance3D
	var pm: StandardMaterial3D = w._puddle_material

	for mode in [1, 2]:
		q.set_mode(mode, false)
		w.apply_phase(0.0)
		var clear_top: Color = s.sky_top_color
		var clear_hor: Color = s.sky_horizon_color
		var clear_amb: Color = e.ambient_light_color
		var clear_sun: Color = w._sun.light_color
		ok(sw.get_surface_override_material(0) == null and not w._puddles.visible, "clear dry starts with null sidewalk override")

		# Independent wet->dry phase t=66.0s: gloom=0, rain=0, wetness~0.606
		w.apply_phase(66.0)
		ok(is_equal_approx(w.rain_strength, 0.0) and w.wetness > 0.55 and w.weather_name == "Secándose", "t=66s independent wet->dry state")
		ok(sw.get_surface_override_material(0) != null, "wet sidewalk override active at t=66s in mode " + str(mode))
		var sw_mat := sw.get_surface_override_material(0) as StandardMaterial3D
		ok(sw_mat.roughness < 0.65 and pm.roughness < 0.22 and pm.metallic_specular > 0.58 and w._puddles.visible, "t=66s wet sheen on sidewalks and puddles")
		ok(s.sky_horizon_color.r > clear_hor.r + 0.015, "t=66s post-storm copper clearing glow visible")
		ok(s.sky_cover_modulate.is_equal_approx(Color(0.70, 0.75, 0.82, 0.42)), "t=66s sky_cover_modulate contract intact")

		# Near dry t=77.5s
		w.apply_phase(77.5)
		ok(w.wetness > 0.0 and w.wetness < 0.01 and not w._puddles.visible, "t=77.5s near dry without puddles")

		# Exact 78->0 restoration
		w.apply_phase(78.0)
		ok(is_equal_approx(w.wetness, 0.0) and sw.get_surface_override_material(0) == null and not w._puddles.visible, "t=78->0 restores dry sidewalks and hides puddles")
		ok(s.sky_top_color.is_equal_approx(clear_top) and s.sky_horizon_color.is_equal_approx(clear_hor) and is_equal_approx(s.sky_curve, 0.15), "t=78->0 restores exact clear sky")
		ok(e.ambient_light_color.is_equal_approx(clear_amb) and w._sun.light_color.is_equal_approx(clear_sun), "t=78->0 restores exact ambient and sun")


func _verify_throttling_and_suspension(w: Node, q: Node) -> void:
	q.set_mode(2, false)
	q.set_menu_open(false)
	w.set_process(true)
	w.elapsed = 14.0
	w.apply_phase(14.0)
	await tick(2)

	# 4-second live window throttling check: <=5 scheduled updates in every 1.0s window
	w.reset_update_counters()
	for _i in range(hz * 4):
		await tick(1)
	ok(w.max_scheduled_updates_in_1s <= 5, "strict <=5 scheduled updates per 1s window: got " + str(w.max_scheduled_updates_in_1s))
	ok(w.scheduled_atmo_updates >= 12 and w.scheduled_atmo_updates <= 20, "live scheduled updates active in 4s: " + str(w.scheduled_atmo_updates))
	ok(w.profile_refresh_updates == 0, "no spurious profile refreshes during steady run")
	ok(w.cloud_canopy.mesh_rebuild_count == 1, "zero per-frame mesh rebuilds during live run")

	# Repeated quality switching 0<->1<->2 updates profile_refresh_updates separately
	var sched_before: int = w.scheduled_atmo_updates
	for mode in [0, 1, 2, 0, 2]:
		q.set_mode(mode, false)
	ok(w.profile_refresh_updates >= 5 and w.scheduled_atmo_updates == sched_before, "profile toggles tracked separately from scheduled updates")
	ok(w.cloud_canopy.mesh_rebuild_count == 1, "quality toggles never rebuild mesh")

	# ORDER A: open menu -> FOCUS_OUT -> cross 30.0s -> FOCUS_IN while menu STILL OPEN -> stay frozen -> close menu
	w.elapsed = 29.7
	w.apply_phase(29.7)
	w._last_storm_time = 29.7
	var bolts_before: int = w._thunder_event_count
	await tap(q.menu_button)
	ok(q.menu_open and w.is_presentation_suspended() and w.cloud_canopy.suspended and w.ripples_suspended, "Order A: menu open suspends presentation")
	var drift_frozen: float = w.cloud_canopy.drift_phase
	var sched_frozen: int = w.scheduled_atmo_updates
	w._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await tick(ceili(hz * 0.6))
	w._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await tick(hz)
	ok(q.menu_open and w.is_presentation_suspended() and w.cloud_canopy.suspended and w.ripples_suspended, "Order A: FOCUS_IN while menu open MUST stay frozen")
	ok(w.scheduled_atmo_updates == sched_frozen and is_equal_approx(w.cloud_canopy.drift_phase, drift_frozen), "Order A: zero scheduled updates or drift while menu still open")
	ok(w._thunder_event_count == bolts_before and not w._bolt.visible and is_equal_approx(w._light_pulse, 0.0), "Order A: crossing 30s while suspended triggers zero bolt/pulse")
	await tap(q.menu_button)
	ok(not q.menu_open and not w.is_presentation_suspended() and not w.cloud_canopy.suspended, "Order A: closing menu resumes cleanly")
	await tick(ceili(hz * 0.4))
	ok(w._thunder_event_count == bolts_before and not w._bolt.visible and is_equal_approx(w._sun.light_energy, w.OVERCAST_SUN_ENERGY), "Order A: no replayed discharge or stuck sun pulse on resume")

	# ORDER B: FOCUS_OUT -> open menu -> close menu while STILL UNFOCUSED -> cross 43.0s -> stay frozen -> FOCUS_IN
	w.elapsed = 42.7
	w.apply_phase(42.7)
	w._last_storm_time = 42.7
	bolts_before = w._thunder_event_count
	w._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(w.is_presentation_suspended() and w.cloud_canopy.suspended, "Order B: FOCUS_OUT suspends presentation")
	q.set_menu_open(true)
	q.set_menu_open(false)
	sched_frozen = w.scheduled_atmo_updates
	drift_frozen = w.cloud_canopy.drift_phase
	await tick(hz)
	ok(not q.menu_open and w.is_presentation_suspended() and w.cloud_canopy.suspended and w.ripples_suspended, "Order B: closing menu while unfocused MUST stay frozen")
	ok(w.scheduled_atmo_updates == sched_frozen and is_equal_approx(w.cloud_canopy.drift_phase, drift_frozen), "Order B: zero scheduled updates or drift while still unfocused")
	ok(w._thunder_event_count == bolts_before and not w._bolt.visible and is_equal_approx(w._light_pulse, 0.0), "Order B: crossing 43s while unfocused triggers zero bolt/pulse")
	w._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	ok(not w.is_presentation_suspended() and not w.cloud_canopy.suspended, "Order B: FOCUS_IN resumes cleanly")
	await tick(ceili(hz * 0.4))
	ok(w._thunder_event_count == bolts_before and not w._bolt.visible and is_equal_approx(w._sun.light_energy, w.OVERCAST_SUN_ENERGY), "Order B: no replayed discharge or stuck sun pulse on resume")


func _verify_tornado_and_shelter(w: Node, q: Node) -> void:
	# V77/V78 Tornado compatibility: BASE_RAIN_DIR, set_tornado_wind, foliage_wind, pause, cancel & restore
	ok(is_instance_valid(m.tornado), "V77/V78 tornado system mounted")
	w.set_process(false)
	w.elapsed = 38.0
	w.apply_phase(38.0)
	ok(w._rain.direction.is_equal_approx(w.BASE_RAIN_DIR) and w.tornado_local_wind == Vector2.ZERO, "initial base rain direction")
	var base_foliage: float = w.foliage_wind().length()
	w.set_tornado_wind(Vector2(0.75, -0.45))
	ok(w.tornado_local_wind.length() > 0.5 and not w._rain.direction.is_equal_approx(w.BASE_RAIN_DIR), "set_tornado_wind steers rain direction")
	ok(w.foliage_wind().length() > base_foliage + 0.10, "foliage_wind includes tornado_local_wind contribution")
	# Invalid NaN/INF vector rejected safely to Vector2.ZERO
	w.set_tornado_wind(Vector2(NAN, INF))
	ok(w.tornado_local_wind == Vector2.ZERO and w._rain.direction.is_equal_approx(w.BASE_RAIN_DIR), "non-finite tornado wind restores exact BASE_RAIN_DIR")
	# Reapply then pause via settings menu and clear
	w.set_tornado_wind(Vector2(-0.6, 0.5))
	ok(w.tornado_local_wind.length() > 0.5, "reapplied tornado wind active")
	await tap(q.menu_button)
	await tick(3)
	ok(m.tornado.paused_for_priority and w.is_presentation_suspended(), "settings menu pauses both tornado and weather presentation")
	w.set_tornado_wind(Vector2.ZERO)
	await tap(q.menu_button)
	ok(w.tornado_local_wind == Vector2.ZERO and w._rain.direction.is_equal_approx(w.BASE_RAIN_DIR), "tornado wind cleared and BASE_RAIN_DIR restored")

	# Real touch walk into/out of physical shelter during peak storm (t=38.0)
	q.set_mode(2, false)
	w.set_process(true)
	w.elapsed = 38.0
	w.apply_phase(38.0)
	var before_state: Dictionary = m.pilot_state.state.duplicate(true)
	m.avatar.position = Vector3(3.6, 0.25, 25.4)
	m.avatar.velocity = Vector3.ZERO
	await tick(6)
	ok(not w._inside_market and w._rain.visible, "outside market in storm: rain visible")
	await walk_to(Vector2(8.2, 25.4))
	await tick(4)
	ok(w._inside_market and not w._rain.visible and not w._rain.emitting, "inside market shelter: rain stopped")
	await walk_to(Vector2(3.6, 25.4))
	await tick(4)
	ok(not w._inside_market and w._rain.visible, "back outside market: rain active again")
	ok(m.credits == 180 and m.receipts == 0 and before_state.credits == m.pilot_state.state.credits, "no economy/save mutation")


func _run() -> void:
	var startup: String = ProjectSettings.get_setting("application/run/main_scene")
	host = load(startup).instantiate()
	host.local_save_test_path = save_path
	root.add_child(host)
	await tick(hz)
	m = host.aurora
	ok(is_instance_valid(m) and is_instance_valid(m.weather) and is_instance_valid(m.quality), "aurora main, weather, quality ready")

	var w: Node = m.weather
	var q: Node = m.quality
	w.set_process(false)

	_verify_mesh_and_shaders(w, q)
	_verify_ahorro_v78_parity(w, q)
	_verify_wet_dry_independent(w, q)
	await _verify_throttling_and_suspension(w, q)
	await _verify_tornado_and_shelter(w, q)

	print("%s AG-062-CIELO R2 smoke %dHz (%d checks, %d failures, max_sched_1s=%d, tris=%d, surfs=%d)" % [
		"PASS" if failures == 0 else "FAIL",
		hz, checks, failures,
		w.max_scheduled_updates_in_1s,
		w.cloud_canopy.triangles,
		w.cloud_canopy.surfaces,
	])
	root.remove_child(host)
	host.free()
	for suffix in ["", ".bak"]:
		var f := ProjectSettings.globalize_path(save_path + suffix)
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	quit(0 if failures == 0 else 1)
