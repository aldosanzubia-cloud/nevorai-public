extends SceneTree
## Independent mobile landscape HUD & touch simulation suite for AuroraPatrolDemo.
## Checks zero global InputMap mutation across repeated scene reopens, safe-area
## layout enclosure / zero overlaps / legible text fit across small horizontal
## sizes, and real InputEventScreenTouch + InputEventScreenDrag via push_input.

var hz: int = 60
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] in ["30", "60"]:
		hz = int(args[0])
	Engine.physics_ticks_per_second = hz
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL [%dHz]: %s" % [hz, msg])


func wait_frames(n: int) -> void:
	for i in range(n):
		await physics_frame


func snapshot_input_map() -> Dictionary:
	var snap: Dictionary = {}
	for act in InputMap.get_actions():
		snap[String(act)] = InputMap.action_get_events(act).size()
	return snap


func push_touch(demo: Node, idx: int, pos: Vector2, pressed: bool, canceled: bool = false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	e.canceled = canceled
	demo.get_viewport().push_input(e, true)


func push_drag(demo: Node, idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = rel
	demo.get_viewport().push_input(e, true)


func tap(demo: Node, idx: int, pos: Vector2) -> void:
	push_touch(demo, idx, pos, true)
	push_touch(demo, idx, pos, false)


func _check_button_text_fits(btn: Button, text_variant: String, v_label: String) -> void:
	var prev_text: String = btn.text
	btn.text = text_variant
	var font: Font = btn.get_theme_font("font")
	var sb: StyleBox = btn.get_theme_stylebox("normal")
	var pad_x: float = sb.get_content_margin(SIDE_LEFT) + sb.get_content_margin(SIDE_RIGHT) if sb != null else 12.0
	var avail: float = btn.size.x - pad_x
	var target: int = roundi(clampf(btn.size.y * 0.28, 12.0, 24.0))
	var chosen: int = 10
	for fs in range(target, 9, -1):
		if font.get_string_size(text_variant, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= avail:
			chosen = fs
			break
	var measured_w: float = font.get_string_size(text_variant, HORIZONTAL_ALIGNMENT_LEFT, -1, chosen).x
	check(measured_w <= avail + 0.5, "button '%s' (%s) fits at %s (w=%.1f avail=%.1f fs=%d)" % [btn.name, text_variant, v_label, measured_w, avail, chosen])
	btn.text = prev_text


func _audit_layout(demo: Node3D, v_size: Vector2, safe: Rect2) -> void:
	demo.apply_layout(v_size, safe)
	await wait_frames(2)
	var lbl: String = "%dx%d safe=%s" % [int(v_size.x), int(v_size.y), str(safe)]
	var padded_safe: Rect2 = safe.grow(0.5)
	var items: Array[Control] = [demo.info_panel]
	for b: Button in demo.tracked_buttons:
		items.append(b)
		check(b.size.y >= 44.0 and b.size.x >= 96.0, "tactile button size %s at %s (%s)" % [b.name, lbl, str(b.size)])

	for item: Control in items:
		var r: Rect2 = item.get_global_rect()
		check(padded_safe.encloses(r), "%s enclosed in safe area at %s (%s)" % [item.name, lbl, str(r)])

	# Zero pairwise overlaps among info_panel and all 7 buttons
	for i in range(items.size()):
		for j in range(i + 1, items.size()):
			var ra: Rect2 = items[i].get_global_rect()
			var rb: Rect2 = items[j].get_global_rect()
			check(not ra.intersects(rb), "no overlap between %s and %s at %s" % [items[i].name, items[j].name, lbl])

	# Clear center viewport band >= 55% of safe height
	var top_end: float = maxf(demo.info_panel.get_global_rect().end.y, demo.btn_view.get_global_rect().end.y)
	var bot_top: float = demo.btn_speed.get_global_rect().position.y
	var center_h: float = bot_top - top_end
	check(center_h >= safe.size.y * 0.55, "unobstructed 3D band %.1f >= 55%% of %.1f at %s" % [center_h, safe.size.y, lbl])

	# Verify worst-case cycle strings fit cleanly inside every button
	var variants := {
		"BtnView": ["Vista: Frontal", "Vista: Lateral", "Vista: Trasera", "Vista: 25 m"],
		"BtnQuality": ["LOD: Ahorro", "LOD: Equil.", "LOD: Alto"],
		"BtnSpeed": ["Vel: 0 m/s", "Vel: 4.5 m/s", "Vel: 11 m/s", "Vel: -3.5 m/s"],
		"BtnSteer": ["Giro: 0°", "Giro: +28°", "Giro: -28°", "Giro: Auto"],
		"BtnBeacons": ["Baliza: Reducido", "Baliza: Fijo", "Baliza: Apagado"],
		"BtnSiren": ["Sirena: Off", "Sirena: On"],
		"BtnVolume": ["Vol: Normal", "Vol: Suave", "Vol: Silencio"],
	}
	for b: Button in demo.tracked_buttons:
		for txt: String in variants[String(b.name)]:
			_check_button_text_fits(b, txt, lbl)

	# Verify telemetry text fits inside info_panel
	var t_lbl: Label = demo.telemetry_label
	var p_rect: Rect2 = demo.info_panel.get_global_rect()
	var t_rect: Rect2 = t_lbl.get_global_rect()
	check(p_rect.grow(0.5).encloses(t_rect), "info_panel encloses telemetry_label at %s (panel=%s label=%s)" % [lbl, str(p_rect), str(t_rect)])
	var tf: Font = t_lbl.get_theme_font("font")
	var tfs: int = t_lbl.get_theme_font_size("font_size")
	var lines := t_lbl.text.split("\n")
	var avail_w: float = demo.info_panel.size.x - 20.0
	var avail_h: float = demo.info_panel.size.y - 8.0
	for line: String in lines:
		check(tf.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x <= avail_w + 1.0, "telemetry line fits at %s: '%s'" % [lbl, line])
	var t_total_h: float = tf.get_height(tfs) * float(lines.size()) + float(maxi(0, lines.size() - 1)) * 1.0
	check(t_total_h <= avail_h + 1.0, "telemetry height fits inside panel at %s (h=%.1f avail=%.1f fs=%d)" % [lbl, t_total_h, avail_h, tfs])


func _run() -> void:
	# 1. Verify ZERO global InputMap mutation across 3 consecutive scene reopens
	var before_map := snapshot_input_map()
	for reopen in range(3):
		var d: Node3D = load("res://scenes/aurora_patrol_demo.tscn").instantiate()
		root.add_child(d)
		await wait_frames(4)
		check(d.beacon_mode == 2 and not d.siren_on, "reopen %d starts in BEACON_REDUCED with siren OFF" % reopen)
		d.free()
		await wait_frames(2)
	var after_map := snapshot_input_map()
	check(before_map == after_map, "zero InputMap actions/events added or duplicated across 3 reopens")

	# 2. Multi-resolution landscape safe-area layout audit
	var demo: Node3D = load("res://scenes/aurora_patrol_demo.tscn").instantiate()
	root.add_child(demo)
	await wait_frames(6)

	var fixtures := [
		[Vector2(640, 360), Rect2(0, 0, 640, 360)],
		[Vector2(640, 360), Rect2(16, 4, 608, 348)],
		[Vector2(740, 360), Rect2(18, 5, 704, 350)],
		[Vector2(844, 390), Rect2(22, 6, 800, 372)],
		[Vector2(960, 540), Rect2(0, 0, 960, 540)],
		[Vector2(1280, 720), Rect2(0, 0, 1280, 720)],
	]
	for fx: Array in fixtures:
		await _audit_layout(demo, fx[0], fx[1])

	# 3. Simulated real touch input on small notched landscape (740x360)
	demo.apply_layout(Vector2(740, 360), Rect2(18, 5, 704, 350))
	await wait_frames(3)
	var yaw0: float = demo.orbit_yaw

	# Tap Vista button -> cycles preset cleanly
	tap(demo, 1, demo.btn_view.get_global_rect().get_center())
	await wait_frames(2)
	check(demo.view_index == 1 and is_equal_approx(demo.orbit_yaw, PI * 0.5), "touch Vista cycles to Lateral preset")
	yaw0 = demo.orbit_yaw

	# Drag starting ON a button must NOT orbit camera
	var q_pos: Vector2 = demo.btn_quality.get_global_rect().get_center()
	push_touch(demo, 2, q_pos, true)
	push_drag(demo, 2, q_pos + Vector2(60, -25), Vector2(60, -25))
	await wait_frames(2)
	check(is_equal_approx(demo.orbit_yaw, yaw0), "drag on HUD button never orbits camera")
	push_touch(demo, 2, q_pos + Vector2(60, -25), false)
	await wait_frames(2)
	check(demo.quality_mode == 1, "dragging off button cancels press cleanly")

	# Tap LOD button -> cycles Equil (1) -> Alto (2) -> Ahorro (0)
	tap(demo, 3, demo.btn_quality.get_global_rect().get_center())
	await wait_frames(1)
	check(demo.quality_mode == 2, "touch LOD cycles to Alto")
	tap(demo, 3, demo.btn_quality.get_global_rect().get_center())
	await wait_frames(1)
	check(demo.quality_mode == 0, "touch LOD cycles to Ahorro")

	# Tap Speed button -> 0 -> 4.5 -> 11 -> -3.5 -> 0
	var start_ang: float = demo.vehicle.wheel_angle
	tap(demo, 4, demo.btn_speed.get_global_rect().get_center())
	await wait_frames(maxi(4, ceili(0.25 * float(hz))))
	check(is_equal_approx(demo.demo_speed, 4.5) and not is_equal_approx(demo.vehicle.wheel_angle, start_ang), "touch Vel sets 4.5 m/s and rolls wheels")
	tap(demo, 4, demo.btn_speed.get_global_rect().get_center())
	check(is_equal_approx(demo.demo_speed, 11.0), "touch Vel cycles to 11 m/s")
	tap(demo, 4, demo.btn_speed.get_global_rect().get_center())
	check(is_equal_approx(demo.demo_speed, -3.5), "touch Vel cycles to -3.5 m/s")
	tap(demo, 4, demo.btn_speed.get_global_rect().get_center())
	check(is_equal_approx(demo.demo_speed, 0.0), "touch Vel cycles back to 0 m/s")

	# Tap Steer button -> 0° -> +28° -> -28° -> Auto -> 0°
	tap(demo, 5, demo.btn_steer.get_global_rect().get_center())
	check(is_equal_approx(demo.vehicle.steer_angle, deg_to_rad(28.0)), "touch Giro reaches full +28°")
	tap(demo, 5, demo.btn_steer.get_global_rect().get_center())
	check(is_equal_approx(demo.vehicle.steer_angle, deg_to_rad(-28.0)), "touch Giro reaches full -28°")
	tap(demo, 5, demo.btn_steer.get_global_rect().get_center())
	await wait_frames(maxi(4, ceili(0.25 * float(hz))))
	check(demo.auto_steer and absf(demo.vehicle.steer_angle) > 0.05, "touch Giro activates Auto sweep")
	tap(demo, 5, demo.btn_steer.get_global_rect().get_center())
	check(not demo.auto_steer and is_zero_approx(demo.vehicle.steer_angle), "touch Giro returns to 0°")

	# Tap Siren & Beacons -> Reducido (2) -> Fijo (1) -> Apagado (0) disarms siren -> Reducido keeps siren off
	tap(demo, 6, demo.btn_siren.get_global_rect().get_center())
	check(demo.siren_on and demo.vehicle.siren_enabled, "touch Sirena toggles ON when beacons active")
	tap(demo, 7, demo.btn_beacons.get_global_rect().get_center())
	check(demo.beacon_mode == 1 and demo.vehicle.beacon_mode == 1, "touch Baliza cycles Reducido -> Fijo")
	tap(demo, 7, demo.btn_beacons.get_global_rect().get_center())
	check(demo.beacon_mode == 0 and not demo.siren_on and not demo.vehicle.siren_enabled, "touch Baliza Apagado disarms siren")
	tap(demo, 6, demo.btn_siren.get_global_rect().get_center())
	check(not demo.siren_on and not demo.vehicle.siren_enabled, "touch Sirena ignored while Baliza Apagado")
	tap(demo, 7, demo.btn_beacons.get_global_rect().get_center())
	check(demo.beacon_mode == 2 and not demo.siren_on and not demo.vehicle.siren_enabled, "touch Baliza back to Reducido does not restart siren")

	# Tap Volume -> Normal (2) -> Suave (1) -> Silencio (0) -> Normal (2)
	tap(demo, 8, demo.btn_volume.get_global_rect().get_center())
	check(demo.volume_mode == 1, "touch Vol cycles to Suave")
	tap(demo, 8, demo.btn_volume.get_global_rect().get_center())
	check(demo.volume_mode == 0, "touch Vol cycles to Silencio")
	tap(demo, 8, demo.btn_volume.get_global_rect().get_center())
	check(demo.volume_mode == 2, "touch Vol cycles back to Normal")

	# Canceled touch on button must not fire
	var vol_before: int = demo.volume_mode
	var vp: Vector2 = demo.btn_volume.get_global_rect().get_center()
	push_touch(demo, 9, vp, true)
	push_touch(demo, 9, vp, false, true)
	check(demo.volume_mode == vol_before and demo.held_buttons.is_empty(), "canceled touch clears held state without firing")

	# Open center viewport touch + drag smoothly orbits camera
	var center: Vector2 = demo.safe_rect.get_center()
	var yaw_before: float = demo.orbit_yaw
	var pitch_before: float = demo.orbit_pitch
	push_touch(demo, 10, center, true)
	push_drag(demo, 10, center + Vector2(55, -20), Vector2(55, -20))
	push_touch(demo, 10, center + Vector2(55, -20), false)
	await wait_frames(2)
	check(not is_equal_approx(demo.orbit_yaw, yaw_before) and not is_equal_approx(demo.orbit_pitch, pitch_before), "viewport touch drag orbits camera")

	# Touch on telemetry info panel must not orbit camera
	yaw_before = demo.orbit_yaw
	var ip: Vector2 = demo.info_panel.get_global_rect().get_center()
	push_touch(demo, 11, ip, true)
	push_drag(demo, 11, ip + Vector2(40, 20), Vector2(40, 20))
	push_touch(demo, 11, ip + Vector2(40, 20), false)
	check(is_equal_approx(demo.orbit_yaw, yaw_before), "touch drag on telemetry panel does not orbit camera")

	demo.queue_free()
	var status := "PASS" if failures == 0 else "FAIL"
	print("%s patrol_demo_hud_smoke [%dHz]: checks=%d failures=%d (desktop headless; synthetic viewports & touch events)" % [status, hz, checks, failures])
	quit(0 if failures == 0 else 1)
