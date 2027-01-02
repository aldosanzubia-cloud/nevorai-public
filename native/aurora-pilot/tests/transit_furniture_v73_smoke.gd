extends SceneTree
## AG-061-TRÁNSITO independent verification at 30 and 60 Hz:
## - Budget (<= 1,200 near tris, <= 600 far tris, <= 3 opaque surfaces, 0 new mats/tex/lights/shadows/colliders)
## - Exact real visual terrain probing (Context_earth_1_0) and ramp edge support
## - Strict clearance from Alba shuttle corridor (x=-16.92..-15.78, z=-8.32..1.62), east wall,
##   doorway/ramp opening, label, T-07, Maia, Oren, and Vivero del Alba
## - 3 quality profiles (Ahorro=0 extra) and >= 4m LOD hysteresis (22/26m Equilibrado, 38/43m Alto)
## - Weather phases (clear/storm) and real touch traversal to Estación de Viajeros and Vivero del Alba

var m
var hz: int = 60
var checks: int = 0
var walked: float = 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		hz = clampi(int(args[0]), 30, 60)
	Engine.physics_ticks_per_second = hz
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error("AG-061-TRÁNSITO FAIL: " + msg)
		quit(1)
		assert(ok, msg)


func step() -> void:
	var prev: Vector3 = m.avatar.position
	await physics_frame
	var d := Vector2(m.avatar.position.x - prev.x, m.avatar.position.z - prev.z).length()
	check(m.recovery_count == 0 and m.avatar.position.y > -1.2 and d < 0.40, "continuous touch travel without recovery")
	walked += d


func frames(n: int) -> void:
	for _i in range(n):
		await step()


func touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 23
	e.position = pos
	e.pressed = pressed
	m.get_viewport().push_input(e, true)


func drag(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 23
	e.position = pos
	e.relative = rel
	m.get_viewport().push_input(e, true)


func walk_to(target: Vector2) -> void:
	var h: Control = m.touch_hud
	var p: Vector2 = h.safe_rect.position + h.safe_rect.size * Vector2(0.20, 0.82)
	var prev := Vector2.ZERO
	touch(p, true)
	var found := false
	for _i in range(hz * 35):
		var cur := Vector2(m.avatar.position.x, m.avatar.position.z)
		var delta := target - cur
		if delta.length() < 0.14:
			found = true
			break
		var local := Vector3(delta.x, 0.0, delta.y).rotated(Vector3.UP, -m.camera_rig.smoothed_yaw)
		var mag := clampf(delta.length() * 1.75, 0.42, 1.0)
		var d: Vector2 = Vector2(local.x, local.z).normalized() * 70.0 * float(h.scale_ui) * mag
		drag(p + d, d - prev)
		prev = d
		check(m.move_id == 23 and m.touch_move.length() > 0.12, "screen joystick captured")
		await step()
	touch(p + prev, false)
	await frames(ceili(hz * 0.30))
	check(found and m.avatar.is_on_floor() and Vector2(m.avatar.position.x, m.avatar.position.z).distance_to(target) < 0.35, "reached touch waypoint %s actual %s" % [str(target), str(m.avatar.position)])


func sample_earth_height(earth_faces: Array[PackedVector3Array], px: float, pz: float) -> float:
	var best := -INF
	var p := Vector2(px, pz)
	for f: PackedVector3Array in earth_faces:
		var a := Vector2(f[0].x, f[0].z)
		var b := Vector2(f[1].x, f[1].z) - a
		var c := Vector2(f[2].x, f[2].z) - a
		var den := b.cross(c)
		if absf(den) < 1e-6:
			continue
		var q := p - a
		var u := q.cross(c) / den
		var v := b.cross(q) / den
		if u >= -1e-4 and v >= -1e-4 and u + v <= 1.0001:
			best = maxf(best, f[0].y + (f[1].y - f[0].y) * u + (f[2].y - f[0].y) * v)
	return best


func _run() -> void:
	var save_path := "user://v73_transit_%d_%d.save" % [hz, Time.get_ticks_usec()]
	m = load("res://main.tscn").instantiate()
	m.local_save_test_path = save_path
	root.add_child(m)
	await frames(hz)

	var hall: Node3D = m.travel_hall
	var furn: Node3D = m.transit_furniture
	var lamps: Node3D = m.street_lamps
	var ctx: Node3D = m.world.get_node("OriginalWorldContext")
	check(is_instance_valid(hall) and hall.enabled and is_instance_valid(furn) and furn.mounted, "travel hall and transit furniture mounted")
	check(hall.triangles == 584 and hall.surfaces == 2, "AuroraTravelHall legacy geometry untouched")

	# 1. Budget & zero-extra-resource checks
	var rep: Dictionary = furn.get_budget_report()
	check(int(rep.modules) == 6, "6 modular transit furniture units")
	check(int(rep.near_triangles) > 0 and int(rep.near_triangles) <= 1200, "near triangles <= 1,200 cap")
	check(int(rep.far_triangles) > 0 and int(rep.far_triangles) <= 600 and int(rep.far_triangles) < int(rep.near_triangles), "far triangles <= 600 cap and reduced from near")
	check(int(rep.surfaces) == 3, "exact 3 opaque surfaces (Mineral, Metal, Patina)")
	check(int(rep.new_materials) == 0 and int(rep.new_textures) == 0 and not bool(rep.alpha_overdraw), "zero new materials/textures and zero alpha overdraw")
	check(furn.find_children("*", "Light3D", true, false).is_empty(), "zero Light3D added")
	check(furn.find_children("*", "CollisionShape3D", true, false).is_empty(), "zero CollisionShape3D added")
	check(furn.mesh_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow casting added")

	# Verify exact shared authorized materials
	var m_stone: Material = (hall.get_node("MineralFoundation") as MeshInstance3D).mesh.surface_get_material(0)
	var m_metal: Material = (lamps.get_node("StreetLampMetal") as MeshInstance3D).mesh.surface_get_material(0)
	var m_patina: Material = (hall.get_node("BronzeAndAzureHall") as MeshInstance3D).mesh.surface_get_material(0)
	for lod_mesh: ArrayMesh in [furn.near_mesh, furn.far_mesh]:
		check(lod_mesh.get_surface_count() == 3, "both LODs have 3 opaque surfaces")
		check(lod_mesh.surface_get_material(0) == m_stone, "surface 0 reuses authorized MineralFoundation material")
		check(lod_mesh.surface_get_material(1) == m_metal, "surface 1 reuses authorized StreetLampMetal material")
		check(lod_mesh.surface_get_material(2) == m_patina, "surface 2 reuses authorized BronzeAndAzureHall material")

	# 2. Inspect every vertex & normal in both LODs for clearance, non-degeneracy, and label/doorway safety
	for lod_mesh: ArrayMesh in [furn.near_mesh, furn.far_mesh]:
		for s in range(lod_mesh.get_surface_count()):
			var arr: Array = lod_mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			check(vs.size() > 0 and vs.size() % 3 == 0 and ns.size() == vs.size(), "valid surface arrays")
			for i in range(0, vs.size(), 3):
				var a := vs[i]; var b := vs[i + 1]; var c := vs[i + 2]
				check((c - a).cross(b - a).length() > 1e-7, "non-degenerate triangle")
				for j in range(3):
					var v := vs[i + j]; var n := ns[i + j]
					check(v.is_finite() and n.is_finite() and absf(n.length() - 1.0) < 0.002, "finite unit normals")
					# Strictly west of Alba shuttle corridor (x in [-16.92, -15.78], z in [-8.32, 1.62]) & station east wall (-17.25)
					check(v.x <= -17.45, "strictly >= 0.53m west of Alba shuttle corridor and >= 0.20m west of east wall: %s" % str(v))
					# Inside west perimeter wall
					check(v.x >= -24.00, "inside west perimeter wall: %s" % str(v))
					# Strictly south of T-07 patrol (z=-9.0) & Vivero del Alba (z=-9.0) with > 2m clearance
					check(v.z >= -6.80 and v.z <= 3.10, "within safe station transit band: %s" % str(v))
					# Doorway walk-through volume completely clear (x in [-21.40, -19.10], z in [-0.55, 3.05], y in [1.05, 2.84])
					var in_doorway := (v.x > -21.40 and v.x < -19.10 and v.z > -0.55 and v.z < 3.05 and v.y > 1.05 and v.y < 2.84)
					check(not in_doorway, "doorway and ramp walk volume unobstructed: %s" % str(v))
					# Does not occlude TravelTitle label (world_y ~ 3.68)
					check(v.y <= 3.46, "below TravelTitle header sign (y=3.68): %s" % str(v))

	# 3. Independent visual terrain mesh support probes against Context_earth_1_0
	var earth_node := ctx.get_node("Context_earth_1_0") as MeshInstance3D
	var e_arr: Array = earth_node.mesh.surface_get_arrays(0)
	var e_vs: PackedVector3Array = e_arr[Mesh.ARRAY_VERTEX]
	var e_xf: Transform3D = earth_node.global_transform
	var earth_faces: Array[PackedVector3Array] = []
	for i in range(0, e_vs.size(), 3):
		var a := e_xf * e_vs[i]; var b := e_xf * e_vs[i + 1]; var c := e_xf * e_vs[i + 2]
		if maxf(a.x, maxf(b.x, c.x)) < -25.0 or minf(a.x, minf(b.x, c.x)) > -16.0:
			continue
		if maxf(a.z, maxf(b.z, c.z)) < -9.5 or minf(a.z, minf(b.z, c.z)) > 5.5:
			continue
		earth_faces.append(PackedVector3Array([a, b, c]))
	var ground_probes := 0
	for rec: Dictionary in furn.module_records:
		if not bool(rec.grounded):
			continue
		var fp: Rect2 = rec.footprint
		var box: AABB = rec.aabb
		if str(rec.name) == "RampEdgeCopingTrim":
			# Check toe grounding at both ramp outer toes
			for rx: float in [-21.45, -19.05]:
				var gy := sample_earth_height(earth_faces, rx, 3.02)
				check(is_finite(gy) and gy - box.position.y >= 0.04, "ramp coping toe rooted into visual terrain")
				ground_probes += 1
			continue
		for ix in range(3):
			for iz in range(3):
				var px := lerpf(fp.position.x, fp.end.x, float(ix) * 0.5)
				var pz := lerpf(fp.position.y, fp.end.y, float(iz) * 0.5)
				var gy := sample_earth_height(earth_faces, px, pz)
				check(is_finite(gy) and gy - box.position.y >= 0.04 and gy - box.position.y < 1.2, "grounded module %s rooted into visual terrain (gy=%.3f lo=%.3f)" % [rec.name, gy, box.position.y])
				ground_probes += 1

	# 4. Quality profiles & >= 4m hysteresis (Ahorro=0, Equilibrado 22/26m, Alto 38/43m)
	m.quality.set_mode(0, false)
	await frames(4)
	var r0: Dictionary = furn.get_budget_report()
	check(int(r0.mode) == 0 and int(r0.active_triangles) == 0 and int(r0.active_surfaces) == 0 and not furn.mesh_node.visible, "Ahorro hides transit furniture (0 extra tris/surfaces)")

	var edge_x: float = furn.bounds.end.x
	var mid_z: float = (furn.bounds.position.z + furn.bounds.end.z) * 0.5
	# Equilibrado (enter 22m, exit 26m -> 4m hysteresis)
	furn.update_lod(Vector3(edge_x + 30.0, 0.2, mid_z), Vector3(edge_x + 30.0, 2.0, mid_z), 1)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Equilibrado far at 30m")
	furn.update_lod(Vector3(edge_x + 24.0, 0.2, mid_z), Vector3(edge_x + 24.0, 2.0, mid_z), 1)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Equilibrado hysteresis holds far at 24m")
	furn.update_lod(Vector3(edge_x + 20.0, 0.2, mid_z), Vector3(edge_x + 20.0, 2.0, mid_z), 1)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Equilibrado switches near at 20m")
	furn.update_lod(Vector3(edge_x + 24.0, 0.2, mid_z), Vector3(edge_x + 24.0, 2.0, mid_z), 1)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Equilibrado hysteresis holds near at 24m")
	furn.update_lod(Vector3(edge_x + 28.0, 0.2, mid_z), Vector3(edge_x + 28.0, 2.0, mid_z), 1)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Equilibrado returns far at 28m")

	# Alto (enter 38m, exit 43m -> 5m hysteresis)
	furn.update_lod(Vector3(edge_x + 46.0, 0.2, mid_z), Vector3(edge_x + 46.0, 2.0, mid_z), 2)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Alto far at 46m")
	furn.update_lod(Vector3(edge_x + 40.5, 0.2, mid_z), Vector3(edge_x + 40.5, 2.0, mid_z), 2)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Alto hysteresis holds far at 40.5m")
	furn.update_lod(Vector3(edge_x + 36.0, 0.2, mid_z), Vector3(edge_x + 36.0, 2.0, mid_z), 2)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Alto switches near at 36m")
	furn.update_lod(Vector3(edge_x + 40.5, 0.2, mid_z), Vector3(edge_x + 40.5, 2.0, mid_z), 2)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Alto hysteresis holds near at 40.5m")
	furn.update_lod(Vector3(edge_x + 45.0, 0.2, mid_z), Vector3(edge_x + 45.0, 2.0, mid_z), 2)
	check(not furn.near_active and furn.mesh_node.mesh == furn.far_mesh, "Alto returns far at 45m")

	# 5. Weather phases (Clear & Storm)
	m.quality.set_mode(1, false)
	if is_instance_valid(m.weather):
		m.weather.set_process(false)
		for phase_val: int in [0, 38]:
			m.weather.apply_phase(phase_val)
			await frames(4)
			check(furn.mesh_node.visible and furn.active_surfaces == 3 and furn.active_triangles <= 1200, "stable under weather phase %d" % phase_val)
		m.weather.apply_phase(0)

	# 6. Real physical touch traversal at hz (30 or 60 Hz): walk to Estación de Viajeros, enter, exit, walk to Vivero del Alba
	await walk_to(Vector2(0.0, m.avatar.position.z))
	await walk_to(Vector2(0.0, 8.0))
	await walk_to(Vector2(-10.0, 8.0))
	await walk_to(Vector2(-12.0, 2.8))
	var ramp_foot := Vector2(hall.to_global(Vector3(-11.5, 0.0, 5.3)).x, hall.to_global(Vector3(-11.5, 0.0, 5.3)).z)
	var hall_inside := Vector2(hall.to_global(Vector3(-17.0, 0.0, 5.3)).x, hall.to_global(Vector3(-17.0, 0.0, 5.3)).z)
	await walk_to(ramp_foot)
	check(furn.near_active and furn.mesh_node.mesh == furn.near_mesh, "Equilibrado switched to near LOD upon reaching Estacion de Viajeros")
	await walk_to(hall_inside)
	check(hall.covered(m.avatar.position) and m.region_name() == "Interior · Estación de viajeros", "entered Estacion de Viajeros cleanly past transit furniture")
	await walk_to(ramp_foot)
	# Walk north past Oren (standing at -16.0, 3.1) through the free corridor to Vivero del Alba ramp (-15.3..-18.0, -11.8)
	await walk_to(Vector2(-16.6, 4.5))
	await walk_to(Vector2(-16.6, -9.5))
	await walk_to(Vector2(-14.8, -11.8))
	await walk_to(Vector2(-18.8, -11.8))
	check(is_instance_valid(m.nursery) and m.nursery.enabled, "reached Vivero del Alba cleanly with zero obstruction")
	check(m.credits == 180 and m.receipts == 0 and m.gear.is_empty(), "player credits, receipts, and gear completely untouched")

	print("PASS AG-061-TRÁNSITO %dHz: %d checks, %d visual ground probes, %d modules (%d near / %d far tris / %d surfaces / 0 new mats / 0 alpha), %.1fm real touch walk, no Android FPS claim" % [
		hz, checks, ground_probes, int(rep.modules), int(rep.near_triangles), int(rep.far_triangles), int(rep.surfaces), walked
	])
	root.remove_child(m)
	m.free()
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(save_path + suffix)
	quit(0)
