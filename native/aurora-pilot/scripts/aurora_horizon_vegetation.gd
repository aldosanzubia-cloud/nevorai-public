extends Node3D
## Natural horizon vegetation groves for Aurora (AG-060-VERDE).
## Enhances West, North, and South hillside silhouettes strictly outside the
## physical perimeter walls using 4 original opaque botanical archetypes:
##   - broadleaf: tapered forked trunk + diverging limbs + rounded 2-band multi-lobe crown
##   - conifer: slender trunk + staggered scalloped drooping bough tiers + feathered spire
##   - twin: pale-ash split twin stems + sunlit olive-gold rounded canopy clusters
##   - shrub: rooted 2-mound rounded understory bushes nestled at tree-cluster bases
##
## Shading & budget:
##   - Soft radial/upward-blended vertex normals on foliage avoid harsh crystal faceting
##     while staying 100% opaque (0 alpha overdraw) and reusing AuroraBoundaryLandscape.material
##     (0 new materials, 0 new textures, 0 Light3D, 0 shadow casters, 0 colliders).
##   - 3 opaque sector batches (West, North, South), <= 1,500 visible triangles at near detail.
##   - Profile & distance LOD with hysteresis:
##       * Ahorro (0): hidden (0 additional triangles/surfaces; preserves baseline complexity).
##       * Equilibrado (1): near detail <= 22 m (exit 26 m), far detail beyond.
##       * Alto (2): near detail <= 38 m (exit 43 m), far detail beyond.

const MAX_NEAR_TRIANGLES := 1500
const MAX_OPAQUE_SURFACES := 3

const NEAR_ENTER := [0.0, 22.0, 38.0]
const NEAR_EXIT := [0.0, 26.0, 43.0]

# Strict exterior clearance outside the physical perimeter walls (no overlap with roads/routes/buildings/fauna)
const PLAYABLE_MIN_X := -24.0
const PLAYABLE_MAX_X := 24.0
const PLAYABLE_MIN_Z := -21.0
const PLAYABLE_MAX_Z := 55.0
const WALL_MARGIN := 0.20

# Curated hillside grove specifications:
# [archetype, x, z, radius, height, seed_id, color_variant]
# All sites sit outside physical perimeter walls and >= 2.2 m clear of legacy ridge tree anchors.
const SECTOR_SPECS := [
	{
		"name": "WestHorizonGrove",
		"horizon_side": 0,
		"bank_tris": 200,
		"plants": [
			["conifer",   -29.2, -13.5, 1.55, 5.9, 101, 0],
			["broadleaf", -27.4, -10.4, 1.80, 4.9, 102, 0],
			["shrub",     -27.9, -12.0, 1.28, 1.40, 103, 0],
			["conifer",   -28.9,   1.6, 1.64, 6.2, 104, 1],
			["shrub",     -27.9,   3.3, 1.32, 1.45, 106, 1],
			["broadleaf", -27.6,   5.1, 1.92, 5.3, 105, 1],
			["twin",      -30.2,  11.4, 1.72, 5.1, 107, 0],
			["conifer",   -28.5,  15.6, 1.52, 5.6, 108, 2],
			["shrub",     -28.9,  13.6, 1.25, 1.35, 109, 2],
			["broadleaf", -28.0,  26.8, 1.88, 5.2, 110, 2],
			["twin",      -29.8,  30.8, 1.68, 4.9, 111, 1],
			["shrub",     -28.3,  28.9, 1.28, 1.40, 112, 0],
			["conifer",   -28.6,  42.2, 1.58, 6.0, 113, 0],
		],
	},
	{
		"name": "NorthHorizonGrove",
		"horizon_side": 3,
		"bank_tris": 140,
		"plants": [
			["broadleaf", -16.2, -26.2, 1.82, 5.1, 201, 1],
			["conifer",    -8.4, -27.2, 1.60, 6.1, 203, 0],
			["shrub",     -10.2, -26.2, 1.28, 1.40, 202, 1],
			["twin",       -1.2, -25.4, 1.66, 4.9, 204, 0],
			["shrub",       1.4, -25.9, 1.26, 1.38, 205, 2],
			["broadleaf",   4.0, -26.8, 1.90, 5.3, 206, 2],
			["conifer",    11.8, -26.6, 1.56, 5.8, 207, 1],
		],
	},
	{
		"name": "SouthHorizonGrove",
		"horizon_side": 1,
		"bank_tris": 140,
		"plants": [
			["conifer",   -12.4,  60.4, 1.58, 6.0, 301, 1],
			["broadleaf",  -2.8,  59.8, 1.88, 5.2, 303, 0],
			["shrub",      -0.6,  59.1, 1.28, 1.40, 304, 1],
			["twin",        6.8,  59.2, 1.70, 5.0, 305, 1],
			["broadleaf",  16.6,  60.2, 1.86, 5.1, 307, 2],
			["shrub",      17.9,  60.6, 1.26, 1.36, 306, 0],
			["conifer",    19.4,  61.8, 1.54, 5.7, 308, 2],
		],
	},
]

var shared_material: StandardMaterial3D
var sectors: Array[Dictionary] = []
var plant_records: Array[Dictionary] = []
var near_total_triangles: int = 0
var far_total_triangles: int = 0
var active_triangles: int = 0
var active_surfaces: int = 0
var current_mode: int = -1
var lod_switches: int = 0


func setup(horizon: Node3D, _terrain: Node3D = null) -> bool:
	if not is_instance_valid(horizon) or horizon.material == null:
		return false
	shared_material = horizon.material as StandardMaterial3D
	if shared_material == null:
		return false

	sectors.clear()
	plant_records.clear()
	near_total_triangles = 0
	far_total_triangles = 0

	for spec: Dictionary in SECTOR_SPECS:
		var side_idx: int = int(spec.horizon_side)
		var sector_node := horizon.get_node_or_null("HorizonSector%d" % side_idx) as MeshInstance3D
		if sector_node == null or sector_node.mesh == null:
			return false
		var bank_faces: Array[PackedVector3Array] = _extract_bank_faces(sector_node.mesh, int(spec.bank_tris))
		if bank_faces.is_empty():
			return false

		var near_st := SurfaceTool.new()
		near_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		near_st.set_material(shared_material)
		var far_st := SurfaceTool.new()
		far_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		far_st.set_material(shared_material)

		var near_cnt := [0]
		var far_cnt := [0]
		var bounds := AABB()
		var has_bounds := false

		for p_spec: Array in spec.plants:
			var kind: String = str(p_spec[0])
			var px: float = float(p_spec[1])
			var pz: float = float(p_spec[2])
			var rad: float = float(p_spec[3])
			var h: float = float(p_spec[4])
			var sid: int = int(p_spec[5])
			var cvar: int = int(p_spec[6])
			var root_r: float = rad * (1.42 if kind == "shrub" else 0.26)
			var bury: float = 0.30 if kind == "shrub" else 0.26
			var support_info: Dictionary = _sample_rooted_base(bank_faces, px, pz, root_r, bury)
			if not bool(support_info.ok):
				return false
			var base: Vector3 = support_info.base
			var center_y: float = float(support_info.center_y)
			var plant_box: AABB = _emit_plant(near_st, near_cnt, kind, base, center_y, rad, h, sid, cvar, true)
			_emit_plant(far_st, far_cnt, kind, base, center_y, rad, h, sid, cvar, false)
			bounds = plant_box if not has_bounds else bounds.merge(plant_box)
			has_bounds = true
			plant_records.append({
				"sector": str(spec.name),
				"horizon_side": side_idx,
				"archetype": kind,
				"anchor": Vector2(px, pz),
				"base": base,
				"center_y": center_y,
				"bank_min_y": float(support_info.min_y),
				"bank_max_y": float(support_info.max_y),
				"root_radius": root_r,
				"radius": rad,
				"height": h,
				"aabb": plant_box,
			})

		var near_mesh: ArrayMesh = near_st.commit()
		var far_mesh: ArrayMesh = far_st.commit()
		if near_mesh == null or far_mesh == null:
			return false
		var mi := MeshInstance3D.new()
		mi.name = str(spec.name)
		mi.mesh = near_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

		near_total_triangles += int(near_cnt[0])
		far_total_triangles += int(far_cnt[0])
		sectors.append({
			"name": str(spec.name),
			"node": mi,
			"near_mesh": near_mesh,
			"far_mesh": far_mesh,
			"near_tris": int(near_cnt[0]),
			"far_tris": int(far_cnt[0]),
			"bounds": bounds,
			"near_active": true,
		})

	if sectors.size() > MAX_OPAQUE_SURFACES or near_total_triangles > MAX_NEAR_TRIANGLES:
		return false

	# Default to Equilibrado until main.gd calls update_lod with live player/camera/quality
	update_lod(Vector3(3.8, 0.2, 25.0), Vector3(3.8, 2.0, 29.0), 1)
	return true


func update_lod(player_pos: Vector3, camera_pos: Vector3, quality_mode: int) -> void:
	var mode: int = clampi(quality_mode, 0, 2)
	var mode_changed: bool = (mode != current_mode)
	current_mode = mode
	var vis_tris := 0
	var vis_surfs := 0
	for s: Dictionary in sectors:
		var mi: MeshInstance3D = s.node
		if not is_instance_valid(mi):
			continue
		if mode == 0:
			# Ahorro: strictly zero extra triangles/surfaces above V71 baseline
			mi.visible = false
			continue
		mi.visible = true
		var dist: float = minf(_aabb_dist_xz(s.bounds as AABB, player_pos), _aabb_dist_xz(s.bounds as AABB, camera_pos))
		var was_near: bool = bool(s.near_active)
		var want_near: bool = was_near
		if mode_changed:
			want_near = (dist <= float(NEAR_ENTER[mode]))
		elif was_near and dist >= float(NEAR_EXIT[mode]):
			want_near = false
		elif not was_near and dist <= float(NEAR_ENTER[mode]):
			want_near = true
		if want_near != was_near or mi.mesh != (s.near_mesh if want_near else s.far_mesh):
			s.near_active = want_near
			mi.mesh = s.near_mesh if want_near else s.far_mesh
			if not mode_changed:
				lod_switches += 1
		vis_tris += int(s.near_tris) if want_near else int(s.far_tris)
		vis_surfs += 1
	active_triangles = vis_tris
	active_surfaces = vis_surfs


func get_budget_report() -> Dictionary:
	return {
		"mode": current_mode,
		"sectors": sectors.size(),
		"plants": plant_records.size(),
		"near_total_triangles": near_total_triangles,
		"far_total_triangles": far_total_triangles,
		"active_triangles": active_triangles,
		"active_surfaces": active_surfaces,
		"new_materials": 0,
		"new_textures": 0,
		"alpha_overdraw": false,
		"lod_switches": lod_switches,
	}


func _aabb_dist_xz(box: AABB, p: Vector3) -> float:
	var dx: float = maxf(0.0, maxf(box.position.x - p.x, p.x - box.end.x))
	var dz: float = maxf(0.0, maxf(box.position.z - p.z, p.z - box.end.z))
	return Vector2(dx, dz).length()


func _extract_bank_faces(mesh: Mesh, bank_tri_count: int) -> Array[PackedVector3Array]:
	var faces: Array[PackedVector3Array] = []
	if mesh == null or mesh.get_surface_count() < 1:
		return faces
	var arr: Array = mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var max_tris: int = mini(bank_tri_count, vs.size() / 3)
	for k in range(max_tris):
		var i := k * 3
		faces.append(PackedVector3Array([vs[i], vs[i + 1], vs[i + 2]]))
	return faces


func _bank_height(faces: Array[PackedVector3Array], p: Vector2) -> float:
	for f: PackedVector3Array in faces:
		var a := Vector2(f[0].x, f[0].z)
		var b := Vector2(f[1].x, f[1].z) - a
		var c := Vector2(f[2].x, f[2].z) - a
		var den := b.cross(c)
		if absf(den) < 1e-6:
			continue
		var q := p - a
		var u := q.cross(c) / den
		var v := b.cross(q) / den
		if u >= -1e-5 and v >= -1e-5 and u + v <= 1.00001:
			return f[0].y + (f[1].y - f[0].y) * u + (f[2].y - f[0].y) * v
	return -INF


func _sample_rooted_base(faces: Array[PackedVector3Array], px: float, pz: float, root_r: float, bury: float) -> Dictionary:
	var cy: float = _bank_height(faces, Vector2(px, pz))
	if not is_finite(cy):
		return {"ok": false}
	var min_y: float = cy
	var max_y: float = cy
	for mult: float in [0.55, 1.0]:
		var r_probe: float = root_r * mult
		for k in range(8):
			var ang := TAU * float(k) / 8.0
			var sy: float = _bank_height(faces, Vector2(px + cos(ang) * r_probe, pz + sin(ang) * r_probe))
			if not is_finite(sy):
				return {"ok": false}
			min_y = minf(min_y, sy)
			max_y = maxf(max_y, sy)
	return {
		"ok": true,
		"base": Vector3(px, min_y - bury, pz),
		"center_y": cy,
		"min_y": min_y,
		"max_y": max_y,
	}


func _emit_tri_smooth(st: SurfaceTool, counter: Array, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color, outward_hint: Vector3, box_ref: Array) -> void:
	var fn: Vector3 = (c - a).cross(b - a)
	if fn.length_squared() < 1e-10:
		return
	var verts: Array[Vector3] = [a, b, c]
	var norms: Array[Vector3] = [na, nb, nc]
	var cols: Array[Color] = [ca, cb, cc]
	if fn.dot(outward_hint) < 0.0:
		verts = [a, c, b]
		norms = [na, nc, nb]
		cols = [ca, cc, cb]
	for i in range(3):
		var v: Vector3 = verts[i]
		var n: Vector3 = norms[i].normalized()
		var uv := Vector2((v.x + v.z) * 0.28, v.y * 0.34)
		st.set_uv(uv)
		st.set_normal(n)
		st.set_color(cols[i])
		st.add_vertex(v)
		if box_ref[0]:
			box_ref[1] = (box_ref[1] as AABB).expand(v)
		else:
			box_ref[1] = AABB(v, Vector3.ZERO)
			box_ref[0] = true
	counter[0] = int(counter[0]) + 1


func _emit_tube(st: SurfaceTool, counter: Array, p0: Vector3, p1: Vector3, r0: float, r1: float, sides: int, phase: float, col0: Color, col1: Color, box_ref: Array) -> void:
	var axis := (p1 - p0).normalized()
	var ref_v := Vector3.RIGHT if absf(axis.dot(Vector3.FORWARD)) > 0.92 else Vector3.FORWARD
	var u_dir := axis.cross(ref_v).normalized()
	var v_dir := axis.cross(u_dir).normalized()
	var mid_c := (p0 + p1) * 0.5
	for k in range(sides):
		var a0 := phase + TAU * float(k) / float(sides)
		var a1 := phase + TAU * float(k + 1) / float(sides)
		var d0 := u_dir * cos(a0) + v_dir * sin(a0)
		var d1 := u_dir * cos(a1) + v_dir * sin(a1)
		var b0 := p0 + d0 * r0
		var b1 := p0 + d1 * r0
		var t1 := p1 + d1 * r1
		var t0 := p1 + d0 * r1
		var s0 := 0.88 + 0.12 * cos(a0 - 0.8)
		var s1 := 0.88 + 0.12 * cos(a1 - 0.8)
		var c0 := Color(col0.r * s0, col0.g * s0, col0.b * s0)
		var c0b := Color(col0.r * s1, col0.g * s1, col0.b * s1)
		var c1 := Color(col1.r * s0, col1.g * s0, col1.b * s0)
		var c1b := Color(col1.r * s1, col1.g * s1, col1.b * s1)
		var out_h := ((b0 + b1 + t1 + t0) * 0.25 - mid_c).normalized()
		_emit_tri_smooth(st, counter, b0, b1, t1, d0, d1, d1, c0, c0b, c1b, out_h, box_ref)
		_emit_tri_smooth(st, counter, b0, t1, t0, d0, d1, d0, c0, c1b, c1, out_h, box_ref)


func _foliage_normal(v: Vector3, center: Vector3, rx: float, ry: float, rz: float) -> Vector3:
	var rel := Vector3((v.x - center.x) / maxf(rx, 0.05), (v.y - center.y) / maxf(ry, 0.05), (v.z - center.z) / maxf(rz, 0.05))
	if rel.length_squared() < 1e-6:
		return Vector3.UP
	return rel.normalized().lerp(Vector3.UP, 0.26).normalized()


func _emit_rounded_lobe(st: SurfaceTool, counter: Array, center: Vector3, rx: float, ry: float, rz: float, sides: int, phase: float, col_low: Color, col_mid: Color, col_top: Color, two_band: bool, open_bottom: bool, box_ref: Array, skirt_floor_y: float = INF) -> void:
	## Softly shaded organic foliage canopy dome with smooth radial normals (zero crystal facets).
	var sun_dir := Vector3(0.55, 0.45, -0.70).normalized()
	if two_band:
		var r_lo := PackedVector3Array()
		var r_hi := PackedVector3Array()
		for k in range(sides):
			var ang := phase + TAU * float(k) / float(sides)
			var w_lo := 1.0 + 0.14 * sin(phase * 1.7 + float(k) * 2.3)
			var w_hi := 0.72 + 0.10 * cos(phase * 1.3 + float(k) * 2.1)
			var dy_lo := 0.0 if open_bottom else ry * 0.10 * sin(phase + float(k) * 1.9)
			var y_lo: float = (skirt_floor_y - center.y) if (open_bottom and is_finite(skirt_floor_y)) else (-ry * (0.68 if open_bottom else 0.20) + dy_lo)
			var dy_hi := ry * 0.08 * cos(phase + float(k) * 2.5)
			r_lo.append(center + Vector3(cos(ang) * rx * w_lo, y_lo, sin(ang) * rz * w_lo))
			r_hi.append(center + Vector3(cos(ang + 0.22) * rx * w_hi, ry * (0.36 if open_bottom else 0.46) + dy_hi, sin(ang + 0.22) * rz * w_hi))
		var bot := center + Vector3(0.0, -ry * 0.62, 0.0)
		var top := center + Vector3(cos(phase) * rx * 0.10, ry * 0.80, sin(phase) * rz * 0.10)
		var n_bot := Vector3.DOWN
		var n_top := Vector3.UP
		for k in range(sides):
			var j := (k + 1) % sides
			var lo_k := r_lo[k]; var lo_j := r_lo[j]
			var hi_k := r_hi[k]; var hi_j := r_hi[j]
			var n_lk := _foliage_normal(lo_k, center, rx, ry, rz)
			var n_lj := _foliage_normal(lo_j, center, rx, ry, rz)
			var n_hk := _foliage_normal(hi_k, center, rx, ry, rz)
			var n_hj := _foliage_normal(hi_j, center, rx, ry, rz)
			var c_lk := col_low.lerp(col_mid, 0.55 + 0.25 * clampf(n_lk.dot(sun_dir), 0.0, 1.0))
			var c_lj := col_low.lerp(col_mid, 0.55 + 0.25 * clampf(n_lj.dot(sun_dir), 0.0, 1.0))
			var c_hk := col_mid.lerp(col_top, 0.45 + 0.45 * clampf(n_hk.dot(sun_dir), 0.0, 1.0))
			var c_hj := col_mid.lerp(col_top, 0.45 + 0.45 * clampf(n_hj.dot(sun_dir), 0.0, 1.0))
			if not open_bottom:
				_emit_tri_smooth(st, counter, bot, lo_j, lo_k, n_bot, n_lj, n_lk, col_low.darkened(0.14), c_lj.darkened(0.10), c_lk.darkened(0.10), ((bot + lo_j + lo_k) / 3.0 - center).normalized(), box_ref)
			_emit_tri_smooth(st, counter, lo_k, lo_j, hi_j, n_lk, n_lj, n_hj, c_lk, c_lj, c_hj, ((lo_k + lo_j + hi_j) / 3.0 - center).normalized(), box_ref)
			_emit_tri_smooth(st, counter, lo_k, hi_j, hi_k, n_lk, n_hj, n_hk, c_lk, c_hj, c_hk, ((lo_k + hi_j + hi_k) / 3.0 - center).normalized(), box_ref)
			_emit_tri_smooth(st, counter, hi_k, hi_j, top, n_hk, n_hj, n_top, c_hk, c_hj, col_top, ((hi_k + hi_j + top) / 3.0 - center).normalized(), box_ref)
	else:
		var ring := PackedVector3Array()
		for k in range(sides):
			var ang := phase + TAU * float(k) / float(sides)
			var wobble := 1.0 + 0.14 * sin(phase * 1.7 + float(k) * 2.3)
			var dy: float = (skirt_floor_y - center.y) if (open_bottom and is_finite(skirt_floor_y)) else ((-ry * 0.62) if open_bottom else (ry * 0.12 * cos(phase * 1.3 + float(k) * 1.9)))
			ring.append(center + Vector3(cos(ang) * rx * wobble, dy, sin(ang) * rz * wobble))
		var bot := center + Vector3(0.0, -ry * 0.58, 0.0)
		var top := center + Vector3(cos(phase) * rx * 0.08, ry * 0.78, sin(phase) * rz * 0.08)
		for k in range(sides):
			var j := (k + 1) % sides
			var p_k := ring[k]; var p_j := ring[j]
			var n_k := _foliage_normal(p_k, center, rx, ry, rz)
			var n_j := _foliage_normal(p_j, center, rx, ry, rz)
			var c_k := col_mid.lerp(col_top, 0.35 * clampf(n_k.dot(sun_dir), 0.0, 1.0))
			var c_j := col_mid.lerp(col_top, 0.35 * clampf(n_j.dot(sun_dir), 0.0, 1.0))
			if not open_bottom:
				_emit_tri_smooth(st, counter, bot, p_j, p_k, Vector3.DOWN, n_j, n_k, col_low, c_j.darkened(0.10), c_k.darkened(0.10), ((bot + p_j + p_k) / 3.0 - center).normalized(), box_ref)
			_emit_tri_smooth(st, counter, p_k, p_j, top, n_k, n_j, Vector3.UP, c_k, c_j, col_top, ((p_k + p_j + top) / 3.0 - center).normalized(), box_ref)


func _emit_bough_tier(st: SurfaceTool, counter: Array, apex: Vector3, skirt_y: float, rad: float, sides: int, phase: float, col_under: Color, col_edge: Color, col_top: Color, box_ref: Array) -> void:
	## Sculpted drooping conifer bough tier with dramatic radial scalloping and soft branch normals.
	var sun_dir := Vector3(0.50, 0.35, -0.75).normalized()
	var ring := PackedVector3Array()
	for k in range(sides):
		var ang := phase + TAU * float(k) / float(sides)
		var irreg := 1.0 + 0.26 * sin(phase * 2.1 + float(k) * 2.8) + 0.09 * cos(float(k) * 4.1)
		var droop := -0.13 * rad * (0.5 + 0.5 * cos(phase + float(k) * 2.2))
		ring.append(Vector3(apex.x + cos(ang) * rad * irreg, skirt_y + droop, apex.z + sin(ang) * rad * irreg))
	var under := Vector3(apex.x, skirt_y + (apex.y - skirt_y) * 0.28, apex.z)
	var mid_c := Vector3(apex.x, (apex.y + skirt_y) * 0.48, apex.z)
	var ry := maxf(0.35, apex.y - skirt_y)
	for k in range(sides):
		var j := (k + 1) % sides
		var p_k := ring[k]; var p_j := ring[j]
		var n_k := _foliage_normal(p_k, mid_c, rad, ry, rad)
		var n_j := _foliage_normal(p_j, mid_c, rad, ry, rad)
		var c_k := col_edge.lerp(col_top, 0.42 * clampf(n_k.dot(sun_dir), 0.0, 1.0))
		var c_j := col_edge.lerp(col_top, 0.42 * clampf(n_j.dot(sun_dir), 0.0, 1.0))
		_emit_tri_smooth(st, counter, p_k, p_j, apex, n_k, n_j, Vector3.UP, c_k, c_j, col_top, ((p_k + p_j + apex) / 3.0 - under).normalized(), box_ref)
		_emit_tri_smooth(st, counter, under, p_j, p_k, Vector3.DOWN, Vector3.DOWN.lerp(n_j, 0.35), Vector3.DOWN.lerp(n_k, 0.35), col_under, col_under.lerp(c_j, 0.30), col_under.lerp(c_k, 0.30), Vector3.DOWN, box_ref)


func _emit_plant(st: SurfaceTool, counter: Array, kind: String, base: Vector3, center_y: float, rad: float, h: float, sid: int, cvar: int, near_lod: bool) -> AABB:
	var phase: float = float(sid) * 2.399963
	var box_ref: Array = [false, AABB(base, Vector3.ZERO)]

	if kind == "broadleaf":
		# Rounded multi-lobe broadleaf oak / álamo de Aurora
		var palettes := [
			[Color("#1d3325"), Color("#365b3a"), Color("#5a8149")],
			[Color("#213622"), Color("#416438"), Color("#698a4a")],
			[Color("#1c352c"), Color("#305741"), Color("#4e7a51")],
		]
		var pal: Array = palettes[cvar % palettes.size()]
		var bark_low := Color("#35281e")
		var bark_hi := Color("#5d4836")
		var lean := Vector3(cos(phase), 0.0, sin(phase)) * rad * 0.14
		var fork_pt := base + lean + Vector3.UP * (h * 0.42)
		var trunk_top := fork_pt + lean * 0.25 + Vector3.UP * (h * 0.24)
		var tr := rad * 0.155
		# Main trunk extends cleanly into upper crown so both near and far LODs have zero gaps
		_emit_tube(st, counter, base, trunk_top, tr * 1.18, tr * 0.48, 4, phase, bark_low, bark_hi, box_ref)

		var limb1_dir := Vector3(cos(phase + 0.55), 0.0, sin(phase + 0.55))
		var limb2_dir := Vector3(cos(phase + 2.75), 0.0, sin(phase + 2.75))
		var limb1_tip := fork_pt + limb1_dir * (rad * 0.54) + Vector3.UP * (h * 0.23)
		var limb2_tip := fork_pt + limb2_dir * (rad * 0.48) + Vector3.UP * (h * 0.19)
		var crown_top := fork_pt + lean * 0.35 + Vector3.UP * (h * 0.33)
		if near_lod:
			_emit_tube(st, counter, fork_pt - Vector3.UP * 0.14, limb1_tip, tr * 0.58, tr * 0.28, 4, phase + 0.4, bark_hi, bark_hi.lightened(0.08), box_ref)
			_emit_tube(st, counter, fork_pt - Vector3.UP * 0.14, limb2_tip, tr * 0.54, tr * 0.26, 4, phase + 2.1, bark_hi, bark_hi.lightened(0.08), box_ref)
			# 3 rounded 2-band foliage pillows with soft radial normals (5*4 + 5*4 + 4*4 = 56 tris)
			_emit_rounded_lobe(st, counter, crown_top, rad * 0.92, h * 0.28, rad * 0.86, 5, phase, pal[0], pal[1], pal[2], true, false, box_ref)
			_emit_rounded_lobe(st, counter, limb1_tip + Vector3.UP * (h * 0.06), rad * 0.78, h * 0.23, rad * 0.70, 5, phase + 1.3, pal[0], pal[1].lightened(0.04), pal[2].lightened(0.05), true, false, box_ref)
			_emit_rounded_lobe(st, counter, limb2_tip + Vector3.UP * (h * 0.05), rad * 0.70, h * 0.21, rad * 0.66, 4, phase + 2.8, pal[0], pal[1].darkened(0.04), pal[2].darkened(0.03), true, false, box_ref)
		else:
			var far_side := fork_pt + limb1_dir * (rad * 0.38) + Vector3.UP * (h * 0.25)
			_emit_rounded_lobe(st, counter, crown_top, rad * 0.98, h * 0.30, rad * 0.92, 5, phase, pal[0], pal[1], pal[2], false, false, box_ref)
			_emit_rounded_lobe(st, counter, far_side, rad * 0.78, h * 0.24, rad * 0.72, 5, phase + 1.3, pal[0], pal[1], pal[2], false, false, box_ref)

	elif kind == "conifer":
		# Layered highland blue-spruce / cypress with staggered scalloped boughs & feathered crown
		var palettes := [
			[Color("#162c27"), Color("#26493d"), Color("#3f6c55")],
			[Color("#182f25"), Color("#2c513a"), Color("#49744e")],
			[Color("#192d2c"), Color("#2b4f49"), Color("#437061")],
		]
		var pal: Array = palettes[cvar % palettes.size()]
		var bark_low := Color("#30241b")
		var bark_hi := Color("#4c3a2b")
		var lean := Vector3(cos(phase), 0.0, sin(phase)) * rad * 0.09
		var tr := rad * 0.14
		var top_trunk := base + lean + Vector3.UP * (h * 0.78)
		_emit_tube(st, counter, base, top_trunk, tr * 1.15, tr * 0.34, 4, phase, bark_low, bark_hi, box_ref)

		if near_lod:
			# 3 irregular scalloped bough skirts + 1 feathered crown spire (10+10+10+10 = 40 tris foliage)
			var t0_apex := base + lean * 0.55 + Vector3.UP * (h * 0.52)
			var t1_apex := base + lean * 0.80 + Vector3(cos(phase + 1.4), 0.0, sin(phase + 1.4)) * rad * 0.10 + Vector3.UP * (h * 0.72)
			var t2_apex := base + lean * 1.00 + Vector3(cos(phase + 2.8), 0.0, sin(phase + 2.8)) * rad * 0.08 + Vector3.UP * (h * 0.88)
			var spire_c := base + lean * 1.12 + Vector3.UP * (h * 0.86)
			_emit_bough_tier(st, counter, t0_apex, base.y + h * 0.24, rad * 1.08, 5, phase, pal[0], pal[1], pal[2].darkened(0.05), box_ref)
			_emit_bough_tier(st, counter, t1_apex, base.y + h * 0.44, rad * 0.86, 5, phase + 1.05, pal[0], pal[1].lightened(0.03), pal[2], box_ref)
			_emit_bough_tier(st, counter, t2_apex, base.y + h * 0.64, rad * 0.62, 5, phase + 2.25, pal[0], pal[1].lightened(0.06), pal[2].lightened(0.06), box_ref)
			_emit_rounded_lobe(st, counter, spire_c, rad * 0.34, h * 0.18, rad * 0.32, 5, phase + 3.1, pal[0], pal[1].lightened(0.08), pal[2].lightened(0.11), false, false, box_ref)
		else:
			var t0_apex := base + lean * 0.72 + Vector3.UP * (h * 0.62)
			var t1_apex := base + lean * 1.05 + Vector3.UP * (h * 0.98)
			_emit_bough_tier(st, counter, t0_apex, base.y + h * 0.25, rad * 1.06, 5, phase, pal[0], pal[1], pal[2], box_ref)
			_emit_bough_tier(st, counter, t1_apex, base.y + h * 0.55, rad * 0.68, 5, phase + 1.2, pal[0], pal[1].lightened(0.04), pal[2].lightened(0.07), box_ref)

	elif kind == "twin":
		# Twin-stem valley birch/willow: warm pale-ash split trunks + lush sunlit olive-gold rounded clusters
		var palettes := [
			[Color("#2b4425"), Color("#50733b"), Color("#7f9a4f")],
			[Color("#274229"), Color("#476d41"), Color("#72924e")],
		]
		var pal: Array = palettes[cvar % palettes.size()]
		var bark_low := Color("#4f4337")
		var bark_hi := Color("#786a59")
		var dir_a := Vector3(cos(phase + 0.2), 0.0, sin(phase + 0.2))
		var dir_b := -dir_a.rotated(Vector3.UP, 0.35)
		var tip_a := base + dir_a * (rad * 0.44) + Vector3.UP * (h * 0.66)
		var tip_b := base + dir_b * (rad * 0.40) + Vector3.UP * (h * 0.56)
		var tr := rad * 0.115
		_emit_tube(st, counter, base, tip_a, tr * 1.15, tr * 0.46, 4, phase, bark_low, bark_hi, box_ref)
		_emit_tube(st, counter, base + Vector3.UP * 0.04, tip_b, tr * 0.98, tr * 0.42, 4, phase + 1.7, bark_low, bark_hi, box_ref)
		if near_lod:
			var side_c := Vector3(cos(phase + 1.85), 0.0, sin(phase + 1.85))
			var tip_c := tip_a.lerp(tip_b, 0.38) + side_c * (rad * 0.30) + Vector3.UP * (h * 0.15)
			_emit_rounded_lobe(st, counter, tip_a + Vector3.UP * (h * 0.09), rad * 0.86, h * 0.24, rad * 0.78, 5, phase + 0.4, pal[0], pal[1], pal[2], true, false, box_ref)
			_emit_rounded_lobe(st, counter, tip_b + Vector3.UP * (h * 0.08), rad * 0.76, h * 0.21, rad * 0.72, 5, phase + 2.0, pal[0], pal[1].darkened(0.03), pal[2].darkened(0.02), true, false, box_ref)
			_emit_rounded_lobe(st, counter, tip_c, rad * 0.68, h * 0.19, rad * 0.64, 4, phase + 3.4, pal[0], pal[1].lightened(0.05), pal[2].lightened(0.06), true, false, box_ref)
		else:
			_emit_rounded_lobe(st, counter, tip_a + Vector3.UP * (h * 0.09), rad * 0.90, h * 0.25, rad * 0.82, 5, phase + 0.4, pal[0], pal[1], pal[2], false, false, box_ref)
			_emit_rounded_lobe(st, counter, tip_b + Vector3.UP * (h * 0.08), rad * 0.78, h * 0.22, rad * 0.74, 5, phase + 2.0, pal[0], pal[1], pal[2], false, false, box_ref)

	else:
		# Hillside understory shrub cluster: rounded 2-band open-bottom domes rising above center_y
		# while their lower skirt drops to base.y (below min_y across the full sloped footprint).
		var palettes := [
			[Color("#1e3422"), Color("#375a34"), Color("#587b43")],
			[Color("#223823"), Color("#436436"), Color("#6d8746")],
			[Color("#1a3228"), Color("#2f533c"), Color("#4d754d")],
		]
		var pal: Array = palettes[cvar % palettes.size()]
		var c1 := Vector3(base.x, center_y + h * 0.14, base.z)
		_emit_rounded_lobe(st, counter, c1, rad * 0.94, h * 0.72, rad * 0.86, 5, phase, pal[0], pal[1], pal[2], true, true, box_ref, base.y)
		if near_lod:
			var off := Vector3(cos(phase + 1.1), 0.0, sin(phase + 1.1)) * (rad * 0.48)
			var c2 := Vector3(base.x + off.x, center_y + h * 0.06, base.z + off.z)
			_emit_rounded_lobe(st, counter, c2, rad * 0.70, h * 0.62, rad * 0.66, 4, phase + 2.2, pal[0], pal[1].lightened(0.05), pal[2].lightened(0.06), true, true, box_ref, base.y)

	return box_ref[1] as AABB
