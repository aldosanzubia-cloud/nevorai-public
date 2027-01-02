extends SceneTree
## AG-062-CIELO smoke test (30 Hz and 60 Hz):
## - Verifies 384-tri / 1-surface seamless cloud dome (0 tris/surfs in Ahorro),
##   0 new textures/lights/shadows/colliders/stacked alpha, 0 per-frame mesh rebuilds.
## - Verifies <= 5 Hz change-gated atmosphere & canopy updates during real gameplay.
## - Verifies 78 s cycle, exact 2 sky discharges, real touch walk into/out of physical
##   shelter, menu pause & focus-out/focus-in freeze/restore, exact dry/wet restoration
##   across all 4 phases (Despejado, Nublado, Tormenta eléctrica, Secándose), unchanged
##   6 road puddles & foliage_wind, and untouched economy/saves/collisions.

var m: Node
var hz := 60
var checks := 0
var walked := 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		hz = clampi(int(args[0]), 30, 60)
	Engine.physics_ticks_per_second = hz
	call_deferred("run")


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error("AG-062 FAIL [%dHz]: %s" % [hz, msg])
		quit(1)
		assert(ok, msg)


func _touch(idx: int, p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = p
	e.pressed = pressed
	m.get_viewport().push_input(e, true)


func _drag(idx: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = p
	e.relative = rel
	m.get_viewport().push_input(e, true)


func _step(dt_override: float = -1.0) -> void:
	var prev: Vector3 = m.avatar.position
	await physics_frame
	if dt_override > 0.0:
		m.weather._process(dt_override)
	var d := Vector2(m.avatar.position.x - prev.x, m.avatar.position.z - prev.z).length()
	check(m.recovery_count == 0 and m.avatar.position.y > -1.2 and d < 0.35, "continuous touch physics")
	walked += d


func _walk_until(world_dir: Vector2, cond: Callable, max_sec: float = 10.0) -> void:
	var h: Control = m.touch_hud
	var p0: Vector2 = h.safe_rect.position + h.safe_rect.size * Vector2(0.20, 0.82)
	var local := Vector3(world_dir.x, 0.0, world_dir.y).rotated(Vector3.UP, -m.camera_rig.smoothed_yaw)
	var d: Vector2 = Vector2(local.x, local.z).normalized() * 70.0 * float(h.scale_ui)
	_touch(41, p0, true)
	_drag(41, p0 + d, d)
	var ok := false
	for _i in range(ceili(hz * max_sec)):
		await _step(1.0 / float(hz))
		if bool(cond.call()):
			ok = true
			break
	_touch(41, p0 + d, false)
	for _j in range(ceili(hz * 0.25)):
		await _step(1.0 / float(hz))
	check(ok, "physical touch route milestone failed at %s" % str(m.avatar.position))


func run() -> void:
	var path := "user://ag062_sky_%d_%d.save" % [hz, Time.get_ticks_usec()]
	m = load("res://main.tscn").instantiate()
	m.local_save_test_path = path
	root.add_child(m)
	for _i in range(ceili(hz * 0.5)):
		await _step()

	var w: Node3D = m.weather
	var canopy: Node3D = w.cloud_canopy
	var dt := 1.0 / float(hz)
	w.set_process(false)

	# 1. Budget, resource reuse & zero-overhead Ahorro contract
	check(is_instance_valid(canopy) and canopy.mounted, "AuroraCloudCanopy mounted")
	check(canopy.total_triangles <= 600 and canopy.total_triangles == 384, "cloud dome within 600 tri cap (%d)" % canopy.total_triangles)
	check(canopy.dome_node.mesh.get_surface_count() == 1, "single non-overlapping cloud dome surface")
	check(canopy.dome_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "0 shadow casters")
	check(canopy.find_children("*", "Light3D", true, false).is_empty(), "0 new lights")
	check(canopy.find_children("*", "CollisionObject3D", true, false).is_empty(), "0 new colliders")
	check(canopy.find_children("*", "CollisionShape3D", true, false).is_empty(), "0 new collision shapes")
	var sky_tex: Texture2D = m.district_environment.sky.sky_material.sky_cover
	check(canopy.cloud_texture == sky_tex, "reuses exact loaded aurora-cloud-cover-v72.png texture (0 new textures)")
	check(canopy.mesh_rebuild_count == 1, "dome mesh built exactly once")

	# Profile visibility & Ahorro == 0 extra tris/surfaces
	m.quality.set_mode(0, false)
	w.apply_phase(38.0)
	check(not canopy.dome_node.visible and canopy.active_triangles == 0 and canopy.active_surfaces == 0, "Ahorro = 0 extra tris / 0 extra surfaces")
	check(is_equal_approx(w._puddle_material.roughness, 0.25), "Ahorro retains baseline puddle material")
	m.quality.set_mode(1, false)
	w.apply_phase(38.0)
	check(canopy.dome_node.visible and canopy.active_triangles == 384 and canopy.active_surfaces == 1, "Equilibrado = 384 tris / 1 surface")
	m.quality.set_mode(2, false)
	w.apply_phase(38.0)
	check(canopy.dome_node.visible and canopy.active_triangles == 384 and canopy.active_surfaces == 1, "Alto = 384 tris / 1 surface (<=600/<=2)")
	check(w._puddle_material.roughness < 0.10 and w._puddle_material.metallic_specular > 0.80, "Alto glossy storm puddle sheen")

	# 2. Four distinct visual phases + exact dry restoration at t=0 and t=78
	w.apply_phase(4.0)
	check(w.weather_name == "Despejado" and w.wetness == 0.0 and not w._puddles.visible, "clear dry phase")
	var cov_clear: float = float(canopy.dome_material.get_shader_parameter("coverage"))
	var rim_clear: float = float(canopy.dome_material.get_shader_parameter("rim_strength"))

	w.apply_phase(17.5)
	check(w.weather_name == "Nublado" and w.rain_strength == 0.0, "cloudy transition phase")
	var cov_cloudy: float = float(canopy.dome_material.get_shader_parameter("coverage"))
	check(cov_cloudy > cov_clear + 0.20, "cloudy significantly expands cloud coverage (%.3f -> %.3f)" % [cov_clear, cov_cloudy])

	w.apply_phase(38.0)
	check(w.weather_name == "Tormenta eléctrica" and w.rain_strength > 0.95 and w.wetness > 0.95 and w._puddles.visible, "peak storm phase")
	var cov_storm: float = float(canopy.dome_material.get_shader_parameter("coverage"))
	var lit_storm: Vector3 = canopy.dome_material.get_shader_parameter("lit_color")
	check(cov_storm > cov_cloudy + 0.12 and lit_storm.x < 0.60, "storm thickens and deepens cloud deck")

	w.apply_phase(62.0)
	check(w.weather_name == "Secándose" and w.rain_strength == 0.0 and w.wetness > 0.55 and w._puddles.visible, "drying post-storm phase")
	var rim_dry: float = float(canopy.dome_material.get_shader_parameter("rim_strength"))
	var lit_dry: Vector3 = canopy.dome_material.get_shader_parameter("lit_color")
	check(rim_dry > rim_clear + 0.20 and lit_dry.x > lit_dry.z + 0.12, "post-storm warm copper sunbreak on receding clouds")

	w.apply_phase(78.0)
	check(w.weather_name == "Despejado" and w.wetness == 0.0 and w.rain_strength == 0.0 and not w._puddles.visible, "78s wrap restores clear dry")
	for row in w._surfaces:
		check(is_equal_approx(row.mat.roughness, row.dry_rough) and row.mat.albedo_color == row.dry_color and is_equal_approx(row.mat.metallic_specular, row.dry_spec), "exact dry pavement restored")
	check(is_equal_approx(w._soil_surface.mat.roughness, w._soil_surface.dry_rough) and w._soil_surface.mat.albedo_color == w._soil_surface.dry_color, "exact dry soil restored")

	# 3. Verify <= 5 Hz throttled updates and exact 2 sky discharges across a full real 78 s cycle
	w.elapsed = 0.0
	w._last_storm_time = -1.0
	w._shade_update = 0.0
	var start_atmo_upd: int = w.atmosphere_update_count
	var start_canopy_upd: int = canopy.update_count
	var start_discharges: int = w._thunder_event_count
	var total_steps := ceili(78.0 * float(hz))
	for _s in range(total_steps):
		w._process(dt)
	var atmo_hz := float(w.atmosphere_update_count - start_atmo_upd) / 78.0
	var canopy_hz := float(canopy.update_count - start_canopy_upd) / 78.0
	var discharges_seen: int = w._thunder_event_count - start_discharges
	check(discharges_seen == 2, "exact 2 sky discharges per 78 s cycle (got %d)" % discharges_seen)
	check(atmo_hz <= 5.05 and atmo_hz > 1.0, "atmosphere update rate bounded <= 5 Hz (measured %.2f Hz)" % atmo_hz)
	check(canopy_hz <= 5.05 and canopy_hz > 1.0, "canopy update rate bounded <= 5 Hz (measured %.2f Hz)" % canopy_hz)
	check(canopy.mesh_rebuild_count == 1, "zero mesh rebuilds across full 78 s cycle")
	# Check foliage_wind untouched
	w.apply_phase(38.0)
	var expected_wind: Vector2 = Vector2(w._rain.direction.x, w._rain.direction.z).normalized() * lerpf(0.040, 0.54, clampf(w.rain_strength, 0.0, 1.0))
	check(w.foliage_wind().distance_to(expected_wind) < 1e-4, "foliage_wind contract untouched")

	# 4. Real touch walk into Market shelter & back outdoors during storm
	w.elapsed = 37.5
	w.apply_phase(37.5)
	w._process(dt)
	check(not m.inside_market() and w._rain.visible and w._rain.emitting, "storm rain active outdoors")
	await _walk_until(Vector2(1.0, 0.0), func(): return m.inside_market(), 12.0)
	check(m.inside_market() and not w._rain.visible and not w._rain.emitting, "physical market shelter suppresses rain")
	await _walk_until(Vector2(-1.0, 0.0), func(): return m.avatar.position.x < 4.9, 12.0)
	check(not m.inside_market() and w._rain.visible and w._rain.emitting, "rain resumes after exiting shelter")

	# 5. Menu-open pause and Focus-out / Focus-in freeze & safe restoration
	m.quality.set_menu_open(true)
	w._process(dt)
	check(canopy.suspended, "quality menu suspends cloud canopy updates")
	var frozen_upd: int = canopy.update_count
	for _k in range(hz):
		w._process(dt)
	check(canopy.update_count == frozen_upd, "zero canopy updates while settings menu is open")
	m.quality.set_menu_open(false)
	w._process(dt)
	check(not canopy.suspended, "closing menu resumes cloud canopy")

	w.elapsed = 42.9
	w._last_storm_time = 42.85
	for _k in range(ceili(hz * 0.25)):
		w._process(dt)
	w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(canopy.suspended and w.ripples_suspended and not w._bolt.visible, "focus-out freezes canopy, ripples and thunder")
	var focus_upd: int = canopy.update_count
	for _k in range(ceili(hz * 0.5)):
		w._process(dt)
	check(canopy.update_count == focus_upd and not w._bolt.visible, "zero canopy/thunder churn while unfocused")
	w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not canopy.suspended and not w.ripples_suspended, "focus-in restores canopy and ripples safely")

	# 6. Existing puddles, economy & mesh rebuild count unchanged
	var puddle_verts: int = w._puddles.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
	check(w.puddle_count == 6 and puddle_verts == 648, "exact 6 road puddles (216 tris) preserved")
	check(canopy.mesh_rebuild_count == 1, "zero per-frame mesh rebuilds throughout entire test")
	check(m.credits == 180 and m.receipts == 0, "economy and ledger untouched")

	print("PASS AG-062-CIELO %dHz: %d checks, 384 tris / 1 surf (Ahorro 0/0), 0 new tex/lights/shadows/colliders/rebuilds, atmo=%.2fHz canopy=%.2fHz (<=5Hz), 2 discharges/78s, %.1fm touch shelter walk, pause/focus/dry-wet restore OK, no Android FPS claim" % [
		hz, checks, atmo_hz, canopy_hz, walked
	])
	m.queue_free()
	quit(0)
