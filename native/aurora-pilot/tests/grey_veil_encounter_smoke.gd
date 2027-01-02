extends SceneTree
## Reproducible verification suite for AuroraGreyVeilEncounter at 30 Hz and 60 Hz:
##   1. Compatibility, triangle budget, distinct villains (Kael & Vesper), audio guards.
##   2. Voluntary invitation (no unconsented combat on walking close) & graceful cancel/disengage
##      without teleporting the main avatar.
##   3. Separation between standalone demo reset and external activation (activate_external / return_to_free_play).
##   4. Exact focus-loss / pause freeze reproduction (2.0 s pause: shield_timer & Elian HP frozen bit-for-bit)
##      and clean resumption.
##   5. Solid physical obstacles (cover pillars, relay, north arch, pedestal, Elian) & arena perimeter limits,
##      plus projectile blocking on cover obstacles.
##   6. Victory & both Defeat outcomes (player_down, citizen_lost) achieved STRICTLY via real controls
##      and real combat projectiles — ZERO direct HP assignments or direct damage/hit shortcut calls.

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


func _make_player(pos: Vector3) -> CharacterBody3D:
	var p := CharacterBody3D.new()
	p.name = "TestPlayer"
	p.collision_layer = 2
	p.collision_mask = 5
	p.floor_snap_length = 0.20
	p.floor_max_angle = deg_to_rad(45.0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.65
	col.shape = cap
	col.position.y = 0.825
	p.add_child(col)
	p.position = pos
	return p


func _step_player_and_encounter(enc: Node3D, player: CharacterBody3D, move_dir: Vector3, speed: float, dt: float) -> void:
	if enc.dash_timer > 0.0:
		player.velocity.x = enc.dash_velocity.x
		player.velocity.z = enc.dash_velocity.z
	else:
		var flat := Vector3(move_dir.x, 0.0, move_dir.z)
		if flat.length_squared() > 0.0001:
			flat = flat.normalized()
		player.velocity.x = flat.x * speed
		player.velocity.z = flat.z * speed
	if not player.is_on_floor():
		player.velocity.y -= 9.8 * dt
	else:
		player.velocity.y = 0.0
	player.move_and_slide()
	enc.step_encounter(dt, player)


func _walk_towards(enc: Node3D, player: CharacterBody3D, target_local: Vector3, dt: float, max_sec: float = 4.0) -> void:
	var target_world: Vector3 = enc.to_global(target_local)
	var max_steps: int = ceili(max_sec * float(hz))
	for i in range(max_steps):
		var delta := Vector3(target_world.x - player.global_position.x, 0.0, target_world.z - player.global_position.z)
		if delta.length() <= 0.22:
			_step_player_and_encounter(enc, player, Vector3.ZERO, 0.0, dt)
			return
		_step_player_and_encounter(enc, player, delta, 4.4, dt)


func _ray_hits_mesh_nodes(ray_from: Vector3, ray_to: Vector3, nodes: Array[MeshInstance3D]) -> bool:
	var seg: Vector3 = ray_to - ray_from
	var seg_len: float = seg.length()
	if seg_len < 0.0001:
		return false
	var dir: Vector3 = seg / seg_len
	for mi: MeshInstance3D in nodes:
		if not is_instance_valid(mi) or not mi.visible or mi.mesh == null:
			continue
		var xf: Transform3D = mi.global_transform
		for s in range(mi.mesh.get_surface_count()):
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var idx = arrays[Mesh.ARRAY_INDEX]
			var has_idx: bool = (idx != null and idx.size() > 0)
			var tri_count: int = (idx.size() / 3) if has_idx else (verts.size() / 3)
			for t in range(tri_count):
				var i0: int = idx[t * 3] if has_idx else (t * 3)
				var i1: int = idx[t * 3 + 1] if has_idx else (t * 3 + 1)
				var i2: int = idx[t * 3 + 2] if has_idx else (t * 3 + 2)
				var v0: Vector3 = xf * verts[i0]
				var v1: Vector3 = xf * verts[i1]
				var v2: Vector3 = xf * verts[i2]
				var hit = Geometry3D.ray_intersects_triangle(ray_from, dir, v0, v1, v2)
				if hit != null and ray_from.distance_to(hit as Vector3) <= seg_len:
					return true
				var hit_back = Geometry3D.ray_intersects_triangle(ray_from, dir, v0, v2, v1)
				if hit_back != null and ray_from.distance_to(hit_back as Vector3) <= seg_len:
					return true
	return false


func _verify_visible_vs_colliders(enc: Node3D) -> void:
	var static_body := enc.get_node_or_null("PlazaCollisions") as StaticBody3D
	check(static_body != null, "PlazaCollisions static body exists")
	if static_body == null:
		return

	# Confirm exact original collider sizes were NEVER widened
	var expected_sizes := {
		"RelayCol": Vector3(1.5, 2.8, 1.5),
		"PillarCol0": Vector3(1.45, 2.35, 1.45),
		"PillarCol1": Vector3(1.45, 2.35, 1.45),
		"PillarCol2": Vector3(1.45, 2.35, 1.45),
		"PillarCol3": Vector3(1.45, 2.35, 1.45),
		"NorthArchColLCol": Vector3(0.95, 4.6, 0.95),
		"NorthArchColRCol": Vector3(0.95, 4.6, 0.95),
		"DiagnosticPedestalCol": Vector3(0.58, 1.25, 0.46),
		"ElianCol": Vector3(0.56, 1.75, 0.56),
	}
	var col_aabbs: Dictionary = {}
	for child in static_body.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			var cs := child as CollisionShape3D
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			col_aabbs[cs.name] = AABB(cs.position - sz * 0.5, sz)
			if expected_sizes.has(cs.name):
				check(sz.is_equal_approx(expected_sizes[cs.name]), "original collider %s unchanged (got %s)" % [cs.name, str(sz)])

	# Confirm EVERY solid architectural box/prism in plaza_art sits strictly inside its original collider
	var audit_boxes: Array[Dictionary] = enc.plaza_art.get_solid_audit_boxes()
	check(audit_boxes.size() >= 40, "plaza solid audit recorded all architectural pieces (%d)" % audit_boxes.size())
	var eps := 0.005
	var overflow_count := 0
	for entry: Dictionary in audit_boxes:
		var cname: String = str(entry.collider)
		if not col_aabbs.has(cname):
			overflow_count += 1
			check(false, "missing collider %s for solid audit piece" % cname)
			continue
		var ca: AABB = col_aabbs[cname]
		var va: AABB = entry.aabb
		var inside: bool = (
			va.position.x >= ca.position.x - eps and va.end.x <= ca.end.x + eps
			and va.position.y >= ca.position.y - eps and va.end.y <= ca.end.y + eps
			and va.position.z >= ca.position.z - eps and va.end.z <= ca.end.z + eps
		)
		if not inside:
			overflow_count += 1
			check(false, "visible solid %s exceeds collider %s: vis=%s col=%s" % [cname, cname, str(va), str(ca)])
	check(overflow_count == 0, "all solid plaza geometry fits strictly inside original colliders (overflows=%d)" % overflow_count)

	# Real 3D physics raycast vs visible triangle intersection on the Alba Relay (base, ribs, core, rings)
	var space := enc.get_world_3d().direct_space_state
	var relay_nodes: Array[MeshInstance3D] = enc.plaza_art.get_relay_mesh_nodes()
	check(relay_nodes.size() >= 4, "relay visible mesh nodes exposed for ray audit (%d)" % relay_nodes.size())
	var relay_mismatch := 0
	var relay_hits := 0
	for ry: float in [0.12, 0.33, 0.60, 1.15, 1.90, 2.48]:
		for rx: float in [0.0, 0.20, 0.45, 0.72, 0.80, 0.95, 1.25]:
			var p_from: Vector3 = enc.to_global(Vector3(rx, ry, 1.2))
			var p_to: Vector3 = enc.to_global(Vector3(rx, ry, -4.4))
			var vis_hit: bool = _ray_hits_mesh_nodes(p_from, p_to, relay_nodes)
			var q := PhysicsRayQueryParameters3D.create(p_from, p_to, 1)
			var phys_res: Dictionary = space.intersect_ray(q)
			var phys_hit: bool = not phys_res.is_empty()
			if vis_hit:
				relay_hits += 1
			if vis_hit and not phys_hit:
				relay_mismatch += 1
				check(false, "Relay ray at x=%.2f y=%.2f hit visible mesh without hitting RelayCol!" % [rx, ry])
			if rx >= 0.80:
				check(not vis_hit and not phys_hit, "Relay ray outside collider (x=%.2f y=%.2f) misses BOTH visible mesh and RelayCol" % [rx, ry])
	# Diagonal rays brushing RelayCol corners at base height
	for diag_r: float in [0.68, 0.82]:
		var d_from: Vector3 = enc.to_global(Vector3(diag_r, 0.14, -1.6 + 2.5))
		var d_to: Vector3 = enc.to_global(Vector3(diag_r, 0.14, -1.6 - 2.5))
		var d_vis: bool = _ray_hits_mesh_nodes(d_from, d_to, relay_nodes)
		var d_phys: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(d_from, d_to, 1)).is_empty()
		if d_vis and not d_phys:
			relay_mismatch += 1
	check(relay_hits >= 12 and relay_mismatch == 0, "Relay visible-vs-collider 3D raycast audit passed (vis_hits=%d, mismatches=%d)" % [relay_hits, relay_mismatch])

	# Verify PillarCol0 and DiagnosticPedestalCol physics ray boundaries align with visual bounds
	var p0_in: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(enc.to_global(Vector3(-5.2 + 0.68, 1.0, -1.5)), enc.to_global(Vector3(-5.2 + 0.68, 1.0, -5.5)), 1)).is_empty()
	var p0_out: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(enc.to_global(Vector3(-5.2 + 0.80, 1.0, -1.5)), enc.to_global(Vector3(-5.2 + 0.80, 1.0, -5.5)), 1)).is_empty()
	check(p0_in and not p0_out, "PillarCol0 raycast boundary matches visual half-extent (0.725m)")
	var ped_in: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(enc.to_global(Vector3(-1.35 + 0.25, 0.60, 2.6)), enc.to_global(Vector3(-1.35 + 0.25, 0.60, 0.4)), 1)).is_empty()
	var ped_out: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(enc.to_global(Vector3(-1.35 + 0.35, 0.60, 2.6)), enc.to_global(Vector3(-1.35 + 0.35, 0.60, 0.4)), 1)).is_empty()
	check(ped_in and not ped_out, "DiagnosticPedestalCol raycast boundary matches visual half-extent (0.29m)")


func _verify_relay_visuals(enc: Node3D, expected_phase: String, label: String) -> void:
	check(is_instance_valid(enc.relay_core_mat) and is_instance_valid(enc.relay_ring_mat), "%s relay materials exist" % label)
	if not is_instance_valid(enc.relay_core_mat) or not is_instance_valid(enc.relay_ring_mat):
		return
	if expected_phase == "victory":
		check(enc.relay_core_mat.albedo_color.is_equal_approx(Color("#29dff0")) and enc.relay_core_mat.emission.is_equal_approx(Color("#29dff0")), "%s relay core turns victory cyan (got %s)" % [label, str(enc.relay_core_mat.albedo_color)])
		check(is_equal_approx(enc.relay_core_mat.emission_energy_multiplier, 1.35), "%s relay core victory emission == 1.35 (got %.3f)" % [label, enc.relay_core_mat.emission_energy_multiplier])
		check(enc.relay_ring_mat.albedo_color.is_equal_approx(Color("#f0cf7b")) and enc.relay_ring_mat.emission.is_equal_approx(Color("#f0cf7b")), "%s relay ring turns victory gold (got %s)" % [label, str(enc.relay_ring_mat.albedo_color)])
		check(is_equal_approx(enc.relay_ring_mat.emission_energy_multiplier, 1.15), "%s relay ring victory emission == 1.15 (got %.3f)" % [label, enc.relay_ring_mat.emission_energy_multiplier])
		check(enc.citizen_badge.text.find("A salvo") >= 0, "%s Elian badge shows 'A salvo' (got '%s')" % [label, enc.citizen_badge.text])
	elif expected_phase == "defeat":
		check(enc.relay_core_mat.albedo_color.is_equal_approx(Color("#d94a44")) and enc.relay_core_mat.emission.is_equal_approx(Color("#d94a44")), "%s relay core turns defeat red (got %s)" % [label, str(enc.relay_core_mat.albedo_color)])
		check(is_equal_approx(enc.relay_core_mat.emission_energy_multiplier, 0.42), "%s relay core defeat emission == 0.42 (got %.3f)" % [label, enc.relay_core_mat.emission_energy_multiplier])
		check(enc.relay_ring_mat.albedo_color.is_equal_approx(Color("#5d3840")) and enc.relay_ring_mat.emission.is_equal_approx(Color("#5d3840")), "%s relay ring turns defeat dark crimson (got %s)" % [label, str(enc.relay_ring_mat.albedo_color)])
		check(is_equal_approx(enc.relay_ring_mat.emission_energy_multiplier, 0.25), "%s relay ring defeat emission == 0.25 (got %.3f)" % [label, enc.relay_ring_mat.emission_energy_multiplier])


func _verify_deformed_vertex_grounding_all_lods(enc: Node3D, dt: float) -> void:
	## Audits:
	##   A) Dense parity between spatial XZ floor grid and reference Geometry3D.ray_intersects_triangle
	##      across >6,500 queries (full plaza + perimeter + outside-grid + curb/medallion seams + varied ray_top_y)
	##      with detail_batch_node.visible ON and OFF (max_err <= 0.1 mm, 0 false hits).
	##   B) Stationary detail OFF<->ON cache invalidation & narrow copper curb straddling (e.g. Kael at
	##      XZ (1.38, 8.9), yaw=PI/2) across ALL 3 LODs (0, 1, 2).
	##   C) 100% of active-LOD deformed (LBS-skinned) vertices against exact vertical rays onto visible
	##      pavement/medallion across movement and full animation transitions in LOD0, LOD1, LOD2.
	var med_pos: Vector3 = enc.to_global(enc.CITIZEN_POS)
	var med_y0: float = enc.plaza_art.raycast_visible_floor_y(med_pos)
	check(med_y0 >= 0.038 and med_y0 <= 0.048, "vertical ray hits raised central medallion top under Elian (y=%.4fm)" % med_y0)
	check(enc.plaza_art.get_walkable_floor_triangle_count() >= 40, "visible floor triangle cache populated (%d tris)" % enc.plaza_art.get_walkable_floor_triangle_count())

	# A) Dense floor parity: full 2D grid ([-13,+13]x[-14,+14.5] @ 0.5m) + seams + borders + outside-grid + varied ray_top_y
	var max_parity_err: float = 0.0
	var parity_queries: int = 0
	var parity_mismatches: int = 0
	var worst_parity_desc: String = ""
	var special_pts: Array[Vector3] = [
		Vector3(-1.132999629, 0.0, 5.849953512),
		Vector3(-11.1, 0.0, -10.9),
		Vector3(1.13, 0.0, 8.9),
		Vector3(1.18, 0.0, 8.9),
		Vector3(1.23, 0.0, 8.9),
		Vector3(1.231, 0.0, 8.9),
		Vector3(-1.18, 0.0, 8.9),
		Vector3(-12.5, 0.0, -13.5),
		Vector3(12.5, 0.0, 14.5),
		Vector3(-15.0, 0.0, 0.0),
		Vector3(15.0, 0.0, 16.0),
		Vector3(0.0, 0.0, -16.0),
		Vector3(0.0, 0.0, 1.5),
	]
	for k in range(32):
		var ang := TAU * float(k) / 32.0
		for rad: float in [3.05, 3.12, 4.25, 4.32]:
			special_pts.append(Vector3(cos(ang) * rad, 0.0, -0.6 + sin(ang) * rad))

	for detail_on: bool in [true, false]:
		enc.plaza_art.detail_batch_node.visible = detail_on
		for xi in range(53):
			var lx: float = -13.0 + float(xi) * 0.5
			for zi in range(58):
				var lz: float = -14.0 + float(zi) * 0.5
				var wpt: Vector3 = enc.to_global(Vector3(lx, 0.0, lz))
				var fast_y: float = enc.plaza_art.raycast_visible_floor_y(wpt)
				var ref_y: float = enc.plaza_art.raycast_visible_floor_y_exact(wpt)
				var err: float = absf(fast_y - ref_y)
				parity_queries += 1
				if err > 0.0001:
					parity_mismatches += 1
				if err > max_parity_err:
					max_parity_err = err
					worst_parity_desc = "detail=%s local=(%.4f,%.4f) fast=%.5f exact=%.5f" % [str(detail_on), lx, lz, fast_y, ref_y]
		for sp: Vector3 in special_pts:
			var wpt: Vector3 = enc.to_global(sp)
			for rtop: float in [0.01, 0.02, 0.03, 0.04, 0.045, 0.45, 2.0]:
				var fast_y: float = enc.plaza_art.raycast_visible_floor_y(wpt, rtop)
				var ref_y: float = enc.plaza_art.raycast_visible_floor_y_exact(wpt, rtop)
				var err: float = absf(fast_y - ref_y)
				parity_queries += 1
				if err > 0.0001:
					parity_mismatches += 1
				if err > max_parity_err:
					max_parity_err = err
					worst_parity_desc = "detail=%s local=%s rtop=%.3f fast=%.5f exact=%.5f" % [str(detail_on), str(sp), rtop, fast_y, ref_y]
	enc.plaza_art.detail_batch_node.visible = true
	check(parity_mismatches == 0 and max_parity_err <= 0.0001, "dense floor parity across %d queries (mismatches=%d max_err=%.6fm %s)" % [parity_queries, parity_mismatches, max_parity_err, worst_parity_desc])
	check(absf(enc.plaza_art.raycast_visible_floor_y(enc.to_global(Vector3(-1.132999629, 0.0, 5.849953512))) - enc.global_position.y) <= 0.0001, "exact seam repro (-1.133, 5.850) has zero false curb hit")
	check(absf(enc.plaza_art.raycast_visible_floor_y(enc.to_global(Vector3(-11.1, 0.0, -10.9))) - enc.global_position.y) <= 0.0001, "exact border repro (-11.1, -10.9) has zero false strip hit")

	var worst_pen: float = 0.0
	var worst_clr: float = 0.0
	var total_samples: int = 0
	var saved_k_pos: Vector3 = enc.kael.global_position
	var saved_k_rot: Vector3 = enc.kael.rotation
	var saved_v_pos: Vector3 = enc.vesper.global_position
	var saved_v_rot: Vector3 = enc.vesper.rotation

	# B) Stationary detail OFF<->ON cache invalidation & copper curb straddling across ALL 3 LODs
	#    Exact repro: Kael stationary at XZ (1.38, 8.9), yaw=PI/2 overhanging 10 cm curb (y=0.026 m)
	for lv in range(3):
		enc.kael.rig_ctrl.select_lod(lv)
		enc.vesper.rig_ctrl.select_lod(lv)
		enc.kael.global_position = enc.to_global(Vector3(1.38, 0.0, 8.9))
		enc.kael.rotation = Vector3(0.0, PI * 0.5, 0.0)
		enc.vesper.global_position = enc.to_global(Vector3(-1.38, 0.0, 8.9))
		enc.vesper.rotation = Vector3(0.0, -PI * 0.5, 0.0)
		enc.plaza_art.detail_batch_node.visible = true
		enc.kael.rig_ctrl.reset_pose()
		enc.vesper.rig_ctrl.reset_pose()
		enc.kael.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		enc.vesper.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		# Check BEFORE toggle (catches pre-toggle narrow-curb overhang penetration)
		var aud_on0: Dictionary = enc.kael.compute_exact_skinned_ground_audit()
		var aud_v_on0: Dictionary = enc.vesper.compute_exact_skinned_ground_audit()
		total_samples += 2
		worst_pen = maxf(worst_pen, maxf(float(aud_on0.max_penetration_m), float(aud_v_on0.max_penetration_m)))
		check(float(aud_on0.max_penetration_m) <= 0.004, "Kael LOD%d curb-straddle pre-toggle zero penetration (pen=%.4fm)" % [lv, float(aud_on0.max_penetration_m)])
		check(float(aud_v_on0.max_penetration_m) <= 0.004, "Vesper LOD%d curb-straddle pre-toggle zero penetration (pen=%.4fm)" % [lv, float(aud_v_on0.max_penetration_m)])
		# Toggle detail ON -> OFF while completely stationary: MUST invalidate cache immediately
		var misses_before_off: int = enc.kael.rig_ctrl.ground_cache_misses
		enc.plaza_art.detail_batch_node.visible = false
		enc.kael.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		enc.vesper.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		var aud_off: Dictionary = enc.kael.compute_exact_skinned_ground_audit()
		total_samples += 1
		worst_pen = maxf(worst_pen, float(aud_off.max_penetration_m))
		check(enc.kael.rig_ctrl.ground_cache_misses > misses_before_off, "Kael LOD%d stationary detail ON->OFF invalidates grounding cache immediately" % lv)
		check(float(aud_off.max_penetration_m) <= 0.004 and float(aud_off.min_clearance_m) <= 0.015, "Kael LOD%d stationary detail ON->OFF settles cleanly on y=0 (pen=%.4fm clr=%.4fm)" % [lv, float(aud_off.max_penetration_m), float(aud_off.min_clearance_m)])
		# Toggle detail OFF -> ON while completely stationary: MUST invalidate cache immediately (zero 25 mm curb sinking!)
		var misses_before_on: int = enc.kael.rig_ctrl.ground_cache_misses
		enc.plaza_art.detail_batch_node.visible = true
		enc.kael.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		enc.vesper.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		var aud_on1: Dictionary = enc.kael.compute_exact_skinned_ground_audit()
		var aud_v_on1: Dictionary = enc.vesper.compute_exact_skinned_ground_audit()
		total_samples += 2
		worst_pen = maxf(worst_pen, maxf(float(aud_on1.max_penetration_m), float(aud_v_on1.max_penetration_m)))
		check(enc.kael.rig_ctrl.ground_cache_misses > misses_before_on, "Kael LOD%d stationary detail OFF->ON invalidates grounding cache immediately" % lv)
		check(float(aud_on1.max_penetration_m) <= 0.004, "Kael LOD%d stationary detail OFF->ON zero curb penetration (pen=%.4fm)" % [lv, float(aud_on1.max_penetration_m)])
		check(float(aud_v_on1.max_penetration_m) <= 0.004, "Vesper LOD%d stationary detail OFF->ON zero curb penetration (pen=%.4fm)" % [lv, float(aud_v_on1.max_penetration_m)])
		# Exact zero-delta call on curb hits cache, while ANY micro-displacement/micro-yaw MUST invalidate immediately!
		var hits_exact_before: int = enc.kael.rig_ctrl.ground_cache_hits
		enc.kael.rig_ctrl._ground_rig_to_floor("idle", 0.0)
		check(enc.kael.rig_ctrl.ground_cache_hits > hits_exact_before, "Kael LOD%d exact zero-delta call on curb hits cache" % lv)

		# Exact AG-050-OPT border micro-displacement repro: Kael yaw=PI/2, z=8.9, x=1.220 -> 1.2207 m (0.7 mm)
		# Plus micro-shift / micro-yaw / pose-change stress sweep across detail ON -> OFF -> ON
		enc.kael.global_position = enc.to_global(Vector3(1.220, 0.0, 8.9))
		enc.kael.rotation = Vector3(0.0, PI * 0.5, 0.0)
		enc.plaza_art.detail_batch_node.visible = true
		enc.kael.rig_ctrl.reset_pose()
		enc.kael.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		var misses_before_micro: int = enc.kael.rig_ctrl.ground_cache_misses
		enc.kael.global_position = enc.to_global(Vector3(1.2207, 0.0, 8.9))
		enc.kael.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		var cached_rig_y: float = enc.kael.rig_ctrl.rig.position.y
		var aud_micro: Dictionary = enc.kael.compute_exact_skinned_ground_audit()
		# Force fresh calculation on the exact same state and verify cached == fresh
		enc.kael.rig_ctrl._gcache_valid = false
		enc.kael.rig_ctrl._ground_rig_to_floor("idle", 0.0)
		var fresh_rig_y: float = enc.kael.rig_ctrl.rig.position.y
		var cached_fresh_diff: float = absf(cached_rig_y - fresh_rig_y)
		total_samples += 1
		worst_pen = maxf(worst_pen, float(aud_micro.max_penetration_m))
		check(enc.kael.rig_ctrl.ground_cache_misses > misses_before_micro, "Kael LOD%d 0.7mm border shift (1.220->1.2207) invalidates near-edge cache" % lv)
		check(cached_fresh_diff <= 0.0005, "Kael LOD%d 0.7mm border shift cached==fresh (diff=%.6fm)" % [lv, cached_fresh_diff])
		check(float(aud_micro.max_penetration_m) <= 0.004, "Kael LOD%d 0.7mm border shift zero curb penetration (pen=%.4fm)" % [lv, float(aud_micro.max_penetration_m)])

		# Micro-yaw (0.002 rad) + micro-XZ (0.5 mm) + pose-change (idle -> alert -> defeated) sweep on curb & medallion edges
		for det_state: bool in [true, false, true]:
			enc.plaza_art.detail_batch_node.visible = det_state
			for step_case: Array in [
				[Vector3(1.2204, 0.0, 8.9), PI * 0.5 + 0.002, "idle"],
				[Vector3(1.2209, 0.0, 8.9005), PI * 0.5 - 0.002, "alert"],
				[Vector3(1.2212, 0.0, 8.9), PI * 0.5, "defeated"],
				[Vector3(3.0996, 0.0, -0.6), 0.002, "idle"],
				[Vector3(3.1003, 0.0, -0.6), -0.002, "chase"],
			]:
				enc.kael.global_position = enc.to_global(step_case[0])
				enc.kael.rotation = Vector3(0.0, float(step_case[1]), 0.0)
				enc.kael.rig_ctrl.step_animation(dt, str(step_case[2]), 0.0, false)
				var y_cached: float = enc.kael.rig_ctrl.rig.position.y
				var aud_edge: Dictionary = enc.kael.compute_exact_skinned_ground_audit()
				enc.kael.rig_ctrl._gcache_valid = false
				enc.kael.rig_ctrl._ground_rig_to_floor(str(step_case[2]), 0.0)
				var y_fresh: float = enc.kael.rig_ctrl.rig.position.y
				total_samples += 1
				worst_pen = maxf(worst_pen, float(aud_edge.max_penetration_m))
				check(absf(y_cached - y_fresh) <= 0.0005, "Kael LOD%d det=%s edge micro-step cached==fresh (diff=%.6fm)" % [lv, str(det_state), absf(y_cached - y_fresh)])
				check(float(aud_edge.max_penetration_m) <= 0.004, "Kael LOD%d det=%s edge micro-step zero penetration (pen=%.4fm)" % [lv, str(det_state), float(aud_edge.max_penetration_m)])

		# Proven uniform courtyard interior: stationary Idle hits tolerant cache cleanly across frames
		enc.plaza_art.detail_batch_node.visible = true
		enc.kael.global_position = enc.to_global(Vector3(5.5, 0.0, 5.5))
		enc.kael.rotation = Vector3.ZERO
		enc.kael.rig_ctrl.reset_pose()
		enc.kael.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		var hits_uni_before: int = enc.kael.rig_ctrl.ground_cache_hits
		for _u in range(4):
			enc.kael.rig_ctrl.step_animation(dt, "idle", 0.0, false)
		check(enc.kael.rig_ctrl.ground_cache_hits > hits_uni_before, "Kael LOD%d proven uniform courtyard interior hits grounding cache" % lv)

	enc.kael.rotation = saved_k_rot
	enc.vesper.rotation = saved_v_rot

	for lv in range(3):
		enc.kael.rig_ctrl.select_lod(lv)
		enc.vesper.rig_ctrl.select_lod(lv)
		enc.citizen_rig.select_lod(lv)
		enc.plaza_art.detail_batch_node.visible = (lv < 2)
		var med_y_lv: float = enc.plaza_art.raycast_visible_floor_y(med_pos)
		check(is_equal_approx(med_y_lv, med_y0), "medallion visible floor height LOD-invariant at LOD%d (%.4f vs %.4f)" % [lv, med_y_lv, med_y0])

		# 1) Elian full transitions on raised medallion: idle -> crouch -> cheer -> idle
		enc.citizen_rig.reset_pose()
		for pose_step: Array in [["idle", 0.15, false], ["crouch", 0.45, false], ["cheer", 0.35, true], ["idle", 0.45, false]]:
			var mode_s: String = str(pose_step[0])
			var dur: float = float(pose_step[1])
			var is_hop: bool = bool(pose_step[2])
			var n_steps: int = maxi(2, ceili(dur * float(hz)))
			var mid_step: int = n_steps / 2
			for s in range(n_steps):
				enc.citizen_rig.step_animation(dt, mode_s, 0.0, false)
				if s == mid_step or s == n_steps - 1:
					var aud: Dictionary = enc.citizen_rig.compute_exact_skinned_ground_audit()
					total_samples += 1
					var pen: float = float(aud.max_penetration_m)
					var clr: float = float(aud.min_clearance_m)
					worst_pen = maxf(worst_pen, pen)
					if not is_hop:
						worst_clr = maxf(worst_clr, clr)
					check(pen <= 0.004, "Elian LOD%d %s zero medallion penetration (pen=%.4fm vis_y=%.4f min_v=%.4f)" % [lv, mode_s, pen, float(aud.visible_floor_y), float(aud.min_vertex_world_y)])
					if not is_hop:
						check(clr >= -0.004 and clr <= 0.020, "Elian LOD%d %s grounded flush on medallion (clr=%.4fm)" % [lv, mode_s, clr])

		# 2) Kael & Vesper moving across medallion steps & courtyard + full state transitions:
		#    sabotage -> alert -> chase (walking across step edges + telegraph) -> retreat (moving) -> defeated
		var start_spots := [enc.to_global(Vector3(-2.35, 0.0, -3.2)), enc.to_global(Vector3(2.85, 0.0, -0.6))]
		var move_dirs := [Vector3(-0.6, 0.0, 0.8).normalized(), Vector3(1.0, 0.0, 0.25).normalized()]
		for actor_idx in range(2):
			var actor: CharacterBody3D = enc.kael if actor_idx == 0 else enc.vesper
			var aname: String = actor.display_name
			actor.global_position = start_spots[actor_idx]
			actor.rig_ctrl.reset_pose()
			var seq := [
				["sabotage", 0.0, false, 0.15, false],
				["alert", 0.0, false, 0.25, false],
				["chase", 2.4, false, 0.40, true],
				["chase", 0.6, true, 0.30, true],
				["retreat", 2.8, false, 0.40, true],
				["defeated", 0.0, false, 0.60, false],
			]
			for st_item: Array in seq:
				var pm: String = str(st_item[0])
				var spd: float = float(st_item[1])
				var tlg: bool = bool(st_item[2])
				var dur: float = float(st_item[3])
				var do_move: bool = bool(st_item[4])
				var n_steps: int = maxi(2, ceili(dur * float(hz)))
				var mid_step: int = n_steps / 2
				for s in range(n_steps):
					if do_move:
						actor.global_position += move_dirs[actor_idx] * (spd * dt)
					actor.rig_ctrl.step_animation(dt, pm, spd, tlg)
					if s == mid_step or s == n_steps - 1:
						var aud: Dictionary = actor.compute_exact_skinned_ground_audit()
						total_samples += 1
						var pen: float = float(aud.max_penetration_m)
						var clr: float = float(aud.min_clearance_m)
						worst_pen = maxf(worst_pen, pen)
						worst_clr = maxf(worst_clr, clr)
						check(pen <= 0.004, "%s LOD%d %s zero pavement penetration (pen=%.4fm vis_y=%.4f min_v=%.4f)" % [aname, lv, pm, pen, float(aud.visible_floor_y), float(aud.min_vertex_world_y)])
						check(clr >= -0.004 and clr <= 0.025, "%s LOD%d %s grounded on visible pavement (clr=%.4fm)" % [aname, lv, pm, clr])

	# Restore LOD0 & spawn positions cleanly
	enc.kael.global_position = saved_k_pos
	enc.vesper.global_position = saved_v_pos
	enc.kael.rig_ctrl.select_lod(0)
	enc.vesper.rig_ctrl.select_lod(0)
	enc.citizen_rig.select_lod(0)
	enc.plaza_art.detail_batch_node.visible = true
	enc.reset_encounter_state()
	print("GROUND_AUDIT [%dHz] samples=%d worst_penetration=%.4fm worst_clearance=%.4fm parity_err=%.6fm (all 3 LODs, movement + transitions)" % [hz, total_samples, worst_pen, worst_clr, max_parity_err])


func _run() -> void:
	var enc: Node3D = load("res://scenes/aurora_grey_veil_encounter.tscn").instantiate()
	var player := _make_player(enc.PLAYER_SPAWN)
	root.add_child(enc)
	root.add_child(player)
	enc.player_ref = player
	await wait_ticks(0.1)
	var dt: float = 1.0 / float(hz)

	# ------------------------------------------------------------------
	# 1. Compatibility, full-scene Active vs Max PBR budget (incl. real Player & VFX/halos),
	#    53-bone rigged characters, shared materials & LOD
	check(enc.find_children("*", "Light3D", true, false).is_empty(), "zero dynamic Light3D in encounter")
	for mi: MeshInstance3D in enc.find_children("*", "MeshInstance3D", true, false):
		check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "shadowless mesh " + mi.name)

	# Measure full scene WITH real player avatar (explorer-lod.glb) + active VFX vs theoretical max at LOD0 & LOD2
	var demo_probe: Node3D = load("res://scenes/aurora_grey_veil_demo.tscn").instantiate()
	root.add_child(demo_probe)
	await wait_ticks(0.05)
	demo_probe.avatar.position = Vector3(0.0, 0.08, 4.0)
	demo_probe.encounter.kael.rig_ctrl.select_lod(0)
	demo_probe.encounter.vesper.rig_ctrl.select_lod(0)
	demo_probe.encounter.citizen_rig.select_lod(0)
	demo_probe.encounter.plaza_art.detail_batch_node.visible = true
	var demo_budget_disc: Dictionary = demo_probe.encounter.get_art_budget_report(demo_probe.avatar)
	# Activate combat inside arena range with live shield + pulse + telegraph to measure active combat budget at LOD0
	demo_probe.encounter.activate_external(demo_probe.avatar)
	for i in range(ceili(1.05 * float(hz))):
		demo_probe.encounter.step_encounter(dt, demo_probe.avatar)
	demo_probe.encounter.cast_arcane_shield()
	demo_probe.encounter.cast_energy_pulse(Vector3.FORWARD)
	demo_probe.encounter.kael.telegraph_active = true
	demo_probe.encounter.kael._animate_pose(dt, 0.0)
	demo_probe.encounter.kael.rig_ctrl.select_lod(0)
	demo_probe.encounter.vesper.rig_ctrl.select_lod(0)
	demo_probe.encounter.citizen_rig.select_lod(0)
	demo_probe.encounter.plaza_art.detail_batch_node.visible = true
	var demo_budget_combat: Dictionary = demo_probe.encounter.get_art_budget_report(demo_probe.avatar)
	check(int(demo_budget_combat.vfx_active_tris) > 0 and int(demo_budget_combat.halos_active_tris) > 0, "active combat budget includes live VFX (%d tris) and attack telegraph halo (%d tris)" % [int(demo_budget_combat.vfx_active_tris), int(demo_budget_combat.halos_active_tris)])
	# Also measure LOD2 full-scene active budget with player
	demo_probe.encounter.kael.rig_ctrl.select_lod(2)
	demo_probe.encounter.vesper.rig_ctrl.select_lod(2)
	demo_probe.encounter.citizen_rig.select_lod(2)
	demo_probe.encounter.plaza_art.detail_batch_node.visible = false
	var demo_budget_lod2: Dictionary = demo_probe.encounter.get_art_budget_report(demo_probe.avatar)
	demo_probe.queue_free()
	await wait_ticks(0.05)

	var budget: Dictionary = enc.get_art_budget_report()
	check(int(budget.plaza_lod0_tris) > 800 and int(budget.plaza_lod0_tris) <= int(budget.cap_plaza_lod0_tris), "plaza LOD0 triangles within explicit cap <= %d (got %d)" % [int(budget.cap_plaza_lod0_tris), int(budget.plaza_lod0_tris)])
	check(int(budget.plaza_lod1_tris) < int(budget.plaza_lod0_tris), "plaza far LOD reduces triangles (%d -> %d)" % [int(budget.plaza_lod0_tris), int(budget.plaza_lod1_tris)])
	check(int(budget.enc_active_tris) <= int(budget.cap_enc_lod0_active_tris), "encounter LOD0 active tris within cap <= %d (got %d)" % [int(budget.cap_enc_lod0_active_tris), int(budget.enc_active_tris)])
	check(int(budget.enc_max_tris) <= int(budget.cap_enc_lod0_max_tris), "encounter LOD0 theoretical max tris within cap <= %d (got %d)" % [int(budget.cap_enc_lod0_max_tris), int(budget.enc_max_tris)])
	check(int(demo_budget_disc.player_active_tris) >= 9000, "full-scene audit includes real player avatar (%d tris)" % int(demo_budget_disc.player_active_tris))
	check(int(demo_budget_combat.scene_active_tris) <= int(demo_budget_combat.cap_scene_lod0_active_tris), "full-scene active combat (incl. player+active VFX/halos) <= %d (got %d)" % [int(demo_budget_combat.cap_scene_lod0_active_tris), int(demo_budget_combat.scene_active_tris)])
	check(int(demo_budget_combat.scene_max_tris) <= int(demo_budget_combat.cap_scene_lod0_max_tris), "full-scene theoretical max (incl. player+ALL VFX/halos ON) <= %d (got %d)" % [int(demo_budget_combat.cap_scene_lod0_max_tris), int(demo_budget_combat.scene_max_tris)])
	check(int(demo_budget_combat.scene_max_tris) > int(demo_budget_combat.scene_active_tris), "theoretical max (%d) cleanly distinguished above active combat (%d)" % [int(demo_budget_combat.scene_max_tris), int(demo_budget_combat.scene_active_tris)])
	check(int(demo_budget_lod2.enc_active_tris) <= int(demo_budget_lod2.cap_enc_lod2_active_tris) and int(demo_budget_lod2.scene_active_tris) <= int(demo_budget_lod2.cap_scene_lod2_active_tris), "LOD2 active budget bounded (enc=%d, scene=%d)" % [int(demo_budget_lod2.enc_active_tris), int(demo_budget_lod2.scene_active_tris)])
	check(int(demo_budget_combat.scene_max_verts) <= int(demo_budget_combat.cap_scene_lod0_max_verts), "full-scene max vertices within explicit cap <= %d (got %d)" % [int(demo_budget_combat.cap_scene_lod0_max_verts), int(demo_budget_combat.scene_max_verts)])
	check(int(demo_budget_combat.scene_active_surfs) <= int(demo_budget_combat.cap_scene_active_surfaces) and int(demo_budget_combat.scene_max_surfs) <= int(demo_budget_combat.cap_scene_max_surfaces), "full-scene active (%d) and max (%d) surfaces within caps" % [int(demo_budget_combat.scene_active_surfs), int(demo_budget_combat.scene_max_surfs)])
	check(str(budget.body_lod_note) == "index_only_shared_vertex_buffer", "explicitly documents index-only body LODs (no false vertex memory savings)")
	check(int(budget.plaza_shared_materials) <= 10 and int(budget.rig_shared_materials) <= 10, "shared PBR material palettes stay compact")
	check(enc.kael != null and enc.vesper != null and enc.citizen_rig != null, "Kael, Vesper, and Elian rigged characters created")
	check(enc.kael.display_name == "Kael" and enc.vesper.display_name == "Vesper", "distinct villain names")
	check(enc.kael.max_hp != enc.vesper.max_hp and enc.kael.preferred_range < enc.vesper.preferred_range, "distinct villain stats and preferred ranges")
	check(enc.kael.visor_color != enc.vesper.visor_color and enc.kael.personality_note != enc.vesper.personality_note, "distinct villain identities")
	check(is_equal_approx(enc.kael.windup_duration, 0.55) and is_equal_approx(enc.vesper.windup_duration, 0.65), "attack telegraph timings preserved (Kael=0.55s, Vesper=0.65s)")
	for rig_node: Node3D in [enc.kael.rig_ctrl, enc.vesper.rig_ctrl, enc.citizen_rig]:
		check(rig_node.skeleton != null and rig_node.skeleton.get_bone_count() == 53, "%s uses 53-bone natural humanoid skeleton" % rig_node.name)
		check(rig_node.animation != null and rig_node.animation.has_animation("Idle") and rig_node.animation.has_animation("Walk") and rig_node.animation.has_animation("Jog_Fwd"), "%s has Idle/Walk/Jog_Fwd clips" % rig_node.name)
		check(rig_node.lod_triangle_counts[0] > rig_node.lod_triangle_counts[1] and rig_node.lod_triangle_counts[1] > rig_node.lod_triangle_counts[2], "%s LODs strictly decrease (%s)" % [rig_node.name, str(rig_node.lod_triangle_counts)])
		check(rig_node.lod_triangle_counts[2] <= 1900, "%s far LOD2 <= 1900 tris (got %d)" % [rig_node.name, rig_node.lod_triangle_counts[2]])
		check(rig_node.body_mat.normal_enabled and rig_node.body_mat.normal_texture != null, "%s body uses PBR normal map" % rig_node.name)
	# Verify distance LOD switching + hysteresis for characters and plaza
	enc.update_art_lod(enc.to_global(Vector3(0.0, 1.5, 1.5)))
	check(enc.citizen_rig.selected_level == 0 and enc.plaza_art.detail_visible, "close camera selects LOD0 + plaza detail")
	enc.update_art_lod(enc.to_global(Vector3(0.0, 1.5, 10.5)))
	check(enc.citizen_rig.selected_level == 1, "mid camera selects character LOD1")
	enc.update_art_lod(enc.to_global(Vector3(0.0, 2.0, 24.0)))
	check(enc.citizen_rig.selected_level == 2 and not enc.plaza_art.detail_visible, "far camera selects character LOD2 and hides plaza fine detail")
	enc.update_art_lod(enc.to_global(Vector3(0.0, 1.5, 1.5)))
	check(enc.citizen_rig.selected_level == 0 and enc.plaza_art.detail_visible, "returning close restores LOD0 + plaza detail")

	# Audit visible geometry vs original colliders (AABB containment + 3D physics raycasts)
	_verify_visible_vs_colliders(enc)

	# Full-mesh deformed-vertex + vertical-ray grounding audit across ALL 3 LODs and full transitions
	_verify_deformed_vertex_grounding_all_lods(enc, dt)

	# Baseline standing skeletal height & floor contact check (zero floor sinking)
	enc.step_encounter(dt, player)
	var kael_stand: Dictionary = enc.kael.get_pose_metrics()
	var vesper_stand: Dictionary = enc.vesper.get_pose_metrics()
	var elian_stand: Dictionary = enc.citizen_rig.get_pose_metrics()
	check(float(kael_stand.min_support_y) >= -0.005 and float(kael_stand.min_support_y) <= 0.025, "Kael standing grounded flush on visible pavement (clr=%.4f)" % float(kael_stand.min_support_y))
	check(float(vesper_stand.min_support_y) >= -0.005 and float(vesper_stand.min_support_y) <= 0.025, "Vesper standing grounded flush on visible pavement (clr=%.4f)" % float(vesper_stand.min_support_y))
	check(float(elian_stand.min_support_y) >= -0.005 and float(elian_stand.min_support_y) <= 0.025, "Elian standing grounded flush on visible medallion (clr=%.4f)" % float(elian_stand.min_support_y))

	var aud: Node3D = enc.audio
	check(is_instance_valid(aud) and not aud.audible_output, "headless default has no real audio output")
	check(not aud.play_cue("pulse"), "play_cue refuses playback without output in headless")
	aud.set_audible_output(true)
	aud.set_sound_mode(0)
	check(not aud.play_cue("pulse"), "mute mode blocks audio cues")
	aud.set_sound_mode(2)
	aud.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not aud.play_cue("pulse"), "focus-out blocks audio cues")
	aud.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(aud.play_cue("pulse"), "cue intent accepted when focused with simulated output")
	aud.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not aud.play_cue("shield"), "APPLICATION_PAUSED blocks cues")
	aud.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	paused = true
	check(not aud.play_cue("dash"), "SceneTree.paused blocks cues")
	paused = false
	aud.set_audible_output(false)
	check(not aud.play_cue("pulse"), "loss of audible_output blocks cues")
	aud.set_audible_output(true)

	# ------------------------------------------------------------------
	# 2. Voluntary invitation: walking near NEVER starts unconsented combat
	#    and walking away NEVER causes defeat or teleports the avatar
	# ------------------------------------------------------------------
	check(enc.phase == "discovery" and not enc.invitation_available, "starts in peaceful discovery with no invitation")
	check(enc.kael.state == "sabotage" and enc.vesper.state == "sabotage", "villains start in sabotage state")
	_walk_towards(enc, player, Vector3(0.0, 0.08, 5.2), dt, 2.5)
	check(enc.phase == "discovery", "walking close stays in discovery (no unconsented combat)")
	check(enc.invitation_available and enc.incident_discovered, "walking close surfaces voluntary invitation")
	check(enc.kael.state == "sabotage" and enc.vesper.state == "sabotage", "villains do not attack before player consents")
	check(is_equal_approx(enc.citizen_hp, 100.0) and is_equal_approx(enc.player_hp, 100.0), "zero damage taken while unconsented")
	check(not enc.cast_energy_pulse(Vector3.FORWARD), "powers stay inactive during peaceful discovery")
	check(not enc.cast_arcane_shield(), "shield stays inactive during peaceful discovery")

	# Decline invitation -> stays at exact position, invitation hides
	var pos_before_decline: Vector3 = player.global_position
	check(enc.cancel_encounter("invitation_declined"), "declining voluntary invitation succeeds")
	check(enc.phase == "discovery" and not enc.invitation_available and enc.outcome == "cancelled", "decline returns cleanly to free discovery")
	check(player.global_position.distance_to(pos_before_decline) < 0.001, "declining invitation does NOT teleport avatar")

	# Walk away past INVITE_EXIT_RANGE and back in -> invitation re-offers
	_walk_towards(enc, player, Vector3(0.0, 0.08, 9.5), dt, 2.5)
	check(enc.phase == "discovery" and not enc.invitation_available, "walking away hides invitation and never causes defeat")
	_walk_towards(enc, player, Vector3(0.0, 0.08, 5.2), dt, 2.5)
	check(enc.invitation_available, "returning after leaving re-offers voluntary invitation")

	# Accept invitation -> alert -> combat without teleporting avatar
	var pos_before_accept: Vector3 = player.global_position
	check(enc.accept_invitation(), "accept_invitation starts encounter voluntarily")
	check(enc.phase == "alert", "accepting enters alert phase")
	check(player.global_position.distance_to(pos_before_accept) < 0.001, "accepting invitation does NOT teleport avatar")
	for i in range(ceili(1.05 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.phase == "combat", "alert transitions cleanly to combat")

	# Walk away past DISENGAGE_RANGE -> graceful cancel, NO defeat, NO teleport
	_walk_towards(enc, player, Vector3(0.0, 0.08, 9.9), dt, 3.0)
	var pos_after_leave: Vector3 = player.global_position
	check(enc.phase == "discovery" and enc.outcome == "cancelled" and enc.defeat_reason == "", "walking away during combat disengages cleanly without defeat (phase=%s outcome=%s)" % [enc.phase, enc.outcome])
	check(pos_after_leave.z > 8.8, "walking away preserves avatar world position without teleporting back (z=%.2f)" % pos_after_leave.z)
	check(is_equal_approx(enc.citizen_hp, 100.0) and is_equal_approx(enc.player_hp, 100.0), "disengaging resets encounter vitals cleanly")

	# ------------------------------------------------------------------
	# 3. External activation & return_to_free_play NEVER teleport avatar
	# ------------------------------------------------------------------
	var custom_ext_pos: Vector3 = enc.to_global(Vector3(3.1, 0.08, 4.4))
	player.global_position = custom_ext_pos
	player.velocity = Vector3.ZERO
	check(enc.activate_external(player), "activate_external starts encounter for external host")
	check(enc.phase == "alert", "activate_external enters alert")
	check(player.global_position.distance_to(custom_ext_pos) < 0.001, "activate_external NEVER teleports external avatar")
	check(enc.return_to_free_play(), "return_to_free_play exits cleanly")
	check(enc.phase == "discovery" and enc.outcome == "cancelled", "return_to_free_play restores discovery")
	check(player.global_position.distance_to(custom_ext_pos) < 0.001, "return_to_free_play NEVER teleports external avatar")
	enc.reset_encounter_state()
	check(player.global_position.distance_to(custom_ext_pos) < 0.001, "reset_encounter_state NEVER teleports external avatar")

	# ------------------------------------------------------------------
	# 4. Exact Focus-Loss / Pause Reproduction (2.0 s) & Clean Resumption
	#    Reproduces Dot's exact scenario: shield at ~2.37 s + Vesper aiming
	#    at Elian (player > 4.2 m away). On focus loss for 2.0 s, BOTH
	#    shield_timer AND Elian HP MUST remain 100% frozen.
	# ------------------------------------------------------------------
	player.global_position = enc.to_global(Vector3(5.0, 0.08, 4.8))
	check(enc.activate_external(player), "activate combat for pause reproduction")
	for i in range(ceili(1.05 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.phase == "combat", "in active combat before pause reproduction")
	# Let Vesper approach & begin targeting Elian for ~1.5 s while Elian is still 100 HP
	for i in range(ceili(1.2 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.cast_arcane_shield(), "cast arcane shield before losing focus")
	# Step ~0.033 s so shield_timer is ~2.37 s (matching Dot's reproduction)
	for i in range(maxi(1, roundi(0.033 * float(hz)))):
		enc.step_encounter(dt, player)

	var snap_shield: float = enc.shield_timer
	var snap_citizen: float = enc.citizen_hp
	var snap_player_hp: float = enc.player_hp
	var snap_energy: float = enc.player_energy
	var snap_time: float = enc.encounter_time
	var snap_kael_pos: Vector3 = enc.kael.global_position
	var snap_vesper_pos: Vector3 = enc.vesper.global_position
	var snap_vesper_cd: float = enc.vesper.cooldown_timer
	var snap_shield_cd: float = enc.shield_cd
	check(snap_shield >= 2.25 and snap_shield <= 2.40, "shield_timer near ~2.37s before focus-out (got %.3f)" % snap_shield)

	# Lose focus AND also test overlapping APPLICATION_PAUSED
	enc.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(enc.is_simulation_paused(), "simulation_paused true on APPLICATION_FOCUS_OUT")
	for i in range(ceili(2.0 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.shield_timer == snap_shield, "2.0s focus-out: shield_timer frozen exactly (was %.4f, now %.4f)" % [snap_shield, enc.shield_timer])
	check(enc.citizen_hp == snap_citizen, "2.0s focus-out: Elian HP frozen exactly (was %.2f, now %.2f)" % [snap_citizen, enc.citizen_hp])
	check(enc.player_hp == snap_player_hp, "2.0s focus-out: player HP frozen")
	check(enc.player_energy == snap_energy, "2.0s focus-out: player energy frozen")
	check(enc.encounter_time == snap_time, "2.0s focus-out: encounter_time frozen")
	check(enc.kael.global_position == snap_kael_pos and enc.vesper.global_position == snap_vesper_pos, "2.0s focus-out: villains frozen in place")
	check(enc.vesper.cooldown_timer == snap_vesper_cd and enc.shield_cd == snap_shield_cd, "2.0s focus-out: AI & power cooldowns frozen")
	check(not enc.cast_energy_pulse(Vector3.FORWARD), "focus-out rejects pulse input")
	check(not enc.cast_dash(Vector3.LEFT, Vector3.FORWARD), "focus-out rejects dash input")
	check(not enc.cancel_encounter("player_cancelled"), "focus-out rejects cancel while frozen")

	# Overlapping pause: APPLICATION_PAUSED + FOCUS_IN must STAY paused until APPLICATION_RESUMED
	enc.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	enc.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(enc.is_simulation_paused(), "stays paused if FOCUS_IN arrives while APPLICATION_PAUSED active")
	for i in range(ceili(0.5 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.shield_timer == snap_shield and enc.encounter_time == snap_time, "timers still frozen while APPLICATION_PAUSED active")

	# Clean resumption
	enc.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not enc.is_simulation_paused(), "simulation resumes cleanly after FOCUS_IN + APPLICATION_RESUMED")
	for i in range(ceili(0.5 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.shield_timer < snap_shield - 0.35 and enc.shield_timer > snap_shield - 0.65, "after 0.5s resume, shield_timer ticks normally (%.3f -> %.3f)" % [snap_shield, enc.shield_timer])
	check(enc.encounter_time >= snap_time + 0.45, "after 0.5s resume, encounter_time advances normally")
	check(enc.cast_energy_pulse(Vector3.FORWARD), "inputs and powers work immediately upon resumption")

	# ------------------------------------------------------------------
	# 5. Solid Obstacles & Physical Arena Perimeter Limits + Projectile Cover
	# ------------------------------------------------------------------
	enc.reset_encounter_state()
	# 5a. Cover pillar collision (COVER_PILLARS[2] = (-5.4, 0, 3.2), half=0.725)
	player.global_position = enc.to_global(Vector3(-5.4, 0.08, 4.9))
	for i in range(ceili(1.0 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	var loc_p: Vector3 = enc.to_local(player.global_position)
	check(loc_p.z >= 3.2 + 0.725 + 0.20, "cover pillar physically blocks player (z=%.2f)" % loc_p.z)

	# 5b. Relay pylon collision (RELAY_POS = (0, 0, -1.6), half=0.75)
	player.global_position = enc.to_global(Vector3(0.0, 0.08, 0.1))
	for i in range(ceili(1.0 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	loc_p = enc.to_local(player.global_position)
	check(loc_p.z >= -1.6 + 0.75 + 0.20, "Alba relay physically blocks player (z=%.2f)" % loc_p.z)

	# 5c. North arch column collision ((-4.2, 0, -10.8), half=0.475)
	player.global_position = enc.to_global(Vector3(-4.2, 0.08, -9.2))
	for i in range(ceili(1.0 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	loc_p = enc.to_local(player.global_position)
	check(loc_p.z >= -10.8 + 0.475 + 0.18, "NorthArchColL physically blocks player (z=%.2f)" % loc_p.z)

	# 5d. Diagnostic pedestal & Elian solid colliders
	player.global_position = enc.to_global(Vector3(-1.35, 0.08, 2.7))
	for i in range(ceili(0.8 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	loc_p = enc.to_local(player.global_position)
	check(loc_p.z >= 1.5 + 0.23 + 0.18, "DiagnosticPedestal physically blocks player (z=%.2f)" % loc_p.z)

	player.global_position = enc.to_global(Vector3(0.0, 0.08, 2.9))
	for i in range(ceili(0.8 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	loc_p = enc.to_local(player.global_position)
	check(loc_p.z >= 1.5 + 0.28 + 0.18, "Elian collider physically blocks player (z=%.2f)" % loc_p.z)

	# 5e. Perimeter boundary walls keep player strictly inside plaza (N/S/W/E)
	var wall_tests := [
		[Vector3(0.0, 0.08, -10.6), Vector3(0.0, 0.0, -1.0), "north"],
		[Vector3(0.0, 0.08, 11.4), Vector3(0.0, 0.0, 1.0), "south"],
		[Vector3(-9.8, 0.08, 0.0), Vector3(-1.0, 0.0, 0.0), "west"],
		[Vector3(9.8, 0.08, 0.0), Vector3(1.0, 0.0, 0.0), "east"],
	]
	for wt: Array in wall_tests:
		player.global_position = enc.to_global(wt[0])
		for i in range(ceili(1.0 * float(hz))):
			_step_player_and_encounter(enc, player, wt[1], 6.0, dt)
		loc_p = enc.to_local(player.global_position)
		check(loc_p.x > -11.1 and loc_p.x < 11.1 and loc_p.z > -11.9 and loc_p.z < 12.7, "perimeter %s wall contains player (pos=%s)" % [wt[2], str(loc_p)])

	# 5f. Solid cover pillar physically blocks energy pulse projectile
	player.global_position = enc.to_global(Vector3(-5.4, 0.08, 5.2))
	check(enc.activate_external(player), "activate for projectile obstacle block test")
	var obs_before: int = enc.obstacle_blocks_count
	check(enc.cast_energy_pulse(Vector3(0.0, 0.0, -1.0)), "fire pulse directly into southwest cover pillar")
	for i in range(ceili(0.45 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.obstacle_blocks_count > obs_before, "cover pillar physically blocks energy pulse (blocks=%d)" % enc.obstacle_blocks_count)

	# ------------------------------------------------------------------
	# 6. REAL-CONTROL VICTORY (ZERO direct HP edits or direct damage calls)
	#    Steer player via move_and_slide() and use ONLY cast_energy_pulse,
	#    cast_arcane_shield, and cast_dash until both villains organically
	#    traverse alert -> chase -> retreat -> defeated and phase == victory.
	# ------------------------------------------------------------------
	player.global_position = enc.to_global(Vector3(0.0, 0.08, 4.6))
	check(enc.activate_external(player), "activate real-control victory run")
	var used_dash_v: bool = false
	var used_shield_v: bool = false
	var saw_telegraph_visual: bool = false
	var elian_crouch_sample: Dictionary = {}
	var max_combat_steps: int = ceili(36.0 * float(hz))
	for step_i in range(max_combat_steps):
		if enc.phase in ["victory", "defeat"]:
			break
		# Choose closest active villain (focus Kael first so Vesper also triggers partner retreat)
		var target_v: CharacterBody3D = enc.kael if enc.kael.state != "defeated" else enc.vesper
		var to_v := Vector3(target_v.global_position.x - player.global_position.x, 0.0, target_v.global_position.z - player.global_position.z)
		var dist_v: float = to_v.length()
		var dir_v: Vector3 = to_v / maxf(dist_v, 0.001)

		# Stay near Elian (to protect him and pull Vesper agro) while keeping clear line of sight
		var desired_local := Vector3(2.4 if target_v == enc.vesper else -2.2, 0.08, 2.8)
		var desired_world: Vector3 = enc.to_global(desired_local)
		var move_v := Vector3(desired_world.x - player.global_position.x, 0.0, desired_world.z - player.global_position.z)
		if move_v.length() < 0.35:
			move_v = Vector3.ZERO

		if enc.phase == "combat":
			# Capture live telegraph visual check (ring visible + high-contrast visor boost)
			for vv: CharacterBody3D in [enc.kael, enc.vesper]:
				if vv.telegraph_active and vv.telegraph_ring.visible and vv.visor_mat.emission_energy_multiplier >= 1.9:
					saw_telegraph_visual = true
			# Capture settled Elian crouch pose sample during combat
			if elian_crouch_sample.is_empty() and step_i > ceili(2.4 * float(hz)):
				elian_crouch_sample = enc.citizen_rig.get_pose_metrics()
			# Use real arcane shield whenever off cooldown and a villain is telegraphing or shooting
			if enc.shield_cd <= 0.0 and enc.player_energy >= enc.SHIELD_COST and (enc.kael.telegraph_active or enc.vesper.telegraph_active or not used_shield_v):
				if enc.cast_arcane_shield():
					used_shield_v = true
			# Use real dash at least once to evade/reposition
			if not used_dash_v and enc.dash_cd <= 0.0 and enc.player_energy >= enc.DASH_COST and enc.shield_timer <= 0.0:
				if enc.cast_dash(Vector3(1.0, 0.0, 0.0), dir_v):
					used_dash_v = true
			# Fire real energy pulse when clear of solid obstacles
			if enc.pulse_cd <= 0.0 and enc.player_energy >= enc.PULSE_COST:
				var p_origin: Vector3 = player.global_position + Vector3(0.0, 1.15, 0.0)
				if not enc._segment_hits_obstacle(p_origin, target_v.global_position + Vector3(0.0, 1.15, 0.0)):
					enc.cast_energy_pulse(dir_v)

		_step_player_and_encounter(enc, player, move_v, 4.4, dt)

	# Let skeletal one-knee containment kneel settle for 0.65 s
	for i in range(ceili(0.65 * float(hz))):
		enc.step_encounter(dt, player)

	check(enc.phase == "victory" and enc.outcome == "victory", "real-control combat ends in victory (phase=%s, kael=%.0f, vesper=%.0f, p_hp=%.0f, c_hp=%.0f)" % [enc.phase, enc.kael.hp, enc.vesper.hp, enc.player_hp, enc.citizen_hp])
	check(enc.hits_landed >= 8 and enc.pulses_fired >= 8, "victory achieved via real energy pulses (pulses=%d hits=%d)" % [enc.pulses_fired, enc.hits_landed])
	check(used_shield_v and used_dash_v, "shield and dash both exercised in real combat")
	check(saw_telegraph_visual, "observed live attack telegraph ring & visor intensity boost during combat")
	check(enc.blocks_count >= 1, "arcane shield organically blocked >=1 real villain projectile (blocks=%d)" % enc.blocks_count)
	check(enc.kael.visited_states.alert and enc.kael.visited_states.chase and enc.kael.visited_states.retreat and enc.kael.visited_states.defeated, "Kael traversed alert/chase/retreat/defeated organically")
	check(enc.vesper.visited_states.alert and enc.vesper.visited_states.chase and enc.vesper.visited_states.retreat and enc.vesper.visited_states.defeated, "Vesper traversed alert/chase/retreat/defeated organically")

	# Grounded skeletal pose verification (hip/knee/ankle flexion, ZERO floor sinking!)
	check(not elian_crouch_sample.is_empty(), "captured Elian protective crouch pose during combat")
	if not elian_crouch_sample.is_empty():
		var elian_drop: float = float(elian_stand.head_y) - float(elian_crouch_sample.head_y)
		check(elian_drop >= 0.14, "Elian protective crouch lowers head naturally (drop=%.3fm)" % elian_drop)
		check(float(elian_crouch_sample.hip_bend_l) > 0.45 and float(elian_crouch_sample.knee_bend_l) < -0.85 and float(elian_crouch_sample.ankle_bend_l) > 0.35, "Elian crouch uses real hip/knee/ankle joints (hip=%.2f knee=%.2f ankle=%.2f)" % [float(elian_crouch_sample.hip_bend_l), float(elian_crouch_sample.knee_bend_l), float(elian_crouch_sample.ankle_bend_l)])
		check(float(elian_crouch_sample.min_support_y) >= -0.015 and float(elian_crouch_sample.min_support_y) <= 0.04, "Elian crouch stays grounded on floor without sinking (min_y=%.3f)" % float(elian_crouch_sample.min_support_y))

	var kael_def: Dictionary = enc.kael.get_pose_metrics()
	var vesper_def: Dictionary = enc.vesper.get_pose_metrics()
	check(is_zero_approx(enc.kael.visual_root.position.y) and is_zero_approx(enc.vesper.visual_root.position.y), "defeated villains no longer sink visual_root below floor")
	for pair: Array in [["Kael", kael_stand, kael_def], ["Vesper", vesper_stand, vesper_def]]:
		var nm: String = str(pair[0])
		var st_m: Dictionary = pair[1]
		var df_m: Dictionary = pair[2]
		var h_drop: float = float(st_m.head_y) - float(df_m.head_y)
		var p_drop: float = float(st_m.pelvis_y) - float(df_m.pelvis_y)
		check(h_drop >= 0.28 and p_drop >= 0.20, "%s defeated kneel lowers head & pelvis naturally (head_drop=%.3f pelvis_drop=%.3f)" % [nm, h_drop, p_drop])
		check(float(df_m.hip_bend_r) > 0.85 and float(df_m.knee_bend_r) < -1.0 and float(df_m.knee_bend_l) < -1.0 and float(df_m.ankle_bend_r) > 0.15, "%s defeated kneel bends hip/knee/ankle joints (hip_r=%.2f knee_r=%.2f knee_l=%.2f ankle_r=%.2f)" % [nm, float(df_m.hip_bend_r), float(df_m.knee_bend_r), float(df_m.knee_bend_l), float(df_m.ankle_bend_r)])
		check(float(df_m.min_support_y) >= -0.015 and float(df_m.min_support_y) <= 0.04, "%s defeated kneel rests naturally on floor without sinking (min_y=%.3f)" % [nm, float(df_m.min_support_y)])
	check(enc.kael.containment_ring.visible and enc.vesper.containment_ring.visible, "containment rings visible on victory")
	_verify_relay_visuals(enc, "victory", "real victory (post-settle)")

	# ------------------------------------------------------------------
	# 7. REAL-COMBAT DEFEAT #1: player_down (ZERO direct HP/damage calls)
	#    Stand close to Elian without shielding/dashing so villain shots
	#    organically reduce player_hp from 100 to 0.
	# ------------------------------------------------------------------
	player.global_position = enc.to_global(Vector3(0.0, 0.08, 4.1))
	check(enc.activate_external(player), "activate real-combat player_down run")
	for step_i in range(ceili(28.0 * float(hz))):
		if enc.phase in ["victory", "defeat"]:
			break
		_step_player_and_encounter(enc, player, Vector3.ZERO, 0.0, dt)
	check(enc.phase == "defeat" and enc.outcome == "defeat" and enc.defeat_reason == "player_down", "real villain projectiles organically trigger defeat (player_down): got phase=%s reason=%s p_hp=%.1f c_hp=%.1f" % [enc.phase, enc.defeat_reason, enc.player_hp, enc.citizen_hp])
	check(enc.player_hp <= 0.0 and enc.citizen_hp > 0.0, "player_down leaves Elian alive while player fell")
	_verify_relay_visuals(enc, "defeat", "player_down immediate")
	for i in range(12):
		enc.step_encounter(dt, player)
	_verify_relay_visuals(enc, "defeat", "player_down after 12 terminal frames")

	# ------------------------------------------------------------------
	# 8. REAL-COMBAT DEFEAT #2: citizen_lost (ZERO direct HP/damage calls)
	#    Player stays in east flank (x ~ 6.0, z ~ 1.5: > 5.0 m from Elian,
	#    ~6.8 m from relay << DISENGAGE_RANGE) and survives Kael using real
	#    shield & lateral movement while leaving Elian unguarded so Vesper's
	#    real projectiles organically defeat Elian.
	# ------------------------------------------------------------------
	player.global_position = enc.to_global(Vector3(6.2, 0.08, 1.5))
	check(enc.activate_external(player), "activate real-combat citizen_lost run")
	for step_i in range(ceili(45.0 * float(hz))):
		if enc.phase in ["victory", "defeat"]:
			break
		var t_ang: float = float(step_i) * dt * 1.4
		var patrol_local := Vector3(6.4 + cos(t_ang) * 0.7, 0.08, 1.5 + sin(t_ang) * 1.1)
		var patrol_world: Vector3 = enc.to_global(patrol_local)
		var move_p := Vector3(patrol_world.x - player.global_position.x, 0.0, patrol_world.z - player.global_position.z)
		if enc.phase == "combat":
			if enc.shield_cd <= 0.0 and enc.player_energy >= enc.SHIELD_COST:
				enc.cast_arcane_shield()
			elif enc.dash_cd <= 0.0 and enc.player_energy >= enc.DASH_COST and enc.kael.telegraph_active and enc.shield_timer <= 0.0:
				enc.cast_dash(Vector3(0.0, 0.0, 1.0 if player.global_position.z < enc.to_global(Vector3(0, 0, 1.5)).z else -1.0), Vector3.LEFT)
		_step_player_and_encounter(enc, player, move_p, 4.4, dt)
	check(enc.phase == "defeat" and enc.outcome == "defeat" and enc.defeat_reason == "citizen_lost", "Vesper's real projectiles organically trigger defeat (citizen_lost): got phase=%s reason=%s p_hp=%.1f c_hp=%.1f" % [enc.phase, enc.defeat_reason, enc.player_hp, enc.citizen_hp])
	check(enc.citizen_hp <= 0.0 and enc.player_hp > 0.0, "citizen_lost occurred with player alive while Elian fell")
	_verify_relay_visuals(enc, "defeat", "citizen_lost immediate")
	for i in range(12):
		enc.step_encounter(dt, player)
	_verify_relay_visuals(enc, "defeat", "citizen_lost after 12 terminal frames")

	var final_budget: Dictionary = enc.get_art_budget_report()
	print("GREY_VEIL_BUDGET [%dHz] plaza=%d/%d kael=%s vesper=%s elian=%s player=%d vfx=%d/%d halos=%d/%d | enc_active=%d enc_max=%d | scene_active_disc=%d scene_active_combat=%d scene_lod2_active=%d scene_max=%d | scene_verts=%d/%d(%s) surfs_active=%d surfs_max=%d desktop_anim_usec=%.1f(K=%.1f,V=%.1f,E=%.1f)" % [
		hz, int(final_budget.plaza_lod0_tris), int(final_budget.plaza_lod1_tris),
		str(final_budget.kael_lods), str(final_budget.vesper_lods), str(final_budget.elian_lods),
		int(demo_budget_combat.player_active_tris),
		int(demo_budget_combat.vfx_active_tris), int(demo_budget_combat.vfx_max_tris),
		int(demo_budget_combat.halos_active_tris), int(demo_budget_combat.halos_max_tris),
		int(demo_budget_disc.enc_active_tris), int(demo_budget_combat.enc_max_tris),
		int(demo_budget_disc.scene_active_tris), int(demo_budget_combat.scene_active_tris),
		int(demo_budget_lod2.scene_active_tris), int(demo_budget_combat.scene_max_tris),
		int(demo_budget_combat.scene_active_verts), int(demo_budget_combat.scene_max_verts), str(final_budget.body_lod_note),
		int(demo_budget_combat.scene_active_surfs), int(demo_budget_combat.scene_max_surfs),
		float(final_budget.avg_anim_usec_total), float(final_budget.avg_anim_usec_kael),
		float(final_budget.avg_anim_usec_vesper), float(final_budget.avg_anim_usec_elian),
	])
	var status := "PASS" if failures == 0 else "FAIL"
	print("%s grey_veil_encounter_smoke [%dHz]: checks=%d failures=%d (desktop headless; no Android FPS measurement)" % [status, hz, checks, failures])
	enc.queue_free()
	player.queue_free()
	quit(0 if failures == 0 else 1)
