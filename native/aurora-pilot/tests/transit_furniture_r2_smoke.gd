extends SceneTree
## AG-061-TRÁNSITO R2 independent verification at 30 and 60 Hz:
## - Budget (<= 1,200 near / <= 600 far tris, 3 opaque surfaces, 0 new mats/tex/lights/shadows/colliders)
## - Real visual terrain support probes on HorizonSector0 bank triangles + solid station faces
## - Exact 3D player capsule (radius=0.23, height=1.65) vs every furniture triangle AABB check
##   across real touch wall/rail/ramp/north-wall walks AND jumping -> 0.000 m penetration!
## - V73 Alba shuttle real touch route (from v73_civil_shuttle_touch.gd):
##     * Station boarding, normal west dismount near x=-17.55 (capsule + meshes checked in x,y,z)
##     * Blocked preferred west exit -> valid alternative exit without forcing into obstacle
##     * All exits blocked -> can_exit == false (never forces dismount)
##     * Trip to Vivero del Alba, normal dismount, walk into Vivero del Alba
##     * Usable & orientable exits in Ahorro (0 extra tris/surfaces), Equilibrado (22/26m), Alto (38/43m)

var m
var host
var bus
var furn
var hz: int = 60
var checks: int = 0
var walked: float = 0.0
var min_capsule_clearance: float = INF
var max_capsule_penetration: float = 0.0
var capsule_samples: int = 0
var _near_tri_boxes: Array[AABB] = []
var _far_tri_boxes: Array[AABB] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		hz = clampi(int(args[0]), 30, 60)
	Engine.physics_ticks_per_second = hz
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error("AG-061-R2 FAIL: " + msg)
		quit(1)
		assert(ok, msg)


func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _collect_tri_boxes(mesh: ArrayMesh) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for s in range(mesh.get_surface_count()):
		var arr: Array = mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in range(0, vs.size(), 3):
			var box := AABB(vs[i], Vector3.ZERO).expand(vs[i + 1]).expand(vs[i + 2])
			boxes.append(box)
	return boxes


func _capsule_box_signed_distance(avatar_pos: Vector3, box: AABB) -> float:
	## Exact signed distance between Explorer vertical capsule (r=0.23, h=1.65 -> segment
	## [avatar_pos.y + 0.23, avatar_pos.y + 1.42]) and world-space AABB.
	## Negative value = penetration depth in meters; positive = air clearance.
	const R := 0.23
	var seg_lo: float = avatar_pos.y + R
	var seg_hi: float = avatar_pos.y + (1.65 - R)
	var dx: float = maxf(0.0, maxf(box.position.x - avatar_pos.x, avatar_pos.x - box.end.x))
	var dz: float = maxf(0.0, maxf(box.position.z - avatar_pos.z, avatar_pos.z - box.end.z))
	var dy: float = 0.0
	if seg_hi < box.position.y:
		dy = box.position.y - seg_hi
	elif seg_lo > box.end.y:
		dy = seg_lo - box.end.y
	return Vector3(dx, dy, dz).length() - R


func _audit_capsule_clearance(label: String, extra_y_offset: float = 0.0) -> void:
	if not is_instance_valid(m) or not is_instance_valid(furn) or _near_tri_boxes.is_empty():
		return
	var p: Vector3 = m.avatar.global_position + Vector3.UP * extra_y_offset
	var local_min: float = INF
	for boxes: Array[AABB] in [_near_tri_boxes, _far_tri_boxes]:
		for box: AABB in boxes:
			var sd: float = _capsule_box_signed_distance(p, box)
			if sd < local_min:
				local_min = sd
			if sd < min_capsule_clearance:
				min_capsule_clearance = sd
			if sd < 0.0:
				max_capsule_penetration = maxf(max_capsule_penetration, -sd)
	capsule_samples += 1
	check(local_min >= -0.0005, "ZERO capsule penetration (%s pos=%s min_clearance=%.4fm)" % [label, str(p), local_min])


func frames(n: int, audit_label: String = "walk") -> void:
	for _i in range(n):
		var before: Vector3 = m.avatar.position
		await physics_frame
		check(m.recovery_count == 0 and m.avatar.position.is_finite(), "no avatar recovery")
		var moved: float = flat(m.avatar.position - before).length()
		check(moved < 0.40, "bounded avatar horizontal step: %f" % moved)
		if is_instance_valid(bus) and not bus.riding:
			walked += moved
		_audit_capsule_clearance(audit_label)


func touch(pos: Vector2, pressed: bool, idx: int = 31) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	root.push_input(e, true)


func walk_to(target: Vector2, tol: float = 0.32, allow_wall_stop: bool = false) -> void:
	var h: Control = m.touch_hud
	var anchor: Vector2 = h.safe_rect.position + Vector2(0.18, 0.84) * h.safe_rect.size
	var d0 := Vector2.ZERO
	touch(anchor, true, 31)
	var limit: int = (3 * hz) if allow_wall_stop else (24 * hz)
	for _j in range(limit):
		var delta: Vector2 = target - flat(m.avatar.position)
		if delta.length() < 0.13:
			break
		var direction := Vector3(delta.x, 0.0, delta.y).rotated(Vector3.UP, -m.camera_rig.smoothed_yaw)
		var d: Vector2 = flat(direction).normalized() * 68.0 * float(h.scale_ui) * clampf(delta.length() * 1.55, 0.42, 1.0)
		var e := InputEventScreenDrag.new()
		e.index = 31
		e.position = anchor + d
		e.relative = d - d0
		root.push_input(e, true)
		d0 = d
		await frames(1, "touch_walk")
		check(m.move_id == 31, "actual touch joystick")
	touch(anchor + d0, false, 31)
	await frames(ceili(hz * 0.25), "settle")
	if not allow_wall_stop:
		check(flat(m.avatar.position).distance_to(target) < tol and m.avatar.is_on_floor(), "reached %s actual %s" % [str(target), str(m.avatar.position)])


func tap(button: Button) -> void:
	check(button.visible and not button.disabled, "visible enabled touch button: " + button.text)
	var p: Vector2 = button.get_global_rect().get_center()
	touch(p, true, 32)
	await physics_frame
	touch(p, false, 32)
	await frames(3, "tap")


func wait_for(predicate: Callable, seconds: float, msg: String) -> void:
	for _i in range(ceili(hz * seconds)):
		if predicate.call():
			break
		await frames(1, "wait")
	check(predicate.call(), msg)


func bank_height(vs: PackedVector3Array, tri_count: int, px: float, pz: float) -> float:
	var best := -INF
	var p := Vector2(px, pz)
	for k in range(0, tri_count * 3, 3):
		var a := Vector2(vs[k].x, vs[k].z)
		var b := Vector2(vs[k + 1].x, vs[k + 1].z) - a
		var c := Vector2(vs[k + 2].x, vs[k + 2].z) - a
		var den := b.cross(c)
		if absf(den) < 1e-6:
			continue
		var q := p - a
		var u := q.cross(c) / den
		var v := b.cross(q) / den
		if u >= -1e-4 and v >= -1e-4 and u + v <= 1.0001:
			best = maxf(best, vs[k].y + (vs[k + 1].y - vs[k].y) * u + (vs[k + 2].y - vs[k].y) * v)
	return best


func _make_qa_blocker(at: Vector2) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "QADismountBlocker"
	b.collision_layer = 1
	b.collision_mask = 7
	var col := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(0.75, 1.50, 0.75)
	col.shape = shp
	col.position.y = 0.75
	b.add_child(col)
	m.world.add_child(b)
	b.position = bus.feet(at)
	return b


func _run() -> void:
	var save_path := "user://v73_transit_r2_%d_%d.save" % [hz, Time.get_ticks_usec()]
	var fixture = load("res://scripts/synthetic_state.gd").new()
	fixture.enable_local_save(save_path)
	check(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID, fixture.ECHO_POINT, true, true), "valid fixture save")

	host = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	host.local_save_test_path = save_path
	root.add_child(host)
	await physics_frame
	m = host.aurora
	bus = m.shuttle
	furn = m.transit_furniture
	var hall: Node3D = m.travel_hall
	var lamps: Node3D = m.street_lamps
	var horizon: Node3D = m.world.get_node("AuroraBoundaryLandscape")
	var init_credits: int = m.credits
	var init_receipts: int = m.receipts
	check(is_instance_valid(bus) and is_instance_valid(furn) and furn.mounted and is_instance_valid(hall) and hall.enabled, "core V73 shuttle, hall, and R2 transit furniture mounted")

	m.weather.set_process(false)
	m.weather.apply_phase(0.0)
	await wait_for(func(): return bus.validated, 5.0, "V73 Alba shuttle corridor validated")
	check(hall.triangles == 584 and hall.surfaces == 2, "AuroraTravelHall untouched")

	# 1. Budget, shared materials, zero extra lights/shadows/colliders/alpha
	var rep: Dictionary = furn.get_budget_report()
	check(int(rep.modules) == 6, "6 R2 modules")
	check(int(rep.near_triangles) > 0 and int(rep.near_triangles) <= 1200, "near <= 1200 tris")
	check(int(rep.far_triangles) > 0 and int(rep.far_triangles) <= 600 and int(rep.far_triangles) < int(rep.near_triangles), "far <= 600 tris")
	check(int(rep.surfaces) == 3, "exact 3 opaque surfaces")
	check(int(rep.new_materials) == 0 and int(rep.new_textures) == 0 and not bool(rep.alpha_overdraw), "zero new mats/tex/alpha")
	check(furn.find_children("*", "Light3D", true, false).is_empty(), "zero Light3D")
	check(furn.find_children("*", "CollisionShape3D", true, false).is_empty(), "zero CollisionShape3D")
	check(furn.mesh_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow casting")

	var m_stone: Material = (hall.get_node("MineralFoundation") as MeshInstance3D).mesh.surface_get_material(0)
	var m_metal: Material = (lamps.get_node("StreetLampMetal") as MeshInstance3D).mesh.surface_get_material(0)
	var m_patina: Material = (hall.get_node("BronzeAndAzureHall") as MeshInstance3D).mesh.surface_get_material(0)
	for lod_mesh: ArrayMesh in [furn.near_mesh, furn.far_mesh]:
		check(lod_mesh.get_surface_count() == 3, "3 opaque surfaces per LOD")
		check(lod_mesh.surface_get_material(0) == m_stone and lod_mesh.surface_get_material(1) == m_metal and lod_mesh.surface_get_material(2) == m_patina, "exact shared authorized materials")

	# 2. Per-vertex structural safety & real HorizonSector0 bank grounding
	_near_tri_boxes = _collect_tri_boxes(furn.near_mesh)
	_far_tri_boxes = _collect_tri_boxes(furn.far_mesh)
	for lod_mesh: ArrayMesh in [furn.near_mesh, furn.far_mesh]:
		for s in range(lod_mesh.get_surface_count()):
			var arr: Array = lod_mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in range(0, vs.size(), 3):
				check((vs[i + 2] - vs[i]).cross(vs[i + 1] - vs[i]).length() > 1e-7, "non-degenerate triangle")
				for j in range(3):
					var v := vs[i + j]; var n := ns[i + j]
					check(v.is_finite() and n.is_finite() and absf(n.length() - 1.0) < 0.002, "finite unit normals")
					# Strictly west of Alba shuttle corridor & east wall & west dismount center (-17.55)
					check(v.x <= -17.65, "strictly west of shuttle lane and dismount zone: %s" % str(v))
					# Strictly clear of T-07 & Vivero del Alba (z=-9.0)
					check(v.z >= -6.82 and v.z <= 3.10, "strictly clear of T-07 and Vivero: %s" % str(v))
					# Zero penetrable volume rule: EITHER strictly outside west barrier (x <= -23.96) OR strictly above worst-case sloped jump apex (y >= 3.10)
					check(v.x <= -23.959 or v.y >= 3.099, "R2 zero-penetration envelope (x <= -23.96 or y >= 3.10): %s" % str(v))
					# Doorway lintel & TravelTitle label clear: over doorway [-21.45, -19.05], y >= 3.10 and front overhang z > -0.60 stays <= 3.50 (below label y=3.68)
					if v.x > -21.45 and v.x < -19.05 and v.z > -0.60:
						check(v.y >= 3.099 and v.y <= 3.501, "clear of doorway and TravelTitle sign: %s" % str(v))

	# Verify Module 1 grounded directly on real HorizonSector0 bank triangles
	var sec0 := horizon.get_node("HorizonSector0") as MeshInstance3D
	var bank_vs: PackedVector3Array = sec0.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bank_probes := 0
	for rec: Dictionary in furn.module_records:
		if str(rec.support) != "horizon_bank":
			continue
		var fp: Rect2 = rec.footprint
		var box: AABB = rec.aabb
		for ix in range(3):
			for iz in range(3):
				var px := lerpf(fp.position.x, fp.end.x, float(ix) * 0.5)
				var pz := lerpf(fp.position.y, fp.end.y, float(iz) * 0.5)
				var by := bank_height(bank_vs, 200, px, pz)
				check(is_finite(by) and by - box.position.y >= 0.12 and box.end.y - by > 0.5, "west perimeter bastion embedded in real HorizonSector0 bank")
				bank_probes += 1

	# 3. Quality profiles & >= 4m LOD hysteresis (Ahorro=0, Equilibrado 22/26m, Alto 38/43m)
	m.quality.set_mode(0, false)
	await frames(3, "ahorro")
	var r0: Dictionary = furn.get_budget_report()
	check(int(r0.mode) == 0 and int(r0.active_triangles) == 0 and int(r0.active_surfaces) == 0 and not furn.mesh_node.visible, "Ahorro hides R2 furniture (0 tris/0 surfs)")

	var edge_x: float = furn.bounds.end.x
	var mid_z: float = (furn.bounds.position.z + furn.bounds.end.z) * 0.5
	# Equilibrado 22/26m (4m hysteresis)
	furn.update_lod(Vector3(edge_x + 30.0, 0.2, mid_z), Vector3(edge_x + 30.0, 2.0, mid_z), 1)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Equil far 30m")
	furn.update_lod(Vector3(edge_x + 24.0, 0.2, mid_z), Vector3(edge_x + 24.0, 2.0, mid_z), 1)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Equil hysteresis holds far 24m")
	furn.update_lod(Vector3(edge_x + 20.0, 0.2, mid_z), Vector3(edge_x + 20.0, 2.0, mid_z), 1)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Equil switches near 20m")
	furn.update_lod(Vector3(edge_x + 24.0, 0.2, mid_z), Vector3(edge_x + 24.0, 2.0, mid_z), 1)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Equil hysteresis holds near 24m")
	furn.update_lod(Vector3(edge_x + 28.0, 0.2, mid_z), Vector3(edge_x + 28.0, 2.0, mid_z), 1)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Equil returns far 28m")
	# Alto 38/43m (5m hysteresis)
	furn.update_lod(Vector3(edge_x + 46.0, 0.2, mid_z), Vector3(edge_x + 46.0, 2.0, mid_z), 2)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Alto far 46m")
	furn.update_lod(Vector3(edge_x + 40.5, 0.2, mid_z), Vector3(edge_x + 40.5, 2.0, mid_z), 2)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Alto hysteresis holds far 40.5m")
	furn.update_lod(Vector3(edge_x + 36.0, 0.2, mid_z), Vector3(edge_x + 36.0, 2.0, mid_z), 2)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Alto switches near 36m")
	furn.update_lod(Vector3(edge_x + 40.5, 0.2, mid_z), Vector3(edge_x + 40.5, 2.0, mid_z), 2)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Alto hysteresis holds near 40.5m")
	furn.update_lod(Vector3(edge_x + 45.0, 0.2, mid_z), Vector3(edge_x + 45.0, 2.0, mid_z), 2)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Alto returns far 45m")

	# 4. Real touch walk along station edges (west perimeter rail, front-west wing, ramp/interior, front-east wing)
	# checking exact 3D capsule clearance at EVERY step AND at synthetic jump apex (+0.66m)!
	m.quality.set_mode(1, false)
	await walk_to(Vector2(0.0, flat(m.avatar.position).y))
	await walk_to(Vector2(0.0, 9.0))
	await walk_to(Vector2(-9.0, 9.0))
	await walk_to(Vector2(-12.0, 2.8))
	await walk_to(Vector2(-20.25, 4.0))
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Equilibrado near LOD active at station")

	# Slide physically against West perimeter barrier along the beacon/rail (z=2.6 -> z=0.4)
	await walk_to(Vector2(-23.2, 2.6))
	await walk_to(Vector2(-24.2, 2.6), 1.0, true) # press directly into DistrictBoundaryWest!
	_audit_capsule_clearance("west_barrier_press_jump", 0.66)
	await walk_to(Vector2(-24.2, 0.4), 1.0, true)
	_audit_capsule_clearance("west_barrier_north_press_jump", 0.66)

	# Press physically against Front-West wing wall (z=-0.50) and test jump apex clearance!
	await walk_to(Vector2(-22.3, 0.5))
	await walk_to(Vector2(-22.3, -0.7), 1.0, true)
	_audit_capsule_clearance("front_west_wall_jump", 0.66)

	# Walk up ramp into station & back out
	await walk_to(Vector2(-20.25, 3.8))
	await walk_to(Vector2(-20.25, -2.0))
	check(hall.covered(m.avatar.position) and m.region_name() == "Interior · Estación de viajeros", "entered Estacion cleanly")
	await walk_to(Vector2(-20.25, 3.8))

	# Press physically against Front-East wing wall (z=-0.50) and test jump apex clearance!
	await walk_to(Vector2(-18.2, 1.5))
	await walk_to(Vector2(-18.2, -0.7), 1.0, true)
	_audit_capsule_clearance("front_east_wall_jump", 0.66)

	# 5. V73 Alba Shuttle full real-touch verification (matching v73_civil_shuttle_touch.gd route!)
	# Walk to Station boarding spot west of shuttle (-17.55, 0.60)
	await walk_to(Vector2(-18.4, 1.8))
	await walk_to(bus.STOPS[0] + Vector2(-1.2, 0.0))
	await wait_for(func(): return bus.stop_index == 0 and not bus.moving and bus.can_board(m.avatar, false) and m.offer_btn.text == bus.BOARD_ACTION, 28.0, "Alba shuttle at Station stop ready to board")

	# 5a. Board & test NORMAL western dismount at Station (near x=-17.55) in Alto AND verify capsule x,y,z vs meshes
	m.quality.set_mode(2, false)
	bus.dwell = maxf(bus.dwell, 8.0) # keep at station for dismount test
	await tap(m.offer_btn)
	await wait_for(func(): return bus.riding and bus.transition.is_empty(), 2.5, "boarded Alba at Station")
	await wait_for(func(): return bus.can_exit(m.avatar) and m.offer_btn.text == bus.EXIT_ACTION, 2.0, "Station normal exit ready")
	await tap(m.offer_btn)
	await wait_for(func(): return not bus.riding, 2.5, "completed normal west dismount at Station")
	await frames(6, "station_west_exit")
	var west_exit_pos: Vector3 = m.avatar.global_position
	check(absf(west_exit_pos.x - (-17.55)) < 0.25 and m.avatar.is_on_floor(), "normal west dismount near x=-17.55 grounded: %s" % str(west_exit_pos))
	_audit_capsule_clearance("station_west_exit_final")

	# 5b. Board & test BLOCKED preferred west exit -> shuttle selects valid alternative (east/fore/aft) without forcing!
	bus.dwell = 12.0
	await tap(m.offer_btn)
	await wait_for(func(): return bus.riding and bus.transition.is_empty(), 2.5, "re-boarded Alba for blocked-exit test")
	var blk_west := _make_qa_blocker(bus.STOPS[0] + Vector2(-1.2, 0.0))
	await frames(2, "blocked_west")
	check(bus.can_exit(m.avatar), "alternative exit available when preferred west side is blocked")
	var alt_cand: Vector3 = bus.find_exit(m.avatar)
	check(alt_cand.is_finite() and absf(alt_cand.x - (-17.55)) > 0.5, "selected non-west alternative exit: %s" % str(alt_cand))

	# 5c. Verify ALL 4 exits blocked -> can_exit == false (NEVER forces dismount!)
	var blk_east := _make_qa_blocker(bus.STOPS[0] + Vector2(1.2, 0.0))
	var blk_south := _make_qa_blocker(bus.STOPS[0] + Vector2(0.0, 1.48))
	var blk_north := _make_qa_blocker(bus.STOPS[0] + Vector2(0.0, -1.48))
	await frames(2, "all_blocked")
	check(not bus.can_exit(m.avatar) and not bus.exit_vehicle(m.avatar), "never forces dismount when all exits blocked")
	blk_east.queue_free(); blk_south.queue_free(); blk_north.queue_free()
	await frames(2, "unblock_alt")
	# Execute the valid alternative dismount with preferred west still blocked!
	await tap(m.offer_btn)
	await wait_for(func(): return not bus.riding, 2.5, "completed valid alternative dismount when west blocked")
	await frames(6, "station_alt_exit")
	check(m.avatar.is_on_floor() and absf(m.avatar.global_position.x - (-17.55)) > 0.5, "clean grounded alternative exit: %s" % str(m.avatar.global_position))
	_audit_capsule_clearance("station_alt_exit_final")
	blk_west.queue_free()
	await frames(2, "clear_west_blk")

	# 5d. Verify Ahorro mode keeps shuttle exits usable & ride to Vivero del Alba!
	m.quality.set_mode(0, false)
	await frames(3, "ahorro_board")
	check(not furn.mesh_node.visible and furn.active_triangles == 0 and furn.active_surfaces == 0, "Ahorro 0 tris during shuttle use")
	bus.dwell = 8.0
	if not bus.can_board(m.avatar, false):
		await walk_to(bus.STOPS[0] + Vector2(-1.2, 0.0))
	await wait_for(func(): return bus.can_board(m.avatar, false) and m.offer_btn.visible and m.offer_btn.text == bus.BOARD_ACTION, 4.0, "Alba board action ready in Ahorro mode")
	bus.dwell = 1.5
	await tap(m.offer_btn)
	await wait_for(func(): return bus.riding and bus.transition.is_empty(), 2.5, "boarded Alba in Ahorro mode")
	await wait_for(func(): return bus.stop_index == 1 and not bus.moving and bus.can_exit(m.avatar), 16.0, "shuttle arrived at Vivero del Alba")
	await tap(m.offer_btn)
	await wait_for(func(): return not bus.riding, 2.5, "dismounted cleanly at Vivero del Alba in Ahorro mode")
	await frames(8, "vivero_exit")
	check(m.avatar.is_on_floor() and flat(m.avatar.position).distance_to(bus.STOPS[1]) < 1.5, "grounded local exit at Vivero in Ahorro")
	_audit_capsule_clearance("vivero_exit_final")

	# 6. Switch back to Alto, walk from Vivero stop past Station's NORTH facade (pressing against z=-6.50 -> 0 penetration!) and into Vivero del Alba!
	m.quality.set_mode(2, false)
	await frames(3, "alto_north")
	await walk_to(Vector2(-19.5, -7.8))
	await walk_to(Vector2(-19.5, -6.2), 1.0, true) # press directly into North wall z=-6.50!
	_audit_capsule_clearance("north_wall_press_jump", 0.66)
	await walk_to(Vector2(-21.6, -6.2), 1.0, true) # press directly under North high relay box!
	_audit_capsule_clearance("north_relay_press_jump", 0.66)

	# Follow exact v73_civil_shuttle_touch.gd route into Vivero del Alba doorway!
	await walk_to(Vector2(-13.0, -7.3))
	await walk_to(Vector2(-13.0, -12.0))
	await walk_to(Vector2(-15.2, -11.8))
	await walk_to(Vector2(-18.65, -11.8))
	check(m.nursery.covered(m.avatar.position), "reached Vivero del Alba interior via real V73 route")
	check(m.credits == init_credits and m.receipts == init_receipts, "player economy untouched across full R2 route")

	print("PASS AG-061-R2 %dHz: %d checks, %d bank probes, %d capsule-vs-mesh samples (min_clearance=%.4fm, max_penetration=%.4fm), %d modules (%d near / %d far tris / %d surfs / 0 new mats), %.1fm walk, V73 shuttle normal/blocked/all-blocked/Ahorro/Vivero OK, no Android FPS claim" % [
		hz, checks, bank_probes, capsule_samples, min_capsule_clearance, max_capsule_penetration, int(rep.modules), int(rep.near_triangles), int(rep.far_triangles), int(rep.surfaces), walked
	])
	root.remove_child(host)
	host.free()
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(save_path + suffix)
	quit(0)
