extends SceneTree
## Independent geometry, grounding, LOD, weather, profile, and physical touch
## verification for AuroraHorizonVegetation (AG-060-VERDE).
## Works at both --fixed-fps 60 and --fixed-fps 30.

var m
var checks: int = 0
var traveled: float = 0.0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error("AG-060-VERDE FAIL: " + msg)
		quit(1)
		assert(ok, msg)


func frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	m.get_viewport().push_input(e, true)


func drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = rel
	m.get_viewport().push_input(e, true)


func walk_touch(dir: Vector2, stop: Callable, limit: int = 1600) -> void:
	var h: Control = m.touch_hud
	var p: Vector2 = h.safe_rect.position + h.safe_rect.size * Vector2(0.20, 0.82)
	var r: Vector2 = dir * 70.0 * h.scale_ui
	touch(17, p, true)
	drag(17, p + r, r)
	check(m.move_id == 17, "actual touch joystick captured")
	var got := false
	for _i in range(limit):
		var old: Vector3 = m.avatar.position
		await physics_frame
		var step: float = m.avatar.position.distance_to(old)
		traveled += step
		check(step < 0.45 and m.recovery_count == 0, "continuous physical touch path without recovery")
		if stop.call():
			got = true
			break
	touch(17, p + r, false)
	await frames(10)
	check(got and m.avatar.is_on_floor(), "reached physical touch milestone on floor (got=%s pos=%s dir=%s)" % [str(got), str(m.avatar.position), str(dir)])


func bank_height(vs: PackedVector3Array, tri_count: int, p: Vector2) -> float:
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
		if u >= -1e-5 and v >= -1e-5 and u + v <= 1.00001:
			return vs[k].y + (vs[k + 1].y - vs[k].y) * u + (vs[k + 2].y - vs[k].y) * v
	return -INF


func _run() -> void:
	m = load("res://main.tscn").instantiate()
	m.local_save_test_path = "user://veg-v73-" + str(Time.get_ticks_usec()) + ".save"
	root.add_child(m)
	await frames(30)

	var horizon: Node3D = m.world.get_node("AuroraBoundaryLandscape")
	var veg: Node3D = m.world.get_node("AuroraHorizonVegetation")
	var grass: Node3D = m.world.get_node("AuroraGrassTufts")
	check(is_instance_valid(horizon) and is_instance_valid(veg) and is_instance_valid(grass), "core vegetation nodes present")

	# 1. Verify legacy horizon & 240 grass roots remain untouched
	check(horizon.get_child_count() == 4 and horizon.triangles == 2316 and horizon.forest_count == 24 and horizon.city_count == 8, "legacy AuroraBoundaryLandscape completely untouched")
	var grass_roots := 0
	for b in grass.batches:
		grass_roots += b.multimesh.instance_count
	check(grass_roots == 240, "all 240 AuroraGrassTufts roots preserved")

	# 2. Budget & zero-extra-resource verification
	var rep: Dictionary = veg.get_budget_report()
	check(int(rep.sectors) == 3 and int(rep.sectors) <= 3, "at most 3 opaque sector batches")
	check(int(rep.plants) == 27, "27 curated botanical plants placed")
	check(int(rep.near_total_triangles) <= 1500 and int(rep.near_total_triangles) > 0, "near triangles <= 1,500 budget")
	check(int(rep.far_total_triangles) > 0 and int(rep.far_total_triangles) < int(rep.near_total_triangles), "far LOD reduces triangle count")
	check(int(rep.new_materials) == 0 and int(rep.new_textures) == 0 and not bool(rep.alpha_overdraw), "zero new materials/textures and zero alpha overdraw")
	check(veg.find_children("*", "Light3D", true, false).is_empty(), "zero Light3D nodes added")
	check(veg.find_children("*", "CollisionShape3D", true, false).is_empty(), "zero CollisionShape3D nodes added")

	# 3. Inspect real meshes: material reuse, normals, exterior placement, color diversity
	var distinct_colors := {}
	for s_idx in range(veg.sectors.size()):
		var sec: Dictionary = veg.sectors[s_idx]
		var mi: MeshInstance3D = sec.node
		check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow casting per plant batch")
		for lod_mesh: ArrayMesh in [sec.near_mesh, sec.far_mesh]:
			check(lod_mesh.get_surface_count() == 1, "one opaque surface per sector batch")
			check(lod_mesh.surface_get_material(0) == horizon.material, "reuses AuroraBoundaryLandscape shared material")
			var arr: Array = lod_mesh.surface_get_arrays(0)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			check(vs.size() > 0 and vs.size() % 3 == 0 and ns.size() == vs.size() and cs.size() == vs.size(), "valid mesh arrays")
			for i in range(0, vs.size(), 3):
				var a := vs[i]
				var b := vs[i + 1]
				var c := vs[i + 2]
				var tri_cross := (c - a).cross(b - a)
				check(tri_cross.length() > 1e-6, "no degenerate triangles")
				for j in range(3):
					var v := vs[i + j]
					var n := ns[i + j]
					check(v.is_finite() and n.is_finite() and absf(n.length() - 1.0) < 0.002, "finite unit normals")
					# Strictly outside physical perimeter walls & east pocket (no overlap with roads/routes/buildings/fauna)
					var in_main_box := (v.x > -24.0 and v.x < 24.0 and v.z > -21.0 and v.z < 55.0)
					var in_east_pocket := (v.x > 24.0 and v.x < 44.0 and v.z > 30.0 and v.z < 55.0)
					check(not in_main_box and not in_east_pocket, "all vegetation strictly outside navigable district & east pocket")
					if sec.name == "WestHorizonGrove":
						check(v.x <= -24.0, "west grove strictly west of perimeter wall")
					elif sec.name == "NorthHorizonGrove":
						check(v.z <= -21.0, "north grove strictly north of perimeter wall")
					elif sec.name == "SouthHorizonGrove":
						check(v.z >= 55.0, "south grove strictly south of perimeter wall")
					var ck := "%d_%d_%d" % [int(round(cs[i + j].r * 10.0)), int(round(cs[i + j].g * 10.0)), int(round(cs[i + j].b * 10.0))]
					distinct_colors[ck] = true
	check(distinct_colors.size() >= 12, "perceptible palette variety across bark and foliage")

	# 4. Exact bank grounding on all 27 plants (zero floating trees or shrubs) + archetype diversity
	var archetypes := {}
	var bank_cache := {}
	var bank_tri_map := {0: 200, 1: 140, 3: 140}
	for side_idx: int in [0, 1, 3]:
		var h_node := horizon.get_node("HorizonSector%d" % side_idx) as MeshInstance3D
		bank_cache[side_idx] = h_node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ground_probes := 0
	for rec: Dictionary in veg.plant_records:
		archetypes[str(rec.archetype)] = int(archetypes.get(str(rec.archetype), 0)) + 1
		var side_idx: int = int(rec.horizon_side)
		var bank_vs: PackedVector3Array = bank_cache[side_idx]
		var bank_tris: int = int(bank_tri_map[side_idx])
		var anchor: Vector2 = rec.anchor
		var p_aabb: AABB = rec.aabb
		var lowest_y: float = p_aabb.position.y
		var center_h: float = bank_height(bank_vs, bank_tris, anchor)
		check(is_finite(center_h) and center_h - lowest_y >= 0.14 and p_aabb.end.y - center_h > 0.30, "plant center rooted and visible above bank (%s %s)" % [rec.archetype, str(anchor)])
		ground_probes += 1
		var rr: float = float(rec.root_radius)
		for k in range(8):
			var ang := TAU * float(k) / 8.0
			var probe := anchor + Vector2(cos(ang) * rr, sin(ang) * rr)
			var bh: float = bank_height(bank_vs, bank_tris, probe)
			check(is_finite(bh) and bh - lowest_y >= 0.12 and bh - lowest_y < 4.2, "plant root perimeter buried (%s %s bh=%.3f lo=%.3f diff=%.3f)" % [rec.archetype, str(anchor), bh, lowest_y, bh - lowest_y])
			ground_probes += 1
	check(archetypes.size() == 4, "all 4 original botanical archetypes present")
	check(int(archetypes.get("broadleaf", 0)) >= 5 and int(archetypes.get("conifer", 0)) >= 5 and int(archetypes.get("twin", 0)) >= 3 and int(archetypes.get("shrub", 0)) >= 6, "balanced botanical mix")

	# 5. Profile adaptation & hysteresis verification (Ahorro=0, Equilibrado=1, Alto=2)
	m.quality.set_mode(0, false)
	await frames(4)
	var rep0: Dictionary = veg.get_budget_report()
	check(int(rep0.mode) == 0 and int(rep0.active_triangles) == 0 and int(rep0.active_surfaces) == 0, "Ahorro profile adds zero triangles and zero surfaces")
	for sec: Dictionary in veg.sectors:
		check(not (sec.node as MeshInstance3D).visible, "Ahorro hides vegetation batches")

	# Test Equilibrado hysteresis explicitly on WestHorizonGrove (enter=22m, exit=26m)
	var west_sec: Dictionary = veg.sectors[0]
	var west_mi: MeshInstance3D = west_sec.node
	var west_edge_x: float = (west_sec.bounds as AABB).end.x
	var mid_z: float = ((west_sec.bounds as AABB).position.z + (west_sec.bounds as AABB).end.z) * 0.5
	veg.update_lod(Vector3(west_edge_x + 30.0, 0.2, mid_z), Vector3(west_edge_x + 30.0, 2.0, mid_z), 1)
	check(not bool(west_sec.near_active) and west_mi.mesh == west_sec.far_mesh, "Equilibrado far at 30m")
	# Step inside hysteresis band (24m) from far -> must stay far (zero oscillation)
	veg.update_lod(Vector3(west_edge_x + 24.0, 0.2, mid_z), Vector3(west_edge_x + 24.0, 2.0, mid_z), 1)
	check(not bool(west_sec.near_active) and west_mi.mesh == west_sec.far_mesh, "Equilibrado hysteresis holds far at 24m")
	# Cross enter threshold (20m) -> switches to near
	veg.update_lod(Vector3(west_edge_x + 20.0, 0.2, mid_z), Vector3(west_edge_x + 20.0, 2.0, mid_z), 1)
	check(bool(west_sec.near_active) and west_mi.mesh == west_sec.near_mesh, "Equilibrado switches near at 20m")
	# Step back inside hysteresis band (24m) from near -> must hold near
	veg.update_lod(Vector3(west_edge_x + 24.0, 0.2, mid_z), Vector3(west_edge_x + 24.0, 2.0, mid_z), 1)
	check(bool(west_sec.near_active) and west_mi.mesh == west_sec.near_mesh, "Equilibrado hysteresis holds near at 24m")
	# Cross exit threshold (27m) -> switches back to far
	veg.update_lod(Vector3(west_edge_x + 27.0, 0.2, mid_z), Vector3(west_edge_x + 27.0, 2.0, mid_z), 1)
	check(not bool(west_sec.near_active) and west_mi.mesh == west_sec.far_mesh, "Equilibrado switches back to far at 27m")

	# Test Alto hysteresis explicitly (enter=38m, exit=43m)
	veg.update_lod(Vector3(west_edge_x + 46.0, 0.2, mid_z), Vector3(west_edge_x + 46.0, 2.0, mid_z), 2)
	check(not bool(west_sec.near_active) and west_mi.mesh == west_sec.far_mesh, "Alto far at 46m")
	veg.update_lod(Vector3(west_edge_x + 40.5, 0.2, mid_z), Vector3(west_edge_x + 40.5, 2.0, mid_z), 2)
	check(not bool(west_sec.near_active) and west_mi.mesh == west_sec.far_mesh, "Alto hysteresis holds far at 40.5m")
	veg.update_lod(Vector3(west_edge_x + 36.0, 0.2, mid_z), Vector3(west_edge_x + 36.0, 2.0, mid_z), 2)
	check(bool(west_sec.near_active) and west_mi.mesh == west_sec.near_mesh, "Alto switches near at 36m")
	veg.update_lod(Vector3(west_edge_x + 40.5, 0.2, mid_z), Vector3(west_edge_x + 40.5, 2.0, mid_z), 2)
	check(bool(west_sec.near_active) and west_mi.mesh == west_sec.near_mesh, "Alto hysteresis holds near at 40.5m")
	veg.update_lod(Vector3(west_edge_x + 45.0, 0.2, mid_z), Vector3(west_edge_x + 45.0, 2.0, mid_z), 2)
	check(not bool(west_sec.near_active) and west_mi.mesh == west_sec.far_mesh, "Alto switches back to far at 45m")

	# 6. Weather phases (Clear & Storm) with fog on/off
	m.quality.set_mode(2, false)
	if is_instance_valid(m.weather):
		m.weather.set_process(false)
		for phase_val: int in [0, 38]:
			m.weather.apply_phase(phase_val)
			await frames(4)
			var wrep: Dictionary = veg.get_budget_report()
			check(int(wrep.active_surfaces) == 3 and int(wrep.active_triangles) <= 1500, "vegetation stable in weather phase %d" % phase_val)
		m.weather.apply_phase(0)

	# 7. Real touch traversal (30/60 Hz) in Equilibrado profile: walk west to trigger near LOD, walk back east to trigger far LOD
	m.quality.set_mode(1, false)
	await frames(6)
	# Follow clear central road first (x <= 0), go north to clear cross-path (z <= 8), then walk west toward Pradera Oeste
	await walk_touch(Vector2(0, 1), func(): return m.avatar.position.x <= 0.0)
	await walk_touch(Vector2(-1, 0), func(): return m.avatar.position.z <= 8.0)
	await walk_touch(Vector2(0, 1), func(): return m.avatar.position.x <= -4.5)
	await frames(6)
	check(bool(veg.sectors[0].near_active), "WestHorizonGrove switched to near LOD during real touch walk west")
	# Walk back east along open corridor (z >= 32) past Equilibrado exit threshold (26m) including camera offset
	await walk_touch(Vector2(0, -1), func(): return m.avatar.position.x >= 0.0)
	await walk_touch(Vector2(1, 0), func(): return m.avatar.position.z >= 32.0)
	await walk_touch(Vector2(0, -1), func(): return m.avatar.position.x >= 8.0)
	await frames(6)
	check(not bool(veg.sectors[0].near_active), "WestHorizonGrove returned to far LOD after walking east")

	# Verify landmarks, civic workers, nursery, police, and fauna remain valid & intact
	check(is_instance_valid(m.travel_hall) and is_instance_valid(m.nursery) and is_instance_valid(m.police_station), "Estacion de Viajeros, Vivero del Alba, and Comisaria intact")
	check(is_instance_valid(m.civic_workers) and not m.luxids.is_empty(), "Oren/Maia and Luxidos fauna intact")

	print("PASS AG-060-VERDE horizon vegetation: %d checks, %d bank ground probes, %d plants (%d near tris / %d far tris / %d surfaces / 0 new mats / 0 alpha), %.1fm touch walk, no Android FPS claim" % [
		checks, ground_probes, int(rep.plants), int(rep.near_total_triangles), int(rep.far_total_triangles), int(rep.sectors), traveled
	])
	quit(0)
