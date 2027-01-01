extends SceneTree
## Mobile HUD layout, InputMap isolation, focus-loss pause/resume, held-finger
## cancellation, and real-touch Victory / Defeat verification for AuroraGreyVeilDemo.
## Runs at 30 Hz and 60 Hz across 8 screen sizes (landscape + portrait with safe areas)
## without direct HP assignment or direct villain damage shortcut calls.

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


func _audit_layout(demo: Node3D, v_size: Vector2, safe: Rect2) -> void:
	var hud: Control = demo.hud
	var enc: Node3D = demo.encounter
	hud.apply_layout(v_size, safe)
	await wait_frames(2)
	var lbl := "%dx%d safe=%s" % [int(v_size.x), int(v_size.y), str(safe)]
	var padded := safe.grow(0.5)

	# 1. Active-combat HUD layout (vitals, mission, sound, exit, 3 powers, joystick)
	var combat_items: Array[Control] = [
		hud.vitals_panel, hud.mission_panel, hud.btn_sound, hud.btn_exit,
		hud.btn_dash, hud.btn_shield, hud.btn_pulse,
	]
	for item: Control in combat_items:
		var r: Rect2 = item.get_global_rect()
		check(padded.encloses(r), "%s enclosed at %s (%s)" % [item.name, lbl, str(r)])
	for i in range(combat_items.size()):
		for j in range(i + 1, combat_items.size()):
			check(not combat_items[i].get_global_rect().intersects(combat_items[j].get_global_rect()), "no overlap %s vs %s at %s" % [combat_items[i].name, combat_items[j].name, lbl])

	var jr: Rect2 = hud.joystick_rect()
	check(padded.encloses(jr), "joystick enclosed in safe rect at %s (%s)" % [lbl, str(jr)])
	for item: Control in combat_items:
		check(not jr.intersects(item.get_global_rect()), "joystick clear of %s at %s" % [item.name, lbl])

	# 2. Voluntary invitation HUD layout (invite_panel + Intervenir / Cancelar)
	var invite_items: Array[Control] = [
		hud.vitals_panel, hud.mission_panel, hud.btn_sound, hud.invite_panel,
	]
	check(padded.encloses(hud.invite_panel.get_global_rect()), "invite_panel enclosed at %s" % lbl)
	check(not jr.intersects(hud.invite_panel.get_global_rect()), "joystick clear of invite_panel at %s" % lbl)
	for i in range(invite_items.size()):
		for j in range(i + 1, invite_items.size()):
			check(not invite_items[i].get_global_rect().intersects(invite_items[j].get_global_rect()), "no invite overlap %s vs %s at %s" % [invite_items[i].name, invite_items[j].name, lbl])
	check(hud.invite_panel.get_global_rect().grow(0.5).encloses(hud.btn_accept.get_global_rect()), "btn_accept enclosed in invite_panel at %s" % lbl)
	check(hud.invite_panel.get_global_rect().grow(0.5).encloses(hud.btn_decline.get_global_rect()), "btn_decline enclosed in invite_panel at %s" % lbl)
	check(not hud.btn_accept.get_global_rect().intersects(hud.btn_decline.get_global_rect()), "btn_accept and btn_decline do not overlap at %s" % lbl)

	# 3. Outcome modal layout (Reintentar + Volver libre)
	check(padded.encloses(hud.outcome_panel.get_global_rect()), "outcome_panel enclosed at %s" % lbl)
	check(hud.outcome_panel.get_global_rect().grow(0.5).encloses(hud.btn_restart.get_global_rect()), "btn_restart enclosed in outcome_panel at %s" % lbl)
	check(hud.outcome_panel.get_global_rect().grow(0.5).encloses(hud.btn_free_play.get_global_rect()), "btn_free_play enclosed in outcome_panel at %s" % lbl)
	check(not hud.btn_restart.get_global_rect().intersects(hud.btn_free_play.get_global_rect()), "btn_restart and btn_free_play do not overlap at %s" % lbl)

	# 4. Tactile button heights & widths
	check(hud.btn_sound.size.y >= 44.0 and hud.btn_exit.size.y >= 44.0, "sound/exit tactile height at %s" % lbl)
	check(hud.btn_accept.size.y >= 46.0 and hud.btn_decline.size.y >= 46.0, "accept/decline tactile height at %s" % lbl)
	check(hud.btn_restart.size.y >= 46.0 and hud.btn_free_play.size.y >= 46.0, "restart/free_play tactile height at %s" % lbl)
	for b: Button in [hud.btn_dash, hud.btn_shield, hud.btn_pulse]:
		check(b.size.y >= 46.0 and b.size.x >= 92.0, "power button %s tactile size at %s (%s)" % [b.name, lbl, str(b.size)])

	# 5. Label enclosure inside panels
	check(hud.mission_panel.get_global_rect().grow(0.5).encloses(hud.mission_label.get_global_rect()), "mission_label enclosed in panel at %s" % lbl)
	for row_lbl: Label in [hud.hp_label, hud.energy_label, hud.citizen_label]:
		check(hud.vitals_panel.get_global_rect().grow(0.5).encloses(row_lbl.get_global_rect()), "%s enclosed in vitals_panel at %s" % [row_lbl.text, lbl])

	# 6. Worst-case text fit inside all buttons
	var variants := {
		"BtnPulse": ["Pulso · Listo", "Pulso · 0.8s", "Pulso · Baja E"],
		"BtnShield": ["Escudo · Listo", "Escudo · Activo", "Escudo · 4.5s", "Escudo · Baja E"],
		"BtnDash": ["Esquiva · Listo", "Esquiva · Activo", "Esquiva · 2.1s", "Esquiva · Baja E"],
		"BtnAccept": ["Intervenir"],
		"BtnDecline": ["Cancelar"],
		"BtnExit": ["Salir"],
		"BtnRestart": ["Jugar de nuevo", "Reintentar"],
		"BtnFreePlay": ["Volver libre"],
	}
	for b: Button in [hud.btn_pulse, hud.btn_shield, hud.btn_dash, hud.btn_accept, hud.btn_decline, hud.btn_exit, hud.btn_restart, hud.btn_free_play]:
		var prev_t: String = b.text
		for txt: String in variants[String(b.name)]:
			b.text = txt
			hud._fit_button_text(b)
			var f: Font = b.get_theme_font("font")
			var fs: int = b.get_theme_font_size("font_size")
			var sb: StyleBox = b.get_theme_stylebox("normal")
			var avail: float = b.size.x - (sb.get_content_margin(SIDE_LEFT) + sb.get_content_margin(SIDE_RIGHT))
			check(f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= avail + 0.5, "text '%s' fits %s at %s" % [txt, b.name, lbl])
		b.text = prev_t
	hud.apply_snapshot(enc.get_hud_snapshot())


func _aim_camera_at_target(demo: Node3D, target_world: Vector3) -> void:
	var to_t := Vector3(target_world.x - demo.avatar.global_position.x, 0.0, target_world.z - demo.avatar.global_position.z)
	if to_t.length_squared() < 0.001:
		return
	var desired_yaw: float = atan2(-to_t.x, -to_t.z)
	var diff: float = wrapf(desired_yaw - demo.yaw, -PI, PI)
	# Rotate via genuine touch camera drag event (yaw -= rel.x * 0.0055)
	var steps := 3
	var cam_pt := Vector2(360.0, 180.0)
	push_touch(demo, 9, cam_pt, true)
	var cur := cam_pt
	for s in range(steps):
		var step_dx: float = clampf((-diff / 0.0055) / float(steps), -90.0, 90.0)
		cur += Vector2(step_dx, 0.0)
		push_drag(demo, 9, cur, Vector2(step_dx, 0.0))
	push_touch(demo, 9, cur, false)


func _run() -> void:
	# 1. Zero global InputMap mutation across 3 consecutive scene reopens
	var before_map := snapshot_input_map()
	for reopen in range(3):
		var d: Node3D = load("res://scenes/aurora_grey_veil_demo.tscn").instantiate()
		root.add_child(d)
		await wait_frames(4)
		d.free()
		await wait_frames(2)
	check(before_map == snapshot_input_map(), "zero InputMap actions or events mutated across 3 reopens")

	# 2. Multi-resolution landscape & portrait safe-area audit (8 fixtures >= 6 sizes)
	var demo: Node3D = load("res://scenes/aurora_grey_veil_demo.tscn").instantiate()
	root.add_child(demo)
	await wait_frames(6)
	var fixtures := [
		[Vector2(640, 360), Rect2(0, 0, 640, 360)],
		[Vector2(640, 360), Rect2(16, 4, 608, 348)],
		[Vector2(740, 360), Rect2(18, 5, 704, 350)],
		[Vector2(844, 390), Rect2(22, 6, 800, 372)],
		[Vector2(960, 540), Rect2(0, 0, 960, 540)],
		[Vector2(1280, 720), Rect2(0, 0, 1280, 720)],
		[Vector2(390, 780), Rect2(0, 44, 390, 702)],
		[Vector2(320, 650), Rect2(0, 28, 320, 594)],
	]
	for fx: Array in fixtures:
		await _audit_layout(demo, fx[0], fx[1])

	# 3. Voluntary invitation via real touch walking on notched 740x360
	var hud: Control = demo.hud
	var enc: Node3D = demo.encounter
	hud.apply_layout(Vector2(740, 360), Rect2(18, 5, 704, 350))
	await wait_frames(3)

	var j_start: Vector2 = hud.idle_center
	var z0: float = demo.avatar.position.z
	push_touch(demo, 1, j_start, true)
	push_drag(demo, 1, j_start + Vector2(0, -52), Vector2(0, -52))
	await wait_frames(ceili(1.25 * float(hz)))
	push_touch(demo, 1, j_start + Vector2(0, -52), false)
	await wait_frames(2)

	check(demo.avatar.position.z < z0 - 3.5, "joystick touch walks player north")
	check(enc.phase == "discovery" and enc.invitation_available and hud.invite_panel.visible, "walking near shows voluntary Intervenir/Cancelar prompt without auto-starting combat")
	check(not hud.btn_pulse.visible and not hud.btn_exit.visible, "combat buttons hidden until player consents")

	# 4. Held-finger cancellation #1: OS touch cancel while joystick + camera + Intervenir held
	var yaw_pre_cancel: float = demo.yaw
	var pos_pre_cancel: Vector3 = demo.avatar.global_position
	push_touch(demo, 1, j_start, true)
	push_drag(demo, 1, j_start + Vector2(0, -48), Vector2(0, -48))
	push_touch(demo, 2, Vector2(360, 180), true)
	push_touch(demo, 3, hud.btn_accept.get_global_rect().get_center(), true)
	check(demo.move_id == 1 and demo.look_id == 2 and hud.held_buttons.has(3), "3 fingers actively held before OS cancel")
	push_touch(demo, 1, j_start + Vector2(0, -48), false, true)
	check(demo.move_id == -1 and demo.look_id == -1 and hud.held_buttons.is_empty(), "OS touch cancel clears all held fingers immediately")
	# Release previously held fingers -> MUST NOT activate Intervenir or rotate camera
	push_drag(demo, 2, Vector2(440, 180), Vector2(80, 0))
	push_touch(demo, 2, Vector2(440, 180), false)
	push_touch(demo, 3, hud.btn_accept.get_global_rect().get_center(), false)
	await wait_frames(3)
	check(enc.phase == "discovery", "releasing canceled Intervenir finger does NOT start combat")
	check(is_equal_approx(demo.yaw, yaw_pre_cancel), "releasing canceled camera finger does NOT jump yaw")

	# 5. Accept voluntarily via real touch tap on Intervenir -> enter combat
	tap(demo, 4, hud.btn_accept.get_global_rect().get_center())
	await wait_frames(ceili(1.05 * float(hz)))
	check(enc.phase == "combat" and hud.btn_pulse.visible and hud.btn_exit.visible and not hud.invite_panel.visible, "tapping Intervenir transitions to combat with power dock and Salir")
	check(demo.avatar.global_position.distance_to(pos_pre_cancel) < 0.6, "accepting via touch does not teleport avatar")

	# 6. Held-finger cancellation #2: Hold joystick + camera + Pulso, tap Salir -> 0 stale pulse!
	var pulses_before_exit: int = enc.pulses_fired
	var pos_before_exit: Vector3 = demo.avatar.global_position
	push_touch(demo, 1, j_start, true)
	push_drag(demo, 1, j_start + Vector2(0, -40), Vector2(0, -40))
	push_touch(demo, 2, Vector2(360, 180), true)
	push_touch(demo, 3, hud.btn_pulse.get_global_rect().get_center(), true)
	tap(demo, 5, hud.btn_exit.get_global_rect().get_center())
	# Release held fingers after Salir canceled everything
	push_drag(demo, 1, j_start + Vector2(0, -45), Vector2(0, -5))
	push_touch(demo, 1, j_start + Vector2(0, -45), false)
	push_drag(demo, 2, Vector2(430, 180), Vector2(70, 0))
	push_touch(demo, 2, Vector2(430, 180), false)
	push_touch(demo, 3, hud.btn_pulse.get_global_rect().get_center(), false)
	await wait_frames(4)
	check(enc.phase == "discovery" and enc.outcome == "cancelled", "Salir cancels encounter cleanly with held fingers")
	check(enc.pulses_fired == pulses_before_exit, "releasing held Pulso finger after Salir does NOT fire stale pulse")
	check(demo.move_id == -1 and demo.look_id == -1 and hud.held_buttons.is_empty(), "Salir leaves zero stuck fingers")
	check(demo.avatar.global_position.distance_to(pos_before_exit) < 0.4, "Salir returns to free play without teleporting avatar")

	# 7. Real Demo Scene Focus-Loss / Pause (2.0 s) & Clean Resume + Held Finger Safety
	# Walk back out & in cleanly via external activation or walking, then test live demo pause
	enc.activate_external(demo.avatar)
	await wait_frames(ceili(1.05 * float(hz)))
	check(enc.phase == "combat", "re-entered combat for live demo focus-loss test")
	tap(demo, 6, hud.btn_shield.get_global_rect().get_center())
	await wait_frames(maxi(1, roundi(0.033 * float(hz))))
	# Hold joystick + Pulso while losing focus
	push_touch(demo, 1, j_start, true)
	push_drag(demo, 1, j_start + Vector2(40, 0), Vector2(40, 0))
	push_touch(demo, 3, hud.btn_pulse.get_global_rect().get_center(), true)

	var d_shield0: float = enc.shield_timer
	var d_cit0: float = enc.citizen_hp
	var d_time0: float = enc.encounter_time
	var d_pos0: Vector3 = demo.avatar.global_position
	var d_pulses0: int = enc.pulses_fired

	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(demo.input_paused and enc.simulation_paused, "demo & encounter both paused on FOCUS_OUT")
	check(demo.move_id == -1 and hud.held_buttons.is_empty(), "FOCUS_OUT clears held touch fingers")
	# Send touch tap while unfocused (must be ignored)
	tap(demo, 7, hud.btn_pulse.get_global_rect().get_center())
	await wait_frames(ceili(2.0 * float(hz)))
	check(enc.shield_timer == d_shield0, "demo 2.0s focus-out: shield_timer completely frozen (%.3f == %.3f)" % [enc.shield_timer, d_shield0])
	check(enc.citizen_hp == d_cit0, "demo 2.0s focus-out: Elian HP completely frozen (%.1f == %.1f)" % [enc.citizen_hp, d_cit0])
	check(enc.encounter_time == d_time0, "demo 2.0s focus-out: encounter_time frozen")
	check(demo.avatar.global_position.distance_to(d_pos0) < 0.001, "demo 2.0s focus-out: avatar position frozen")
	check(enc.pulses_fired == d_pulses0, "demo 2.0s focus-out: touch taps ignored while paused")

	# Resume & release old pre-pause fingers (must NOT fire stale pulse)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	push_touch(demo, 1, j_start + Vector2(40, 0), false)
	push_touch(demo, 3, hud.btn_pulse.get_global_rect().get_center(), false)
	await wait_frames(ceili(0.5 * float(hz)))
	check(not demo.input_paused and not enc.simulation_paused, "demo resumes cleanly on FOCUS_IN")
	check(enc.pulses_fired == d_pulses0, "releasing pre-pause held Pulso finger after FOCUS_IN fires zero stale pulses")
	check(enc.shield_timer < d_shield0 - 0.30, "demo shield_timer ticks down normally after FOCUS_IN")

	# 8. Sound toggle via touch
	tap(demo, 8, hud.btn_sound.get_global_rect().get_center())
	check(enc.audio.sound_mode == 1, "touch sound button cycles Normal -> Suave")
	tap(demo, 8, hud.btn_sound.get_global_rect().get_center())
	check(enc.audio.sound_mode == 0, "touch sound button cycles Suave -> Silencio")
	tap(demo, 8, hud.btn_sound.get_global_rect().get_center())
	check(enc.audio.sound_mode == 2, "touch sound button cycles Silencio -> Normal")

	# 9. REAL-TOUCH VICTORY (ZERO direct HP/damage calls) + Volver libre (NO teleport)
	demo.reset_demo()
	await wait_frames(3)
	# Walk north with joystick to trigger invitation
	push_touch(demo, 1, j_start, true)
	push_drag(demo, 1, j_start + Vector2(0, -56), Vector2(0, -56))
	await wait_frames(ceili(1.35 * float(hz)))
	push_touch(demo, 1, j_start + Vector2(0, -56), false)
	await wait_frames(2)
	tap(demo, 4, hud.btn_accept.get_global_rect().get_center())
	await wait_frames(ceili(1.05 * float(hz)))

	var tapped_dash: bool = false
	var tapped_shield: bool = false
	var max_v_steps: int = ceili(36.0 * float(hz))
	for step_i in range(max_v_steps):
		if enc.phase in ["victory", "defeat"]:
			break
		if step_i % maxi(1, int(hz / 10)) == 0:
			var tgt: CharacterBody3D = enc.kael if enc.kael.state != "defeated" else enc.vesper
			_aim_camera_at_target(demo, tgt.global_position)
			if enc.shield_cd <= 0.0 and enc.player_energy >= enc.SHIELD_COST and (enc.kael.telegraph_active or enc.vesper.telegraph_active or not tapped_shield):
				tap(demo, 5, hud.btn_shield.get_global_rect().get_center())
				tapped_shield = true
			if not tapped_dash and enc.dash_cd <= 0.0 and enc.player_energy >= enc.DASH_COST and enc.shield_timer <= 0.0:
				tap(demo, 6, hud.btn_dash.get_global_rect().get_center())
				tapped_dash = true
			if enc.pulse_cd <= 0.0 and enc.player_energy >= enc.PULSE_COST:
				var orig: Vector3 = demo.avatar.global_position + Vector3(0.0, 1.15, 0.0)
				if not enc._segment_hits_obstacle(orig, tgt.global_position + Vector3(0.0, 1.15, 0.0)):
					tap(demo, 3, hud.btn_pulse.get_global_rect().get_center())
		await physics_frame

	await wait_frames(4)
	check(enc.phase == "victory" and hud.outcome_panel.visible, "real touch controls win encounter and show victory banner (phase=%s, kael=%.0f, vesper=%.0f)" % [enc.phase, enc.kael.hp, enc.vesper.hp])
	check(tapped_shield and tapped_dash and enc.hits_landed >= 8, "touch victory used real shield/dash/pulses (hits=%d)" % enc.hits_landed)
	check(hud.safe_rect.grow(0.5).encloses(hud.outcome_panel.get_global_rect()), "victory banner enclosed in safe rect")

	# Tap Volver libre -> returns to discovery WITHOUT teleporting demo avatar
	var pos_at_win: Vector3 = demo.avatar.global_position
	tap(demo, 7, hud.btn_free_play.get_global_rect().get_center())
	await wait_frames(3)
	check(enc.phase == "discovery" and not hud.outcome_panel.visible, "Volver libre returns cleanly to discovery")
	check(demo.avatar.global_position.distance_to(pos_at_win) < 0.05, "Volver libre does NOT teleport avatar (delta=%.3f)" % demo.avatar.global_position.distance_to(pos_at_win))

	# 10. REAL-TOUCH DEFEAT (ZERO direct HP/damage calls) + Demo Reintentar (repositions demo avatar)
	enc.activate_external(demo.avatar)
	for step_i in range(ceili(30.0 * float(hz))):
		if enc.phase in ["victory", "defeat"]:
			break
		await physics_frame
	await wait_frames(4)
	check(enc.phase == "defeat" and hud.outcome_panel.visible and hud.outcome_title.text == "FRACASO", "real combat defeat shows FRACASO modal (phase=%s reason=%s)" % [enc.phase, enc.defeat_reason])
	tap(demo, 7, hud.btn_restart.get_global_rect().get_center())
	await wait_frames(3)
	check(enc.phase == "discovery" and not hud.outcome_panel.visible and enc.kael.hp == 110.0, "Reintentar resets demo encounter cleanly")
	check(demo.avatar.global_position.distance_to(enc.to_global(enc.PLAYER_SPAWN)) < 0.15, "standalone demo Reintentar repositions demo avatar to PLAYER_SPAWN")

	var status := "PASS" if failures == 0 else "FAIL"
	print("%s grey_veil_hud_touch_smoke [%dHz]: checks=%d failures=%d (desktop headless; synthetic viewports & touch)" % [status, hz, checks, failures])
	demo.queue_free()
	quit(0 if failures == 0 else 1)
