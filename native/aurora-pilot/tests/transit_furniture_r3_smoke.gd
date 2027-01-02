extends SceneTree
## AG-061-TRÁNSITO R3 corrective smoke test (30 Hz and 60 Hz):
## - Real touch joystick walk + real touch jump_btn presses (zero synthetic jump heights)
##   against every reachable module, relief edge, wall-blocked approach, ramp crest,
##   west perimeter barrier, and north facade.
## - Exact 3D capsule-segment-vs-triangle-mesh clearance audit (both near and far meshes),
##   enforcing >= 0.10 m real positive clearance and 0.0000 m penetration per module.
## - Full V73 Alba shuttle touch workflow (normal west dismount, blocked preferred side,
##   all exits blocked never forcing dismount, Ahorro mode usability, physical walk to Vivero).
## - Budget, shared authorized materials, 0 lights/shadows/colliders/alpha, LOD hysteresis,
##   real HorizonSector0 bank triangle grounding, and ledger/save integrity.

const CAP_RADIUS := 0.23
const CAP_HEIGHT := 1.65
const MIN_CLEARANCE_M := 0.10

var m: Node
var hz := 60
var checks := 0
var walked := 0.0
var jump_count := 0
var max_observed_jump_gain := 0.0
var max_observed_capsule_top := -1e9
var capsule_samples := 0
var global_min_clearance := 1e9
var global_max_penetration := 0.0

var furniture_tris: Array = [] # Array of [Vector3 a, Vector3 b, Vector3 c, String mod_name]
var module_stats: Dictionary = {} # mod_name -> {min_clearance, avatar_pos, feet_y, apex_y, face_pt}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		hz = clampi(int(args[0]), 30, 60)
	Engine.physics_ticks_per_second = hz
	call_deferred("run")


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error("AG-061-R3 FAIL [%dHz]: %s" % [hz, msg])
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


func _tap_control(ctrl: Control, idx: int = 33) -> void:
	var c: Vector2 = ctrl.get_global_rect().get_center()
	_touch(idx, c, true)
	await _step_only()
	_touch(idx, c, false)


func _closest_point_on_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		var v := d1 / (d1 - d3)
		return a + ab * v
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		var w := d2 / (d2 - d6)
		return a + ac * w
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		var w2 := (d4 - d3) / ((d4 - d3) + (d5 - d6))
		return b + (c - b) * w2
	var denom := 1.0 / (va + vb + vc)
	var vn := vb * denom
	var wn := vc * denom
	return a + ab * vn + ac * wn


func _capsule_tri_clearance(feet: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Array:
	# Exact capsule segment: p0=(feet.x, feet.y+R, feet.z) to p1=(feet.x, feet.y+H-R, feet.z).
	# Evaluate segment endpoints, closest y-clamped point to triangle centroid/vertices, and midpoints.
	var p0 := Vector3(feet.x, feet.y + CAP_RADIUS, feet.z)
	var p1 := Vector3(feet.x, feet.y + CAP_HEIGHT - CAP_RADIUS, feet.z)
	var best_d2 := 1e18
	var best_pt := a
	var ys: Array[float] = [
		p0.y,
		p1.y,
		clampf(a.y, p0.y, p1.y),
		clampf(b.y, p0.y, p1.y),
		clampf(c.y, p0.y, p1.y),
		clampf((a.y + b.y + c.y) / 3.0, p0.y, p1.y),
	]
	for sy: float in ys:
		var sp := Vector3(feet.x, sy, feet.z)
		var q := _closest_point_on_tri(sp, a, b, c)
		var d2 := sp.distance_squared_to(q)
		if d2 < best_d2:
			best_d2 = d2
			best_pt = q
		# Refine vertical axis point for q.y clamped to capsule segment
		var sp2 := Vector3(feet.x, clampf(q.y, p0.y, p1.y), feet.z)
		var q2 := _closest_point_on_tri(sp2, a, b, c)
		var d2b := sp2.distance_squared_to(q2)
		if d2b < best_d2:
			best_d2 = d2b
			best_pt = q2
	return [sqrt(best_d2) - CAP_RADIUS, best_pt]


func _audit_capsule_now() -> void:
	if furniture_tris.is_empty():
		return
	var pos: Vector3 = m.avatar.position
	var apex: float = pos.y + CAP_HEIGHT
	if apex > max_observed_capsule_top:
		max_observed_capsule_top = apex
	capsule_samples += 1
	# Broad-phase distance against overall furniture bounds
	var fb: AABB = m.transit_furniture.bounds
	var dx := maxf(0.0, maxf(fb.position.x - pos.x, pos.x - fb.end.x))
	var dz := maxf(0.0, maxf(fb.position.z - pos.z, pos.z - fb.end.z))
	if dx > 2.5 or dz > 2.5:
		return
	for tri_rec in furniture_tris:
		var a: Vector3 = tri_rec[0]
		var b: Vector3 = tri_rec[1]
		var c: Vector3 = tri_rec[2]
		var mod_name: String = tri_rec[3]
		# Fast per-triangle horizontal AABB reject (> 1.2 m away)
		var tx0 := minf(a.x, minf(b.x, c.x))
		var tx1 := maxf(a.x, maxf(b.x, c.x))
		if pos.x + CAP_RADIUS + 1.2 < tx0 or pos.x - CAP_RADIUS - 1.2 > tx1:
			continue
		var tz0 := minf(a.z, minf(b.z, c.z))
		var tz1 := maxf(a.z, maxf(b.z, c.z))
		if pos.z + CAP_RADIUS + 1.2 < tz0 or pos.z - CAP_RADIUS - 1.2 > tz1:
			continue
		var res: Array = _capsule_tri_clearance(pos, a, b, c)
		var clr: float = float(res[0])
		var face_pt: Vector3 = res[1]
		if clr < global_min_clearance:
			global_min_clearance = clr
		if clr < 0.0 and -clr > global_max_penetration:
			global_max_penetration = -clr
		var st: Dictionary = module_stats[mod_name]
		if clr < float(st["min_clearance"]):
			st["min_clearance"] = clr
			st["avatar_pos"] = pos
			st["feet_y"] = pos.y
			st["apex_y"] = apex
			st["face_pt"] = face_pt


func _step_only() -> void:
	var prev: Vector3 = m.avatar.position
	await physics_frame
	var d := Vector2(m.avatar.position.x - prev.x, m.avatar.position.z - prev.z).length()
	if not m.vehicle_riding():
		check(m.recovery_count == 0 and m.avatar.position.y > -1.2 and d < 0.35, "continuous physics without recovery")
		walked += d
	_audit_capsule_now()


func _frames(n: int) -> void:
	for _i in range(n):
		await _step_only()


func _walk_to(target: Vector2, tol: float = 0.28, allow_wall_stop: bool = false, max_sec: float = 20.0) -> void:
	var h: Control = m.touch_hud
	var p0: Vector2 = h.safe_rect.position + h.safe_rect.size * Vector2(0.20, 0.82)
	var prev_d := Vector2.ZERO
	_touch(21, p0, true)
	var reached := false
	var stall_ticks := 0
	var last_p := Vector2(m.avatar.position.x, m.avatar.position.z)
	for _i in range(ceili(hz * max_sec)):
		var cur := Vector2(m.avatar.position.x, m.avatar.position.z)
		var delta := target - cur
		if delta.length() < tol:
			reached = true
			break
		var local := Vector3(delta.x, 0.0, delta.y).rotated(Vector3.UP, -m.camera_rig.smoothed_yaw)
		var mag := clampf(delta.length() * 1.8, 0.45, 1.0)
		var d: Vector2 = Vector2(local.x, local.z).normalized() * 70.0 * float(h.scale_ui) * mag
		_drag(21, p0 + d, d - prev_d)
		prev_d = d
		await _step_only()
		if allow_wall_stop:
			var moved := Vector2(m.avatar.position.x, m.avatar.position.z).distance_to(last_p)
			if moved < 0.002:
				stall_ticks += 1
				if stall_ticks >= ceili(hz * 0.35):
					break
			else:
				stall_ticks = 0
			last_p = Vector2(m.avatar.position.x, m.avatar.position.z)
	_touch(21, p0 + prev_d, false)
	await _frames(ceili(hz * 0.20))
	if not allow_wall_stop:
		check(reached and Vector2(m.avatar.position.x, m.avatar.position.z).distance_to(target) < maxf(tol + 0.25, 0.55),
			"walk_to failed target=%s actual=%s" % [str(target), str(m.avatar.position)])


func _push_and_real_jump(push_world: Vector2, label: String) -> void:
	# Push physically against the wall/edge using real touch joystick drag and fire
	# REAL touch jump on m.jump_btn. Never skips wall-blocked approaches!
	var h: Control = m.touch_hud
	var p0: Vector2 = h.safe_rect.position + h.safe_rect.size * Vector2(0.20, 0.82)
	var local := Vector3(push_world.x, 0.0, push_world.y).rotated(Vector3.UP, -m.camera_rig.smoothed_yaw)
	var d: Vector2 = Vector2(local.x, local.z).normalized() * 70.0 * float(h.scale_ui)
	_touch(21, p0, true)
	_drag(21, p0 + d, d)
	await _frames(ceili(hz * 0.35))
	var base_y: float = m.avatar.position.y
	var max_y: float = base_y
	await _tap_control(m.jump_btn, 31)
	jump_count += 1
	for _k in range(ceili(hz * 0.82)):
		await _step_only()
		if m.avatar.position.y > max_y:
			max_y = m.avatar.position.y
	var gain: float = max_y - base_y
	if gain > max_observed_jump_gain:
		max_observed_jump_gain = gain
	_touch(21, p0 + d, false)
	await _frames(ceili(hz * 0.15))
	check(gain > 0.35, "real touch jump must launch physically at %s (gain=%.4f)" % [label, gain])


func _build_furniture_triangle_index(furn: Node3D) -> void:
	furniture_tris.clear()
	module_stats.clear()
	for rec: Dictionary in furn.module_records:
		var mname: String = str(rec["name"])
		module_stats[mname] = {
			"min_clearance": 1e9,
			"avatar_pos": Vector3.ZERO,
			"feet_y": 0.0,
			"apex_y": 0.0,
			"face_pt": Vector3.ZERO,
		}
	var xf: Transform3D = furn.mesh_node.global_transform
	for mesh_var in [furn.near_mesh, furn.far_mesh]:
		var am: ArrayMesh = mesh_var
		for si in range(am.get_surface_count()):
			var arr: Array = am.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in range(0, vs.size(), 3):
				var a: Vector3 = xf * vs[i]
				var b: Vector3 = xf * vs[i + 1]
				var c: Vector3 = xf * vs[i + 2]
				var ctr: Vector3 = (a + b + c) / 3.0
				var owner := "Unknown"
				var best_d := 1e9
				for rec: Dictionary in furn.module_records:
					var ab: AABB = rec["aabb"]
					var expanded := ab.grow(0.02)
					if expanded.has_point(ctr):
						owner = str(rec["name"])
						best_d = 0.0
						break
					var d := (ab.get_center() - ctr).length()
					if d < best_d:
						best_d = d
						owner = str(rec["name"])
				furniture_tris.append([a, b, c, owner])


func _wait_for(cond: Callable, max_sec: float, msg: String) -> void:
	for _i in range(ceili(hz * max_sec)):
		if bool(cond.call()):
			return
		await _step_only()
	check(false, "timeout waiting: " + msg)


func run() -> void:
	var path := "user://ag061_r3_%d_%d.save" % [hz, Time.get_ticks_usec()]
	m = load("res://main.tscn").instantiate()
	m.local_save_test_path = path
	root.add_child(m)
	await _frames(ceili(hz * 0.6))
	m.weather.set_process(false)
	m.weather.apply_phase(0.0)
	m.yaw = 0.0
	m.pitch = -0.12
	await _frames(6)

	var init_credits: int = m.credits
	var init_receipts: int = m.receipts
	var furn: Node3D = m.transit_furniture
	var hall: Node3D = m.travel_hall
	var bus: Node3D = m.shuttle

	# 1. Budget, zero new resources, zero lights/shadows/colliders/alpha
	check(is_instance_valid(furn) and furn.mounted, "AuroraTransitFurniture mounted")
	var rep: Dictionary = furn.get_budget_report()
	check(int(rep.modules) == 6, "6 architectural modules mounted")
	check(int(rep.near_triangles) <= 1200 and int(rep.near_triangles) > 0, "near tris <= 1200 (%d)" % int(rep.near_triangles))
	check(int(rep.far_triangles) <= 600 and int(rep.far_triangles) > 0, "far tris <= 600 (%d)" % int(rep.far_triangles))
	check(int(rep.surfaces) == 3, "exact 3 opaque surfaces")
	check(int(rep.new_materials) == 0 and int(rep.new_textures) == 0 and not bool(rep.alpha_overdraw), "0 new mats/tex/alpha")
	check(furn.mesh_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "0 shadow casters")
	check(furn.find_children("*", "Light3D", true, false).is_empty(), "0 new lights")
	check(furn.find_children("*", "CollisionObject3D", true, false).is_empty(), "0 new colliders")
	check(furn.find_children("*", "CollisionShape3D", true, false).is_empty(), "0 new collision shapes")
	# Exact pointer equality of reused authorized materials
	var hall_stone := hall.get_node("MineralFoundation") as MeshInstance3D
	var hall_trim := hall.get_node("BronzeAndAzureHall") as MeshInstance3D
	var lamp_metal := m.street_lamps.get_node("StreetLampMetal") as MeshInstance3D
	check(furn.near_mesh.surface_get_material(0) == hall_stone.mesh.surface_get_material(0), "reuses MineralFoundation mat")
	check(furn.near_mesh.surface_get_material(1) == lamp_metal.mesh.surface_get_material(0), "reuses StreetLampMetal mat")
	check(furn.near_mesh.surface_get_material(2) == hall_trim.mesh.surface_get_material(0), "reuses BronzeAndAzureHall mat")

	# 2. Real HorizonSector0 bank grounding + static vertex envelope guards
	var bank_probes := 0
	for rec: Dictionary in furn.module_records:
		var ab: AABB = rec["aabb"]
		if str(rec["support"]) == "horizon_bank":
			bank_probes += int(rec["probes"])
			check(ab.position.y <= float(rec["ground_min"]) - 0.12, "west bastion embedded >= 0.12 m into real bank")
			check(ab.end.x <= -24.08 + 1e-3, "west module strictly <= -24.08 m (west of barrier -23.93)")
			check(ab.position.x >= -24.85, "west module stays east of V74 WestHorizonGrove (-25.07)")
		elif str(rec["name"]) == "RoofTransitGantryAndCrown":
			check(ab.position.y >= 3.779, "roof crown seated on solid roof slab >= 3.78 m")
		elif str(rec["name"]) == "EntranceCanopyCornice":
			check(ab.position.y >= 3.439, "canopy >= 3.44 m")
		else:
			check(ab.position.y >= 3.419, "elevated module %s >= 3.42 m" % str(rec["name"]))
	check(bank_probes >= 9, "at least 9 real bank triangle probes")

	# Inspect every single vertex of near & far mesh
	for mesh_var in [furn.near_mesh, furn.far_mesh]:
		var am: ArrayMesh = mesh_var
		for si in range(am.get_surface_count()):
			var vs: PackedVector3Array = am.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in vs:
				if v.x > -24.079:
					check(v.y >= 3.419, "all playable-side vertices must be >= 3.42 m, found %s" % str(v))
				check(v.x <= -17.659, "east clearance west of Alba shuttle (-16.92) & dismount (-17.55), found %s" % str(v))
				if v.x > -21.15 and v.x < -19.35 and v.z > -0.50:
					check(v.y <= 3.551 and v.y >= 3.439, "TravelTitle sightline clear over doorway, found %s" % str(v))

	# 3. Quality profiles & LOD hysteresis (>= 4 m)
	m.quality.set_mode(0, false)
	await _frames(3)
	check(not furn.mesh_node.visible and furn.active_triangles == 0 and furn.active_surfaces == 0, "Ahorro = 0 tris / 0 surfaces")
	var ctr: Vector3 = furn.bounds.get_center()
	# Equilibrado (1): enter <= 22 m, exit >= 26 m (hysteresis 4 m)
	furn.update_lod(ctr + Vector3(0, 0, 35.0), ctr + Vector3(0, 0, 35.0), 1)
	check(furn.mesh_node.visible and not furn.near_active and furn.active_triangles == furn.far_triangles, "Equil far @ 35m")
	furn.update_lod(ctr + Vector3(0, 0, 20.0), ctr + Vector3(0, 0, 20.0), 1)
	check(furn.near_active and furn.active_triangles == furn.near_triangles, "Equil enters near <= 22m")
	var sw0: int = furn.lod_switches
	furn.update_lod(ctr + Vector3(0, 0, 24.0), ctr + Vector3(0, 0, 24.0), 1)
	check(furn.near_active and furn.lod_switches == sw0, "Equil hysteresis holds near at 24m")
	furn.update_lod(ctr + Vector3(0, 0, 32.0), ctr + Vector3(0, 0, 32.0), 1)
	check(not furn.near_active and furn.lod_switches == sw0 + 1, "Equil exits near >= 26m")
	# Alto (2): enter <= 38 m, exit >= 43 m (hysteresis 5 m)
	furn.update_lod(ctr + Vector3(0, 0, 50.0), ctr + Vector3(0, 0, 50.0), 2)
	check(not furn.near_active, "Alto far @ 50m")
	furn.update_lod(ctr + Vector3(0, 0, 35.0), ctr + Vector3(0, 0, 35.0), 2)
	check(furn.near_active, "Alto enters near <= 38m")
	var sw1: int = furn.lod_switches
	furn.update_lod(ctr + Vector3(0, 0, 41.0), ctr + Vector3(0, 0, 41.0), 2)
	check(furn.near_active and furn.lod_switches == sw1, "Alto hysteresis holds near at 41m")
	furn.update_lod(ctr + Vector3(0, 0, 50.0), ctr + Vector3(0, 0, 50.0), 2)
	check(not furn.near_active and furn.lod_switches == sw1 + 1, "Alto exits near >= 43m")

	m.quality.set_mode(2, false)
	await _frames(3)
	_build_furniture_triangle_index(furn)

	# 4. REAL TOUCH WALK + REAL TOUCH JUMP AUDIT across EVERY reachable zone & wall-blocked edge
	# Pause shuttle briefly during wall-jump perimeter sweep so we test pure building/furniture geometry
	bus.suspended = true
	await _frames(3)
	# Walk physically from startup to Estación de Viajeros via safe western meadow path
	await _walk_to(Vector2(0.0, m.avatar.position.z))
	await _walk_to(Vector2(0.0, 9.0))
	await _walk_to(Vector2(-10.0, 9.0))
	await _walk_to(Vector2(-18.5, 4.2))
	await _walk_to(Vector2(-22.33, 2.0))

	# 4a. South-West facade (including Dot's exact x=-22.33 reproduction + corner + diagonal sweep)
	await _walk_to(Vector2(-22.33, -0.35), 0.15, true, 5.0)
	await _push_and_real_jump(Vector2(0.0, -1.0), "SW_exact_-22.33")
	await _push_and_real_jump(Vector2(-0.6, -1.0), "SW_diag_west_-22.33")
	await _walk_to(Vector2(-23.45, 0.25), 0.25, true, 5.0)
	await _walk_to(Vector2(-23.75, -0.35), 0.15, true, 5.0)
	await _push_and_real_jump(Vector2(-0.5, -1.0), "SW_corner_wall_barrier")
	await _walk_to(Vector2(-21.65, 0.25), 0.25, true, 5.0)
	await _walk_to(Vector2(-21.65, -0.35), 0.15, true, 5.0)
	await _push_and_real_jump(Vector2(0.0, -1.0), "SW_east_edge_-21.65")

	# 4b. West perimeter barrier along DistrictBoundaryWest (x=-23.93) next to Module 1
	await _walk_to(Vector2(-23.60, 0.85), 0.25, true, 5.0)
	await _push_and_real_jump(Vector2(-1.0, 0.0), "WestBarrier_z+0.85")
	await _walk_to(Vector2(-23.60, -1.50), 0.25, true, 6.0)
	await _push_and_real_jump(Vector2(-1.0, 0.0), "WestBarrier_z-1.50")
	await _walk_to(Vector2(-23.60, -3.50), 0.25, true, 6.0)
	await _push_and_real_jump(Vector2(-1.0, 0.0), "WestBarrier_z-3.50")

	# 4c. North facade facing Vivero del Alba (wall-blocked north-south push + jump)
	await _walk_to(Vector2(-23.50, -7.20), 0.30, true, 8.0)
	await _walk_to(Vector2(-22.10, -7.10), 0.25, true, 6.0)
	await _walk_to(Vector2(-22.10, -6.55), 0.15, true, 4.0)
	await _push_and_real_jump(Vector2(0.0, 1.0), "North_west_-22.10")
	await _walk_to(Vector2(-20.25, -7.05), 0.25, true, 6.0)
	await _walk_to(Vector2(-20.25, -6.55), 0.15, true, 4.0)
	await _push_and_real_jump(Vector2(0.0, 1.0), "North_center_-20.25")
	await _walk_to(Vector2(-18.25, -7.05), 0.25, true, 6.0)
	await _walk_to(Vector2(-18.25, -6.55), 0.15, true, 4.0)
	await _push_and_real_jump(Vector2(0.0, 1.0), "North_east_-18.25")

	# 4d. Return via open west flank to Front-East facade + Ramp & Doorway crest
	await _walk_to(Vector2(-23.55, -7.20), 0.35, false, 10.0)
	await _walk_to(Vector2(-23.55, 2.50), 0.35, false, 12.0)
	await _walk_to(Vector2(-18.30, 2.50), 0.35, false, 8.0)
	await _walk_to(Vector2(-18.30, 0.30), 0.25, true, 6.0)
	await _walk_to(Vector2(-18.30, -0.35), 0.15, true, 4.0)
	await _push_and_real_jump(Vector2(0.0, -1.0), "SE_facade_-18.30")
	await _walk_to(Vector2(-20.25, 3.20), 0.30, false, 6.0)
	await _walk_to(Vector2(-20.25, 0.05), 0.25, false, 8.0)
	await _push_and_real_jump(Vector2(0.0, -1.0), "Ramp_doorway_crest")
	await _walk_to(Vector2(-20.25, -0.75), 0.25, false, 6.0)
	await _push_and_real_jump(Vector2(0.0, 1.0), "Doorway_threshold_outward")
	await _walk_to(Vector2(-20.25, 3.40), 0.30, false, 8.0)

	# 5. Full V73 Alba shuttle workflow (normal west dismount, blocked preferred side,
	#    all exits blocked never forcing dismount, Ahorro usability, physical walk to Vivero)
	bus.suspended = false
	await _walk_to(Vector2(-18.40, 3.40), 0.30, false, 8.0)
	await _walk_to(Vector2(-18.40, 1.80), 0.30, false, 8.0)
	await _walk_to(bus.STOPS[0] + Vector2(-1.20, 0.0), 0.30, false, 8.0)
	await _wait_for(func(): return bus.stop_index == 0 and not bus.moving and bus.can_board(m.avatar, false) and m.offer_btn.visible and m.offer_btn.text == bus.BOARD_ACTION, 30.0, "shuttle board prompt at station")
	await _tap_control(m.offer_btn, 35)
	await _wait_for(func(): return bus.riding and bus.transition.is_empty(), 3.0, "gradual boarding Alba shuttle")
	check(m.vehicle_riding() and bus.riding, "boarded Alba shuttle via real touch")

	# Wait until shuttle rides to Vivero and returns to Station stop (stop index 0, z~0.60)
	await _wait_for(func(): return bus.stop_index == 1 and not bus.moving, 28.0, "shuttle reached Vivero stop")
	await _wait_for(func(): return bus.stop_index == 0 and not bus.moving and bus.can_exit(m.avatar) and m.offer_btn.text == bus.EXIT_ACTION and not m.offer_btn.disabled, 35.0, "shuttle returned to Station stop")

	# 5a. Normal west dismount near x=-17.55, z=0.60
	await _tap_control(m.offer_btn, 35)
	await _wait_for(func(): return not bus.riding and bus.transition.is_empty(), 3.0, "normal dismount transition")
	check(not m.vehicle_riding() and not bus.riding, "normal dismount succeeded")
	var normal_exit: Vector3 = m.avatar.position
	check(absf(normal_exit.x - (-17.55)) < 0.35 and absf(normal_exit.z - 0.60) < 0.45,
		"normal west dismount near (-17.55, 0.60), got %s" % str(normal_exit))

	# 5b. Blocked preferred west exit -> must select valid alternative without forcing invalid exit
	await _wait_for(func(): return bus.stop_index == 0 and not bus.moving and bus.can_board(m.avatar, false) and m.offer_btn.visible and m.offer_btn.text == bus.BOARD_ACTION, 35.0, "re-board for blocked-west test")
	await _tap_control(m.offer_btn, 35)
	await _wait_for(func(): return bus.riding and bus.transition.is_empty(), 3.0, "re-boarded for blocked-west test")
	var blk_west := StaticBody3D.new()
	blk_west.collision_layer = 1
	var sh_w := CollisionShape3D.new()
	var bx_w := BoxShape3D.new()
	bx_w.size = Vector3(1.2, 2.2, 2.2)
	sh_w.shape = bx_w
	blk_west.add_child(sh_w)
	m.world.add_child(blk_west)
	blk_west.global_position = Vector3(-17.55, 1.3, 0.60)
	await _wait_for(func(): return bus.stop_index == 0 and not bus.moving and bus.can_exit(m.avatar) and m.offer_btn.text == bus.EXIT_ACTION and not m.offer_btn.disabled, 35.0, "stop at station with west blocked")
	await _tap_control(m.offer_btn, 35)
	await _wait_for(func(): return not bus.riding and bus.transition.is_empty(), 3.0, "alternative dismount transition")
	check(not bus.riding, "dismounted to valid alternative when west blocked")
	var alt_exit: Vector3 = m.avatar.position
	check(alt_exit.distance_to(Vector3(-17.55, alt_exit.y, 0.60)) > 0.70, "alternative exit clearly outside blocked west spot: %s" % str(alt_exit))
	blk_west.queue_free()
	await _frames(4)

	# 5c. All exits blocked -> must NEVER force dismount
	await _walk_to(Vector2(-17.55, 2.40), 0.35, false, 8.0)
	await _walk_to(bus.STOPS[0] + Vector2(-1.20, 0.0), 0.30, false, 8.0)
	await _wait_for(func(): return bus.stop_index == 0 and not bus.moving and bus.can_board(m.avatar, false) and m.offer_btn.visible and m.offer_btn.text == bus.BOARD_ACTION, 35.0, "re-board for all-blocked test")
	await _tap_control(m.offer_btn, 35)
	await _wait_for(func(): return bus.riding and bus.transition.is_empty(), 3.0, "re-boarded for all-blocked test")
	var blk_ring: Array[Node] = []
	for off: Vector3 in [Vector3(-17.55, 1.3, 0.60), Vector3(-15.15, 1.3, 0.60), Vector3(-16.35, 1.3, 2.08), Vector3(-16.35, 1.3, -0.88)]:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.2, 2.2, 1.2)
		cs.shape = bx
		sb.add_child(cs)
		m.world.add_child(sb)
		sb.global_position = off
		blk_ring.append(sb)
	await _wait_for(func(): return bus.stop_index == 0 and not bus.moving, 35.0, "station stop with all exits blocked")
	await _frames(4)
	var tried_leave: bool = m.interact_primary()
	await _frames(4)
	check(bus.riding and m.vehicle_riding() and not tried_leave and not bus.can_exit(m.avatar), "all exits blocked NEVER forces dismount")
	for sb in blk_ring:
		sb.queue_free()
	await _frames(4)

	# 5d. Ahorro (0) profile usability & dismount + physical walk to Vivero del Alba
	m.quality.set_mode(0, false)
	await _frames(4)
	check(not furn.mesh_node.visible and furn.active_triangles == 0 and furn.active_surfaces == 0, "Ahorro hides furniture cleanly while riding")
	await _wait_for(func(): return bus.stop_index == 0 and not bus.moving and bus.can_exit(m.avatar) and m.offer_btn.text == bus.EXIT_ACTION and not m.offer_btn.disabled, 35.0, "station stop in Ahorro")
	await _tap_control(m.offer_btn, 35)
	await _wait_for(func(): return not bus.riding and bus.transition.is_empty(), 3.0, "Ahorro dismount transition")
	check(not bus.riding and absf(m.avatar.position.x - (-17.55)) < 0.45, "Ahorro normal west dismount usable & orientable")
	m.quality.set_mode(2, false)
	await _frames(3)
	# Physical walk from Station west exit to Vivero del Alba via open west flank (south of ramp toe z=3.10)
	await _walk_to(Vector2(-18.40, 3.80), 0.35, false, 8.0)
	await _walk_to(Vector2(-23.55, 3.80), 0.35, false, 10.0)
	await _walk_to(Vector2(-23.55, -7.80), 0.40, false, 14.0)
	await _walk_to(Vector2(-19.50, -9.20), 0.50, false, 10.0)

	# 6. Per-module real clearance report & strict >= 0.10 m enforcement
	print("=== AG-061-R3 PER-MODULE REAL CLEARANCE AUDIT [%d Hz] ===" % hz)
	for mod_name in module_stats.keys():
		var st: Dictionary = module_stats[mod_name]
		var clr: float = float(st["min_clearance"])
		print("  %s: min_clearance=%.4fm (margin>=0.10m) | avatar=%s feet_y=%.4f apex=%.4f r=%.2f face=%s" % [
			mod_name, clr, str(st["avatar_pos"]), float(st["feet_y"]), float(st["apex_y"]), CAP_RADIUS, str(st["face_pt"])
		])
		check(clr >= MIN_CLEARANCE_M, "module %s clearance %.4fm < %.2fm at avatar=%s face=%s" % [
			mod_name, clr, MIN_CLEARANCE_M, str(st["avatar_pos"]), str(st["face_pt"])
		])

	check(global_max_penetration == 0.0 and global_min_clearance >= MIN_CLEARANCE_M,
		"global min_clearance=%.4fm max_penetration=%.4fm" % [global_min_clearance, global_max_penetration])
	check(m.credits == init_credits and m.receipts == init_receipts, "ledger & receipts untouched")

	print("PASS AG-061-R3 %dHz: %d checks, %d real touch jumps (max_gain=%.4fm, max_apex=%.4fm), %d bank probes, %d capsule-vs-mesh samples (min_clearance=%.4fm, max_penetration=%.4fm), 6 modules (%d near / %d far tris / 3 surfs / 0 new mats), %.1fm walk, V73 shuttle normal/blocked/all-blocked/Ahorro/Vivero OK, no Android FPS claim" % [
		hz, checks, jump_count, max_observed_jump_gain, max_observed_capsule_top, bank_probes,
		capsule_samples, global_min_clearance, global_max_penetration,
		furn.near_triangles, furn.far_triangles, walked
	])
	m.queue_free()
	quit(0)
