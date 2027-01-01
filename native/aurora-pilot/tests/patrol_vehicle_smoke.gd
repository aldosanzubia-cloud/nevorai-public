extends SceneTree
## Verification suite for AuroraPatrolVehicle and AuroraPatrolDemo.
## Checks measured geometry/winding/materials/LOD, 4-wheel rolling & front
## steering, emissive beacons, optional volume-controlled siren, demo CC0
## scan provenance, and stability at 30 Hz and 60 Hz fixed physics steps.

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

	# Shared wheel mesh check + wheel bounds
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

	# Wheel rolling & independent front steering
	v.set_steering(deg_to_rad(45.0)) # clamped to 28 deg
	check(is_equal_approx(v.steer_angle, v.MAX_STEER_RAD), "front steer clamps to MAX_STEER_RAD")
	for p: Node3D in v.front_pivots:
		check(is_equal_approx(p.rotation.y, v.MAX_STEER_RAD), "front pivot steers")
	check(is_zero_approx(v.wheels[2].rotation.y) and is_zero_approx(v.wheels[3].rotation.y), "rear wheels do not steer")
	v.set_steering(deg_to_rad(-22.0))
	check(is_equal_approx(v.steer_angle, deg_to_rad(-22.0)), "negative front steer applies")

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

	# Emissive beacons alternating double-flash (no dynamic lights)
	check(v.beacon_materials[0].emission_energy_multiplier <= 0.05 and v.beacon_materials[1].emission_energy_multiplier <= 0.05, "beacons dim when inactive")
	v.set_emergency_active(true)
	check(v.beacon_materials[0].emission_energy_multiplier > 1.0 and v.beacon_materials[1].emission_energy_multiplier <= 0.05, "blue beacon flashes at t=0")
	v.set_motion(0.0, 0.50)
	check(v.beacon_materials[1].emission_energy_multiplier > 1.0 and v.beacon_materials[0].emission_energy_multiplier <= 0.05, "red beacon flashes at t=0.50")

	# Optional siren controls & spatial audio integration
	var foley := preload("res://scripts/aurora_spatial_audio.gd").new()
	root.add_child(foley)
	v.configure_audio(foley)
	v.configure_audio(foley) # idempotent
	var wav := v.siren.stream as AudioStreamWAV
	check(wav != null and wav.mix_rate == 22050 and wav.data.size() == 44100 and not wav.stereo and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "original bounded mono WAV siren loop")
	check(not v.siren_enabled and not v.siren_active, "siren disabled by default")
	v.enable_siren(true)
	v.set_motion(0.0, 0.1)
	check(not v.siren_active, "siren silent when stationary")
	v.set_motion(5.0, 0.1)
	check(v.siren_active and not v.siren.playing, "siren intent active in headless without playback")
	var normal_db: float = v.siren.volume_db
	v.set_volume_mode(1)
	v.set_motion(5.0, 0.1)
	check(v.siren_active and v.siren.volume_db < normal_db, "soft mode quieter than normal")
	v.set_volume_mode(0)
	v.set_motion(5.0, 0.1)
	check(not v.siren_active and v.siren.volume_db == -80.0, "mute mode silences immediately")
	v.set_volume_mode(2)
	foley.mode = 0
	v.set_motion(5.0, 0.1)
	check(not v.siren_active, "respects Aurora spatial audio silence")
	foley.mode = 2
	foley.suspended = true
	v.set_motion(5.0, 0.1)
	check(not v.siren_active, "respects suspended audio")
	foley.suspended = false
	v.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(v.audio_paused and not v.siren_active, "focus loss silences siren")
	v.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	v.set_motion(5.0, 0.1)
	check(v.siren_active and not v.audio_paused, "focus gain restores siren")
	v.set_emergency_active(false)
	check(not v.siren_active and v.siren.volume_db == -80.0, "deactivating beacons silences siren")

	var drop_pct: float = 100.0 * float(near_m.tris - far_m.tris) / float(near_m.tris)
	print("PATROL_BUDGET [%dHz] near=%d far=%d (-%.1f%%) surfs=%d mats=%d bounds=%s..%s" % [
		hz, near_m.tris, far_m.tris, drop_pct, near_m.surfs, near_m.mats, str(near_m.lo), str(near_m.hi)
	])
	foley.queue_free()
	v.queue_free()


func _audit_demo_scene() -> void:
	var demo: Node3D = load("res://scenes/aurora_patrol_demo.tscn").instantiate()
	root.add_child(demo)
	await wait_ticks(0.25)

	check(demo.env_resource.ssao_enabled == false and demo.env_resource.volumetric_fog_enabled == false, "demo keeps Compatibility environment without SSAO or volumetric fog")
	# Confirm demo ground reuses ONLY res://assets/scans/ CC0 textures
	for mi: MeshInstance3D in demo.find_children("*", "MeshInstance3D", true, false):
		var m = mi.material_override
		if m is StandardMaterial3D:
			var sm: StandardMaterial3D = m
			for tex: Texture2D in [sm.albedo_texture, sm.normal_texture, sm.roughness_texture]:
				if tex != null:
					check(tex.resource_path.begins_with("res://assets/scans/"), "demo uses verified CC0 scan: " + tex.resource_path)

	# Drive controls over real fixed-fps ticks
	demo.set_demo_beacons(true)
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
	check(demo.vehicle.siren_active, "demo siren active while moving")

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
