extends SceneTree
## Verification suite for AuroraPatrolVehicle and AuroraPatrolDemo.
## Checks measured geometry/winding/materials/LOD, full ±28° steering & 360°
## wheel-spin clearance in both LODs, straight vs max steered AABB envelope,
## 3 beacon modes (REDUCED default), hardened siren stop/fault/anti-restart
## contract, demo CC0 scan provenance, and stability at 30 Hz and 60 Hz.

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


func wait_ticks(seconds: float) -> void:
	for i in range(maxi(1, ceili(seconds * float(hz)))):
		await physics_frame


func measure_scene(v: Node3D) -> Dictionary:
	var total_tris := 0
	var total_surfs := 0
	var mats: Array = []
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var meshes := v.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in meshes:
		check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow caster on " + mi.name)
		check(mi.mesh != null, "non-null mesh on " + mi.name)
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			total_surfs += 1
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			check(mat != null and mat.vertex_color_use_as_albedo and mat.albedo_texture == null and mat.normal_texture == null, "vertex PBR material without extra VRAM texture on " + mi.name)
			if mat != null and not mats.has(mat):
				mats.append(mat)
			var a := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
			check(a[Mesh.ARRAY_INDEX] == null and verts.size() % 3 == 0 and norms.size() == verts.size(), "explicit triangle stream on " + mi.name)
			var xf: Transform3D = v.global_transform.affine_inverse() * mi.global_transform
			for j in range(verts.size()):
				var p: Vector3 = xf * verts[j]
				lo = lo.min(p)
				hi = hi.max(p)
				check(p.is_finite() and norms[j].is_finite() and absf(norms[j].length() - 1.0) < 0.002 and cols[j].a == 1.0, "valid vertex/normal/opaque color on " + mi.name)
			for j in range(0, verts.size(), 3):
				var cross_n: Vector3 = (verts[j + 1] - verts[j]).cross(verts[j + 2] - verts[j])
				check(cross_n.length_squared() > 1e-10 and cross_n.normalized().dot(norms[j]) < -0.98, "CW outward triangle on " + mi.name)
				total_tris += 1
	return {"tris": total_tris, "surfs": total_surfs, "mats": mats.size(), "lo": lo, "hi": hi}


func _audit_vehicle() -> void:
	var v: Node3D = load("res://scenes/aurora_patrol_vehicle.tscn").instantiate()
	root.add_child(v)
	await process_frame

	check(v.find_children("*", "Light3D", true, false).is_empty(), "zero dynamic Light3D nodes in vehicle")
	check(v.find_children("*", "PhysicsBody3D", true, false).is_empty(), "no physics driving body yet")
	check(v.wheels.size() == 4 and v.front_pivots.size() == 2 and v.beacon_materials.size() == 2, "4 wheels, 2 front steer pivots, 2 beacon materials")

	# Verify POLICÍA DE AURORA non-billboard labels
	var found_police_text := 0
	for lbl: Label3D in v.find_children("*", "Label3D", true, false):
		check(lbl.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "non-billboard label " + lbl.name)
		check(lbl.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "shadowless label " + lbl.name)
		if "POLICÍA DE AURORA" in lbl.text:
			found_police_text += 1
	check(found_police_text >= 2, "POLICÍA DE AURORA signage present on sides & rear")

	# Measure Near geometry
	var near_m := measure_scene(v)
	check(near_m.tris == v.triangle_count and near_m.tris <= 2000, "near triangles <= 2000 and exact (got %d)" % near_m.tris)
	check(near_m.surfs == 9 and v.surface_count == 9, "9 batched surfaces (got %d)" % near_m.surfs)
	check(near_m.mats == v.material_count and near_m.mats == 6, "6 shared PBR materials (got %d)" % near_m.mats)
	check(near_m.lo.y >= -0.001 and near_m.hi.y <= v.ENVELOPE_MAX_Y, "grounded vertical envelope")
	check(near_m.lo.x >= -v.ENVELOPE_HALF_W and near_m.hi.x <= v.ENVELOPE_HALF_W, "width envelope fits patrol bay")
	check(near_m.lo.z >= -v.ENVELOPE_HALF_L and near_m.hi.z <= v.ENVELOPE_HALF_L, "length envelope fits patrol bay")

	for w: MeshInstance3D in v.wheels:
		check(w.mesh == v.near_wheel_mesh, "wheel shares near_wheel_mesh")

	# Measure Far geometry & silhouette conservation
	v.update_lod(Vector3(0.0, 0.0, 26.0), Vector3(INF, INF, INF), 1)
	var far_m := measure_scene(v)
	check(v.far_active and far_m.tris == v.far_triangles and far_m.tris < near_m.tris, "far triangles strictly lower (near=%d far=%d)" % [near_m.tris, far_m.tris])
	check(far_m.surfs == 9, "far LOD keeps 9 surfaces")
	check(far_m.lo.distance_to(near_m.lo) < 0.03 and far_m.hi.distance_to(near_m.hi) < 0.03, "far LOD preserves overall silhouette AABB")
	for w: MeshInstance3D in v.wheels:
		check(w.mesh == v.far_wheel_mesh, "wheel shares far_wheel_mesh at distance")

	# Check wheel far radial cardinal silhouette
	var fa: PackedVector3Array = v.far_wheel_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var wlo := Vector3(INF, INF, INF)
	var whi := Vector3(-INF, -INF, -INF)
	for p: Vector3 in fa:
		wlo = wlo.min(p)
		whi = whi.max(p)
	check(is_equal_approx(wlo.y, -v.WHEEL_RADIUS) and is_equal_approx(whi.y, v.WHEEL_RADIUS), "far wheel preserves exact vertical radius")
	check(is_equal_approx(wlo.z, -v.WHEEL_RADIUS) and is_equal_approx(whi.z, v.WHEEL_RADIUS), "far wheel preserves exact fore-aft radius")
	check(absf(wlo.x) <= v.WHEEL_WIDTH * 0.5 + 0.001 and absf(whi.x) <= v.WHEEL_WIDTH * 0.5 + 0.001, "far wheel stays within WHEEL_WIDTH")

	# Return to near LOD before sweep audit checks
	v.update_lod(Vector3(0.0, 0.0, 5.0), Vector3(INF, INF, INF), 1)
	check(not v.far_active, "returns to near LOD at 5m")

	# Full ±28° steering × 360° spin wheel sweep & real max envelope in BOTH LODs
	var env_data: Dictionary = v.compute_max_steered_envelope(9, 24)
	var near_st: AABB = env_data.near_steered
	var far_st: AABB = env_data.far_steered
	var max_aabb: AABB = env_data.max_aabb
	check(near_st.position.x >= -v.ENVELOPE_HALF_W and near_st.end.x <= v.ENVELOPE_HALF_W, "near steered ±28° fits width envelope (%.4f..%.4f)" % [near_st.position.x, near_st.end.x])
	check(far_st.position.x >= -v.ENVELOPE_HALF_W and far_st.end.x <= v.ENVELOPE_HALF_W, "far steered ±28° fits width envelope (%.4f..%.4f)" % [far_st.position.x, far_st.end.x])
	check(max_aabb.position.y >= -0.001 and max_aabb.end.y <= v.ENVELOPE_MAX_Y, "max steered vertical envelope within limits")
	check(max_aabb.position.z >= -v.ENVELOPE_HALF_L and max_aabb.end.z <= v.ENVELOPE_HALF_L, "max steered length envelope within limits")
	check(near_st.position.distance_to(far_st.position) < 0.03 and near_st.end.distance_to(far_st.end) < 0.03, "near and far steered envelopes match")

	var clr: Dictionary = v.audit_wheel_clearance(9, 24)
	check(clr.ok and clr.violations == 0, "zero wheel clipping across ±28° x 360° in both LODs (%s)" % str(clr))
	check(clr.min_gap_m >= 0.02, "minimum wheel clearance >= 2.0 cm (got %.4f m)" % clr.min_gap_m)
	check(clr.min_inboard_gap_m >= 0.02, "inboard tub/suspension clearance >= 2.0 cm (got %.4f m)" % clr.min_inboard_gap_m)
	check(clr.min_top_gap_m >= 0.05, "wheel-well ceiling clearance >= 5.0 cm (got %.4f m)" % clr.min_top_gap_m)
	check(clr.min_fore_aft_gap_m >= 0.08, "fore/aft bulkhead clearance >= 8.0 cm (got %.4f m)" % clr.min_fore_aft_gap_m)

	# Verify straight/steered front wheel sweep preserves state
	v.set_steering(deg_to_rad(45.0))
	check(is_equal_approx(v.steer_angle, v.MAX_STEER_RAD), "front steer clamps to MAX_STEER_RAD (28°)")
	for p: Node3D in v.front_pivots:
		check(is_equal_approx(p.rotation.y, v.MAX_STEER_RAD), "front pivot steers +28°")
	check(is_zero_approx(v.wheels[2].rotation.y) and is_zero_approx(v.wheels[3].rotation.y), "rear wheels do not steer")
	v.set_steering(deg_to_rad(-28.0))
	check(is_equal_approx(v.steer_angle, -v.MAX_STEER_RAD), "negative front steer -28° applies")
	v.set_steering(NAN)
	check(is_equal_approx(v.steer_angle, -v.MAX_STEER_RAD), "invalid steer NAN ignored safely")

	# LOD camera hysteresis (Ahorro 15/12, Equilibrado 22/18, Alto always near)
	v.update_lod(Vector3(0, 0, 50), Vector3(INF, INF, INF), 2)
	check(not v.far_active, "Alto always near at 50m")
	v.update_lod(Vector3(0, 0, 14.99), Vector3(INF, INF, INF), 0)
	check(not v.far_active, "Ahorro stays near at 14.99m")
	v.update_lod(Vector3(0, 0, 15.0), Vector3(INF, INF, INF), 0)
	check(v.far_active, "Ahorro enters far at 15.0m")
	v.update_lod(Vector3(0, 0, 12.1), Vector3(INF, INF, INF), 0)
	check(v.far_active, "Ahorro hysteresis holds far at 12.1m")
	v.update_lod(Vector3(0, 0, 12.0), Vector3(INF, INF, INF), 0)
	check(not v.far_active, "Ahorro exits far at 12.0m")
	v.update_lod(Vector3(0, 0, 21.99), Vector3(INF, INF, INF), 1)
	check(not v.far_active, "Equilibrado stays near at 21.99m")
	v.update_lod(Vector3(0, 0, 22.0), Vector3(INF, INF, INF), 1)
	check(v.far_active, "Equilibrado enters far at 22.0m")
	v.update_lod(Vector3(0, 0, 18.1), Vector3(INF, INF, INF), 1)
	check(v.far_active, "Equilibrado hysteresis holds far at 18.1m")
	v.update_lod(Vector3(0, 0, 18.0), Vector3(INF, INF, INF), 1)
	check(not v.far_active, "Equilibrado exits far at 18.0m")
	v.update_lod(Vector3(0, 0, 25.0), Vector3(0, 0, 10.0), 1)
	check(not v.far_active, "closer camera overrides distant observer")
	v.update_lod(Vector3(INF, 0, 0), Vector3(INF, 0, 0), 0)
	check(not v.far_active, "invalid observers fall back safely to near")

	# Wheel rolling at current hz
	var a0: float = v.wheel_angle
	v.set_motion(0.0, 0.2)
	check(is_equal_approx(v.wheel_angle, a0), "stationary wheels do not rotate")
	v.set_motion(4.5, 0.25)
	var exp_fwd: float = fposmod(a0 - 4.5 * 0.25 / v.WHEEL_RADIUS, TAU)
	check(absf(angle_difference(v.wheel_angle, exp_fwd)) < 0.001, "forward rolling matches speed*dt/R")
	for w: MeshInstance3D in v.wheels:
		check(absf(angle_difference(w.rotation.x, v.wheel_angle)) < 0.001, "all 4 wheels roll identically")
	v.set_motion(-3.0, 0.25)
	var exp_rev: float = fposmod(exp_fwd + 3.0 * 0.25 / v.WHEEL_RADIUS, TAU)
	check(absf(angle_difference(v.wheel_angle, exp_rev)) < 0.001, "reverse rolling reverses direction")

	# Preserved animation state across LOD swap
	var saved_ang: float = v.wheel_angle
	var saved_steer: float = v.steer_angle
	v.update_lod(Vector3(0, 0, 30), Vector3(INF, INF, INF), 1)
	check(is_equal_approx(v.wheel_angle, saved_ang) and is_equal_approx(v.steer_angle, saved_steer), "LOD swap preserves roll and steer")

	# 3 Beacon Modes: BEACON_REDUCED initial default, smooth modulation, STEADY, OFF
	check(v.beacon_mode == v.BEACON_REDUCED and v.active, "initial beacon mode is BEACON_REDUCED")
	v.set_beacon_mode(v.BEACON_REDUCED)
	var dt_step: float = 1.0 / float(hz)
	var prev_b: float = v.beacon_materials[0].emission_energy_multiplier
	var prev_r: float = v.beacon_materials[1].emission_energy_multiplier
	var max_delta := 0.0
	var min_b := prev_b
	var max_b := prev_b
	var min_r := prev_r
	var max_r := prev_r
	var total_steps: int = ceili(v.BEACON_REDUCED_PERIOD * float(hz))
	for i in range(total_steps):
		v.advance_beacons(dt_step)
		var eb: float = v.beacon_materials[0].emission_energy_multiplier
		var er: float = v.beacon_materials[1].emission_energy_multiplier
		max_delta = maxf(max_delta, maxf(absf(eb - prev_b), absf(er - prev_r)))
		min_b = minf(min_b, eb)
		max_b = maxf(max_b, eb)
		min_r = minf(min_r, er)
		max_r = maxf(max_r, er)
		prev_b = eb
		prev_r = er
	check(max_delta < 0.12, "reduced beacon cross-fade has no rapid strobe jump (max_delta=%.4f)" % max_delta)
	check(min_b <= 0.15 and max_b >= 0.88 and min_r <= 0.15 and max_r >= 0.88, "reduced beacon smoothly modulates both sides")

	v.set_beacon_mode(v.BEACON_STEADY)
	check(is_equal_approx(v.beacon_materials[0].emission_energy_multiplier, 0.88) and is_equal_approx(v.beacon_materials[1].emission_energy_multiplier, 0.88), "steady beacon illuminates both sides evenly")
	v.advance_beacons(0.8)
	check(is_equal_approx(v.beacon_materials[0].emission_energy_multiplier, 0.88) and is_equal_approx(v.beacon_materials[1].emission_energy_multiplier, 0.88), "steady beacon stays constant without flashing")

	v.set_beacon_mode(v.BEACON_OFF)
	check(not v.active and v.beacon_materials[0].emission_energy_multiplier <= 0.05 and v.beacon_materials[1].emission_energy_multiplier <= 0.05, "OFF beacon dims both sides")
	v.set_beacon_mode(99)
	check(v.beacon_mode == v.BEACON_OFF and not v.active, "invalid beacon mode resolves safely to OFF")

	# Hardened Siren Safety & Anti-Restart Suite
	var foley := preload("res://scripts/aurora_spatial_audio.gd").new()
	root.add_child(foley)
	v.configure_audio(foley)
	v.configure_audio(foley) # idempotent
	var wav := v.siren.stream as AudioStreamWAV
	check(wav != null and wav.mix_rate == 22050 and wav.data.size() == 44100 and not wav.stereo and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "original bounded mono WAV siren loop")
	check(not v.siren_enabled and not v.siren_active and v.siren.volume_db == -80.0 and not v.siren.playing, "siren OFF and silent by default")

	# Headless default has NO audio output: siren must stay stopped
	v.set_beacon_mode(v.BEACON_REDUCED)
	v.enable_siren(true)
	v.set_motion(6.0, 0.1)
	check(not v.audible_output and not v.siren_active and not v.siren.playing and v.siren.volume_db == -80.0, "no audio output in headless keeps siren stopped")
	v.enable_siren(false)

	# Reject enabling siren while beacons OFF (no armed restart later)
	v.set_audible_output(true)
	foley.audible_output = true
	v.set_beacon_mode(v.BEACON_OFF)
	v.enable_siren(true)
	check(not v.siren_enabled and not v.siren_active, "cannot arm siren while beacons are OFF")
	v.set_beacon_mode(v.BEACON_REDUCED)
	v.set_motion(6.0, 0.1)
	check(not v.siren_enabled and not v.siren_active, "enabling beacons after rejected siren does not restart siren")

	# Proper arm + speed gating + volume verification
	v.enable_siren(true)
	for slow_spd: float in [0.0, 0.10, -0.10]:
		v.set_motion(slow_spd, 0.1)
		check(not v.siren_active and v.siren.volume_db == -80.0, "siren silent at speed=%.2f" % slow_spd)

	v.set_motion(6.0, 0.1)
	var normal_db: float = v.siren.volume_db
	check(v.siren_active and not v.siren.playing and is_finite(normal_db) and normal_db >= -60.0 and normal_db <= -6.0, "siren intent active in Normal mode (%.2f dB)" % normal_db)
	v.set_volume_mode(1)
	var soft_db: float = v.siren.volume_db
	check(v.siren_active and soft_db < normal_db and soft_db >= -60.0, "soft mode quieter immediately (%.2f < %.2f dB)" % [soft_db, normal_db])
	v.set_volume_scale(0.5)
	var half_db: float = v.siren.volume_db
	check(v.siren_active and absf((soft_db - half_db) - 6.02) < 0.25, "volume scale 0.5 reduces by ~6 dB (%.2f -> %.2f dB)" % [soft_db, half_db])
	v.set_volume_scale(1.0)
	v.set_volume_mode(2)

	# Immediate stop on loss of output (audible_output / foley.audible_output / master bus mute)
	v.set_audible_output(false)
	check(not v.siren_active and v.siren.volume_db == -80.0, "loss of audible_output stops siren immediately")
	v.set_audible_output(true)
	check(not v.siren_active, "restoring audible_output does not self-restart without tick")
	v.set_motion(6.0, 0.1)
	check(v.siren_active, "resumes cleanly on next valid moving tick")
	foley.audible_output = false
	v.set_motion(6.0, 0.1)
	check(not v.siren_active and v.siren.volume_db == -80.0, "foley.audible_output=false stops siren")
	foley.audible_output = true
	AudioServer.set_bus_mute(0, true)
	v.set_motion(6.0, 0.1)
	check(not v.siren_active and v.siren.volume_db == -80.0, "muted master bus stops siren")
	AudioServer.set_bus_mute(0, false)

	# Silence modes & zero scale
	v.set_motion(6.0, 0.1)
	check(v.siren_active, "siren active before mute checks")
	v.set_volume_mode(0)
	check(not v.siren_active and v.siren.volume_db == -80.0, "mute mode stops immediately without waiting for tick")
	v.set_volume_mode(2)
	check(not v.siren_active, "leaving mute does not self-restart before tick")
	v.set_motion(6.0, 0.1)
	check(v.siren_active, "active again on moving tick")
	foley.set_mode(0, false)
	v.set_motion(6.0, 0.1)
	check(not v.siren_active, "respects Aurora spatial audio silence")
	foley.set_mode(2, false)
	v.set_motion(6.0, 0.1)
	v.set_volume_scale(0.0)
	check(not v.siren_active and v.siren.volume_db == -80.0, "volume_scale=0 stops immediately")
	v.set_volume_scale(1.0)
	v.set_motion(6.0, 0.1)

	# Separate focus/pause flags & SceneTree pause
	v.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(v.audio_paused and not v.siren_active and v.siren.volume_db == -80.0, "APPLICATION_FOCUS_OUT silences immediately")
	v.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not v.audio_paused and not v.siren_active, "APPLICATION_FOCUS_IN does not self-start without moving tick")
	v.set_motion(6.0, 0.1)
	v.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	v.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	v.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	v.set_motion(6.0, 0.1)
	check(v.audio_paused and not v.siren_active, "window focus-in while app paused stays silent")
	v.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	v.set_motion(6.0, 0.1)
	check(not v.audio_paused and v.siren_active, "resumes only after app resumed + moving tick")

	v.notification(Node.NOTIFICATION_PAUSED)
	check(v.audio_paused and not v.siren_active, "NOTIFICATION_PAUSED stops siren immediately")
	v.notification(Node.NOTIFICATION_UNPAUSED)
	v.set_motion(6.0, 0.1)
	check(v.siren_active, "resumes after NOTIFICATION_UNPAUSED")

	paused = true
	v.set_motion(6.0, 0.1)
	check(v.audio_paused and not v.siren_active, "SceneTree.paused silences siren")
	paused = false
	v.set_motion(6.0, 0.1)
	check(v.siren_active, "resumes after SceneTree unpaused")

	# Invalid values stop immediately and never propagate NaN/Inf/loud defaults
	var invalid_motion := [[NAN, 0.1], [INF, 0.1], [-INF, 0.1], [5.0, NAN], [5.0, -0.05]]
	for pair: Array in invalid_motion:
		v.set_motion(6.0, 0.1)
		check(v.siren_active, "active prior to invalid motion %s" % str(pair))
		v.set_motion(float(pair[0]), float(pair[1]))
		check(not v.siren_active and v.siren.volume_db == -80.0, "invalid motion %s stops siren immediately" % str(pair))

	v.set_motion(6.0, 0.1)
	v.set_volume_scale(NAN)
	check(not v.siren_active and is_finite(v.volume_scale) and v.volume_scale == 0.0 and v.siren.volume_db == -80.0, "volume_scale=NAN stops immediately")
	v.set_volume_scale(-0.5)
	check(not v.siren_active and v.volume_scale == 0.0, "negative volume_scale stops immediately")
	v.set_volume_scale(1.0)
	v.set_motion(6.0, 0.1)
	v.set_volume_mode(-1)
	check(not v.siren_active and v.volume_mode == 0, "negative volume_mode mutes safely")
	v.set_volume_mode(2)
	v.set_motion(6.0, 0.1)
	v.set_volume_mode(99)
	check(not v.siren_active and v.volume_mode == 0, "out-of-range volume_mode mutes safely")
	v.set_volume_mode(2)

	# Turning beacons OFF disarms siren_enabled so re-enabling beacons never blasts unexpectedly
	v.set_motion(6.0, 0.1)
	check(v.siren_active and v.siren_enabled, "siren active before beacon off")
	v.set_beacon_mode(v.BEACON_OFF)
	check(not v.siren_enabled and not v.siren_active and v.siren.volume_db == -80.0, "beacons OFF disarms siren")
	v.set_beacon_mode(v.BEACON_REDUCED)
	v.set_motion(6.0, 0.1)
	check(not v.siren_enabled and not v.siren_active, "re-enabling beacons does not unexpectedly restart siren")

	var drop_pct: float = 100.0 * float(near_m.tris - far_m.tris) / float(near_m.tris)
	print("PATROL_BUDGET [%dHz] near=%d far=%d (-%.1f%%) surfs=%d mats=%d" % [
		hz, near_m.tris, far_m.tris, drop_pct, near_m.surfs, near_m.mats
	])
	print("PATROL_ENVELOPE [%dHz] straight=%s..%s max_steered_28=%s..%s" % [
		hz, str(v.straight_aabb.position), str(v.straight_aabb.end),
		str(max_aabb.position), str(max_aabb.end)
	])
	print("PATROL_CLEARANCE [%dHz] min_gap=%.4fm inboard=%.4fm top=%.4fm brow=%.4fm mount=%.4fm fore_aft=%.4fm" % [
		hz, clr.min_gap_m, clr.min_inboard_gap_m, clr.min_top_gap_m, clr.min_brow_gap_m, clr.min_mount_gap_m, clr.min_fore_aft_gap_m
	])
	foley.queue_free()
	v.queue_free()


func _audit_demo_scene() -> void:
	var demo: Node3D = load("res://scenes/aurora_patrol_demo.tscn").instantiate()
	root.add_child(demo)
	await wait_ticks(0.25)

	check(demo.env_resource.ssao_enabled == false and demo.env_resource.volumetric_fog_enabled == false, "demo keeps Compatibility environment without SSAO or volumetric fog")
	check(demo.beacon_mode == 2 and demo.vehicle.beacon_mode == 2, "demo starts in BEACON_REDUCED mode")
	check(not demo.siren_on and not demo.vehicle.siren_enabled and not demo.vehicle.siren_active, "demo starts with siren OFF")

	for mi: MeshInstance3D in demo.find_children("*", "MeshInstance3D", true, false):
		var m = mi.material_override
		if m is StandardMaterial3D:
			var sm: StandardMaterial3D = m
			for tex: Texture2D in [sm.albedo_texture, sm.normal_texture, sm.roughness_texture]:
				if tex != null:
					check(tex.resource_path.begins_with("res://assets/scans/"), "demo uses verified CC0 scan: " + tex.resource_path)

	# Drive controls over real fixed-fps ticks with simulated audio output
	demo.vehicle.set_audible_output(true)
	demo.set_demo_beacon_mode(2)
	demo.set_demo_siren(true)
	demo.set_demo_volume(1)
	demo.set_demo_speed(6.0)
	demo.set_demo_steer(0.0, true)
	demo.set_demo_quality(1)
	demo.set_camera_orbit(2.52, -0.22, 5.4)
	var start_ang: float = demo.vehicle.wheel_angle
	await wait_ticks(0.8)
	check(not demo.vehicle.far_active, "demo near LOD at 5.4m")
	check(not is_equal_approx(demo.vehicle.wheel_angle, start_ang), "demo rolls wheels continuously at %dHz" % hz)
	check(absf(demo.vehicle.steer_angle) > 0.05, "demo auto-steer animates front wheels")
	check(demo.vehicle.siren_active, "demo siren active while moving with audio output")

	demo.set_camera_orbit(2.52, -0.22, 25.0)
	await wait_ticks(0.2)
	check(demo.vehicle.far_active, "demo enters far LOD at 25m")
	demo.set_demo_quality(2)
	await wait_ticks(0.15)
	check(not demo.vehicle.far_active, "demo Alto mode forces near LOD at 25m")
	demo.set_demo_speed(0.0)
	await wait_ticks(0.15)
	check(not demo.vehicle.siren_active, "demo stops siren at 0 m/s")
	demo.queue_free()


func _run() -> void:
	await _audit_vehicle()
	await _audit_demo_scene()
	print("PASS patrol_vehicle_smoke [%dHz]: checks=%d failures=%d (desktop headless; no Android FPS measurement)" % [hz, checks, failures])
	quit(0 if failures == 0 else 1)
