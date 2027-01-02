extends Node3D
## AG-061-TRÁNSITO R3: exterior modular transit-hub furniture for Estación de Viajeros.
## Zero-penetration redesign verified against real 30/60 Hz touch-jump capsule apexes
## (observed max capsule top: 3.2236 m SW, 3.2927 m ramp/door, 2.8607 m SE, 3.2168 m N,
## west barrier outer capsule x=-23.941 m). Every solid visual module keeps >= 0.10 m real
## positive clearance (elevated cornice/frieze >= 3.42 m, canopy >= 3.44 m, roof >= 3.78 m,
## west perimeter x <= -24.08 m), reuses 3 authorized scene materials (0 new mats/tex/lights/
## shadows/colliders/alpha), and drops to 0 extra tris/surfaces in Ahorro (0).

const MAX_NEAR_TRIANGLES := 1200
const MAX_FAR_TRIANGLES := 600
const MAX_OPAQUE_SURFACES := 3
const MIN_HYSTERESIS_M := 4.0
const HIGH_CORNICE_MIN_Y := 3.42
const CANOPY_MIN_Y := 3.44
const ROOF_TOP_Y := 3.78
const WEST_OFFBOUNDS_MAX_X := -24.08

# Quality profiles: 0=Ahorro (0 extra tris), 1=Equilibrado (22/26 m), 2=Alto (38/43 m)
const NEAR_ENTER := {1: 22.0, 2: 38.0}
const NEAR_EXIT := {1: 26.0, 2: 43.0}

# Mineral, metal, and patina palette aligned with AuroraTravelHall & AuroraStreetLamps
const STONE_MAIN := Color("#c6c1ab")
const STONE_PLINTH := Color("#aba690")
const STONE_LIGHT := Color("#d7d2be")
const SIGN_CREAM := Color("#e4dec9")
const METAL_DARK := Color("#394d51")
const METAL_FRAME := Color("#4f6468")
const METAL_BRONZE := Color("#ba9062")
const METAL_COPPER := Color("#c59a69")
const PATINA_MAIN := Color("#417b79")
const PATINA_LIGHT := Color("#5a9794")
const PATINA_DEEP := Color("#2f5f5e")

var mounted := false
var current_mode := -1
var near_active := false
var near_triangles := 0
var far_triangles := 0
var surface_count := 0
var active_triangles := 0
var active_surfaces := 0
var lod_switches := 0
var bounds := AABB()

var mesh_node: MeshInstance3D
var near_mesh: ArrayMesh
var far_mesh: ArrayMesh
var mineral_material: Material
var metal_material: Material
var patina_material: Material
var module_records: Array[Dictionary] = []

var _west_bank_faces: Array[PackedVector3Array] = []


func setup(hall: Node3D, horizon_node: Node3D, street_lamps: Node3D) -> bool:
	if mounted or not is_instance_valid(hall) or not hall.enabled:
		return false
	if not is_instance_valid(horizon_node) or not is_instance_valid(street_lamps):
		return false

	# Reuse exact authorized materials from existing scene nodes (0 new materials/textures)
	var hall_stone := hall.get_node_or_null("MineralFoundation") as MeshInstance3D
	var hall_trim := hall.get_node_or_null("BronzeAndAzureHall") as MeshInstance3D
	var lamp_metal := street_lamps.get_node_or_null("StreetLampMetal") as MeshInstance3D
	if hall_stone == null or hall_trim == null or lamp_metal == null:
		return false
	if hall_stone.mesh == null or hall_trim.mesh == null or lamp_metal.mesh == null:
		return false
	mineral_material = hall_stone.mesh.surface_get_material(0)
	patina_material = hall_trim.mesh.surface_get_material(0)
	metal_material = lamp_metal.mesh.surface_get_material(0)
	if mineral_material == null or patina_material == null or metal_material == null:
		return false

	# Extract real visual hillside bank triangles outside the west perimeter wall (HorizonSector0)
	var sector0 := horizon_node.get_node_or_null("HorizonSector0") as MeshInstance3D
	if sector0 == null or sector0.mesh == null:
		return false
	_west_bank_faces = _extract_bank_faces(sector0, 200)
	if _west_bank_faces.is_empty():
		return false

	name = "AuroraTransitFurniture"
	module_records.clear()

	var near_res: Dictionary = _build_lod_mesh(true)
	var far_res: Dictionary = _build_lod_mesh(false)
	if not bool(near_res.ok) or not bool(far_res.ok):
		return false

	near_mesh = near_res.mesh
	far_mesh = far_res.mesh
	near_triangles = int(near_res.triangles)
	far_triangles = int(far_res.triangles)
	surface_count = near_mesh.get_surface_count()
	bounds = near_res.bounds

	if near_triangles > MAX_NEAR_TRIANGLES or far_triangles > MAX_FAR_TRIANGLES:
		return false
	if surface_count != MAX_OPAQUE_SURFACES or far_mesh.get_surface_count() != MAX_OPAQUE_SURFACES:
		return false

	mesh_node = MeshInstance3D.new()
	mesh_node.name = "TransitHubFurnitureMesh"
	mesh_node.mesh = far_mesh
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_node)

	mounted = true
	update_lod(Vector3(3.8, 0.2, 25.0), Vector3(3.8, 2.0, 29.0), 1)
	return true


func update_lod(player_pos: Vector3, camera_pos: Vector3, quality_mode: int) -> void:
	if not mounted or not is_instance_valid(mesh_node):
		return
	var mode: int = clampi(quality_mode, 0, 2)
	var mode_changed: bool = (mode != current_mode)
	current_mode = mode
	if mode == 0:
		# Ahorro: strictly zero extra triangles/surfaces above V74 baseline
		mesh_node.visible = false
		active_triangles = 0
		active_surfaces = 0
		return
	mesh_node.visible = true
	var dist: float = minf(_aabb_dist_xz(bounds, player_pos), _aabb_dist_xz(bounds, camera_pos))
	var want_near: bool = near_active
	if mode_changed:
		want_near = (dist <= float(NEAR_ENTER[mode]))
	elif near_active and dist >= float(NEAR_EXIT[mode]):
		want_near = false
	elif not near_active and dist <= float(NEAR_ENTER[mode]):
		want_near = true
	if want_near != near_active or mesh_node.mesh != (near_mesh if want_near else far_mesh):
		near_active = want_near
		mesh_node.mesh = near_mesh if want_near else far_mesh
		if not mode_changed:
			lod_switches += 1
	active_triangles = near_triangles if near_active else far_triangles
	active_surfaces = surface_count


func get_budget_report() -> Dictionary:
	return {
		"mounted": mounted,
		"mode": current_mode,
		"near_active": near_active,
		"modules": module_records.size(),
		"near_triangles": near_triangles,
		"far_triangles": far_triangles,
		"surfaces": surface_count,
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


func _extract_bank_faces(sector_node: MeshInstance3D, bank_tri_count: int) -> Array[PackedVector3Array]:
	var faces: Array[PackedVector3Array] = []
	var arr: Array = sector_node.mesh.surface_get_arrays(0)
	if arr.is_empty():
		return faces
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var xf: Transform3D = sector_node.global_transform
	var max_tris: int = mini(bank_tri_count, vs.size() / 3)
	for k in range(max_tris):
		var i := k * 3
		faces.append(PackedVector3Array([xf * vs[i], xf * vs[i + 1], xf * vs[i + 2]]))
	return faces


func _sample_mesh_height(faces: Array[PackedVector3Array], px: float, pz: float) -> float:
	var best: float = -INF
	var p := Vector2(px, pz)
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
		if u >= -1e-4 and v >= -1e-4 and u + v <= 1.0001:
			best = maxf(best, f[0].y + (f[1].y - f[0].y) * u + (f[2].y - f[0].y) * v)
	return best


func _sample_bank_rect(x0: float, x1: float, z0: float, z1: float) -> Dictionary:
	var min_y: float = INF
	var max_y: float = -INF
	var probes: int = 0
	for ix in range(3):
		for iz in range(3):
			var px: float = lerpf(x0, x1, float(ix) * 0.5)
			var pz: float = lerpf(z0, z1, float(iz) * 0.5)
			var y: float = _sample_mesh_height(_west_bank_faces, px, pz)
			if not is_finite(y):
				return {"ok": false}
			min_y = minf(min_y, y)
			max_y = maxf(max_y, y)
			probes += 1
	return {"ok": true, "min_y": min_y, "max_y": max_y, "probes": probes}


func _begin_st(mat: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	return st


func _emit_quad(st: SurfaceTool, tri_cnt: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3, col: Color, box_ref: Array) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	if n.dot(hint) < 0.0:
		n = -n
	var pts: Array = [a, c, b, a, d, c] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c, a, c, d]
	var shade: Color = col.lightened(0.06) if n.y > 0.5 else (col.darkened(0.14) if n.y < -0.5 else col)
	var an: Vector3 = n.abs()
	for p: Vector3 in pts:
		st.set_normal(n)
		st.set_uv((Vector2(p.x, p.z) if an.y > 0.5 else (Vector2(p.z, p.y) if an.x > 0.5 else Vector2(p.x, p.y))) / 1.45)
		st.set_color(shade)
		st.add_vertex(p)
		if box_ref[0]:
			box_ref[1] = (box_ref[1] as AABB).expand(p)
		else:
			box_ref[0] = true
			box_ref[1] = AABB(p, Vector3.ZERO)
	tri_cnt[0] = int(tri_cnt[0]) + 2


func _emit_box(st: SurfaceTool, tri_cnt: Array, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color, box_ref: Array, skip_mask: int = 0) -> void:
	# skip_mask bits: 1=north(-z), 2=south(+z), 4=west(-x), 8=east(+x), 16=top(+y), 32=bottom(-y)
	var a := Vector3(x0, y0, z0)
	var b := Vector3(x1, y0, z0)
	var c := Vector3(x1, y1, z0)
	var d := Vector3(x0, y1, z0)
	var e := Vector3(x0, y0, z1)
	var f := Vector3(x1, y0, z1)
	var g := Vector3(x1, y1, z1)
	var h := Vector3(x0, y1, z1)
	if (skip_mask & 1) == 0:
		_emit_quad(st, tri_cnt, a, b, c, d, Vector3.FORWARD, col, box_ref)
	if (skip_mask & 2) == 0:
		_emit_quad(st, tri_cnt, e, f, g, h, Vector3.BACK, col, box_ref)
	if (skip_mask & 4) == 0:
		_emit_quad(st, tri_cnt, a, e, h, d, Vector3.LEFT, col, box_ref)
	if (skip_mask & 8) == 0:
		_emit_quad(st, tri_cnt, b, f, g, c, Vector3.RIGHT, col, box_ref)
	if (skip_mask & 16) == 0:
		_emit_quad(st, tri_cnt, d, c, g, h, Vector3.UP, col, box_ref)
	if (skip_mask & 32) == 0:
		_emit_quad(st, tri_cnt, a, b, f, e, Vector3.DOWN, col, box_ref)


func _emit_sloped_cap(st: SurfaceTool, tri_cnt: Array, x0: float, x1: float, z_back: float, z_front: float, y_back_b: float, y_back_t: float, y_front_b: float, y_front_t: float, col: Color, box_ref: Array) -> void:
	var b0 := Vector3(x0, y_back_b, z_back)
	var b1 := Vector3(x1, y_back_b, z_back)
	var bt1 := Vector3(x1, y_back_t, z_back)
	var bt0 := Vector3(x0, y_back_t, z_back)
	var f0 := Vector3(x0, y_front_b, z_front)
	var f1 := Vector3(x1, y_front_b, z_front)
	var ft1 := Vector3(x1, y_front_t, z_front)
	var ft0 := Vector3(x0, y_front_t, z_front)
	var front_hint: Vector3 = Vector3.BACK if z_front > z_back else Vector3.FORWARD
	_emit_quad(st, tri_cnt, bt0, bt1, ft1, ft0, Vector3.UP, col, box_ref)
	_emit_quad(st, tri_cnt, b0, b1, f1, f0, Vector3.DOWN, col, box_ref)
	_emit_quad(st, tri_cnt, f0, f1, ft1, ft0, front_hint, col, box_ref)
	_emit_quad(st, tri_cnt, b0, f0, ft0, bt0, Vector3.LEFT, col, box_ref)
	_emit_quad(st, tri_cnt, b1, f1, ft1, bt1, Vector3.RIGHT, col, box_ref)


func _build_lod_mesh(near_lod: bool) -> Dictionary:
	var st_min := _begin_st(mineral_material)
	var st_met := _begin_st(metal_material)
	var st_pat := _begin_st(patina_material)
	var cnt: Array = [0]
	var box_ref: Array = [false, AABB()]
	var records: Array[Dictionary] = []

	# =========================================================================
	# MODULE 1: West Perimeter Beacon, Relay Cabinet & Short Guard Rail
	# Strictly WEST of DistrictBoundaryWest collider face (x=-23.93) and player
	# capsule outer west surface (x=-23.941): placed at x in [-24.84, -24.08]
	# (>= 0.139 m horizontal clearance) and >= 0.23 m east of V74 WestHorizonGrove (-25.07).
	# Grounded on real HorizonSector0 hillside bank triangles via 3x3 probes.
	# =========================================================================
	var bank_m1: Dictionary = _sample_bank_rect(-24.80, -24.10, -0.60, 1.28)
	if not bool(bank_m1.ok):
		return {"ok": false}
	var m1_base: float = float(bank_m1.min_y) - 0.16
	var m1_top: float = float(bank_m1.max_y) + 0.18
	var m1_box: Array = [false, AABB()]
	# 1a: Stepped mineral bastion seated firmly into the west hillside bank
	_emit_box(st_min, cnt, -24.80, -24.10, m1_base, m1_top, -0.60, 1.28, STONE_PLINTH, m1_box, 32)
	_emit_box(st_met, cnt, -24.82, -24.08, m1_top - 0.05, m1_top + 0.02, -0.62, 1.30, METAL_BRONZE, m1_box, 32)
	# 1b: Exterior Transit Relay Cabinet on south half of bastion (z in [0.18, 1.04])
	var cab_b: float = m1_top + 0.02
	var cab_t: float = cab_b + 0.88
	_emit_box(st_met, cnt, -24.68, -24.16, cab_b, cab_t, 0.18, 1.04, METAL_DARK, m1_box, 32)
	_emit_sloped_cap(st_pat, cnt, -24.72, -24.12, 0.16, 1.06, cab_t + 0.06, cab_t + 0.12, cab_t - 0.01, cab_t + 0.05, PATINA_MAIN, m1_box)
	if near_lod:
		_emit_box(st_met, cnt, -24.16, -24.12, cab_b + 0.10, cab_t - 0.08, 0.28, 0.94, METAL_FRAME, m1_box, 4)
		_emit_box(st_met, cnt, -24.12, -24.09, cab_b + 0.36, cab_b + 0.56, 0.35, 0.43, METAL_BRONZE, m1_box, 4)
		_emit_box(st_pat, cnt, -24.12, -24.10, cab_t - 0.24, cab_t - 0.14, 0.46, 0.86, PATINA_LIGHT, m1_box, 4)
		for lv in range(2):
			var ly: float = cab_b + 0.14 + float(lv) * 0.08
			_emit_box(st_met, cnt, -24.12, -24.09, ly, ly + 0.035, 0.48, 0.86, METAL_DARK, m1_box, 4)
	# 1c: Tall Directional Wayfinding Beacon Mast on north half of bastion (z in [-0.46, -0.14])
	var mast_b: float = m1_top + 0.02
	var mast_t: float = mast_b + 2.02
	_emit_box(st_min, cnt, -24.64, -24.20, mast_b, mast_b + 0.30, -0.48, -0.12, STONE_LIGHT, m1_box, 32)
	_emit_box(st_met, cnt, -24.48, -24.32, mast_b + 0.30, mast_t, -0.36, -0.24, METAL_DARK, m1_box, 32)
	_emit_box(st_pat, cnt, -24.54, -24.12, mast_t - 0.54, mast_t - 0.12, -0.48, -0.10, PATINA_MAIN, m1_box)
	_emit_box(st_met, cnt, -24.56, -24.10, mast_t - 0.12, mast_t - 0.03, -0.50, -0.08, METAL_BRONZE, m1_box)
	if near_lod:
		_emit_box(st_min, cnt, -24.12, -24.09, mast_t - 0.46, mast_t - 0.20, -0.42, -0.16, SIGN_CREAM, m1_box, 4)
		_emit_box(st_met, cnt, -24.50, -24.30, mast_b + 1.15, mast_b + 1.24, -0.38, -0.22, METAL_COPPER, m1_box)
	# 1d: Short 3-post perimeter guard rail extending north along the west bank (z in [-4.45, -0.60])
	var rail_zs: Array[float] = [-1.45, -2.90, -4.35]
	var rail_tops: Array[float] = []
	for rz: float in rail_zs:
		var bs: float = _sample_mesh_height(_west_bank_faces, -24.32, rz)
		if not is_finite(bs):
			return {"ok": false}
		var foot_t: float = bs + 0.18
		var post_t: float = foot_t + 0.86
		rail_tops.append(post_t)
		_emit_box(st_min, cnt, -24.50, -24.14, bs - 0.16, foot_t, rz - 0.14, rz + 0.14, STONE_PLINTH, m1_box, 32)
		_emit_box(st_met, cnt, -24.38, -24.24, foot_t, post_t, rz - 0.06, rz + 0.06, METAL_DARK, m1_box, 32)
		if near_lod:
			_emit_box(st_met, cnt, -24.41, -24.21, post_t, post_t + 0.05, rz - 0.08, rz + 0.08, METAL_BRONZE, m1_box)
	var rail_hi: float = maxf(rail_tops[0], maxf(rail_tops[1], rail_tops[2])) - 0.06
	_emit_box(st_pat, cnt, -24.39, -24.23, rail_hi - 0.06, rail_hi, -4.42, -0.60, PATINA_MAIN, m1_box)
	if near_lod:
		_emit_box(st_met, cnt, -24.36, -24.26, rail_hi - 0.36, rail_hi - 0.31, -4.40, -0.62, METAL_BRONZE, m1_box)
	records.append({
		"name": "WestPerimeterBeaconAndRail",
		"support": "horizon_bank",
		"aabb": m1_box[1],
		"footprint": Rect2(-24.82, -4.45, 0.74, 5.75),
		"probes": int(bank_m1.probes),
		"ground_min": float(bank_m1.min_y),
		"ground_max": float(bank_m1.max_y),
	})
	box_ref = _merge_box_ref(box_ref, m1_box)

	# =========================================================================
	# MODULE 2: Front-West Architectural Cornice Wayfinding Unit
	# Strictly above real 30 Hz SW jump apex (3.2236 m -> min_y=3.42 m, margin +0.196 m)
	# and global worst-case ramp apex (3.2927 m -> margin +0.127 m).
	# Proud of the 40 mm teal panel (z=-0.46 -> -0.14) and >= 0.45 m west of TravelTitle.
	# =========================================================================
	var m2_box: Array = [false, AABB()]
	_emit_box(st_met, cnt, -23.16, -21.52, HIGH_CORNICE_MIN_Y, 3.76, -0.50, -0.22, METAL_DARK, m2_box, 1)
	_emit_sloped_cap(st_pat, cnt, -23.20, -21.48, -0.50, -0.14, 3.75, 3.86, 3.71, 3.79, PATINA_MAIN, m2_box)
	_emit_box(st_met, cnt, -23.18, -21.50, HIGH_CORNICE_MIN_Y, 3.47, -0.50, -0.18, METAL_BRONZE, m2_box, 1)
	if near_lod:
		_emit_box(st_min, cnt, -23.02, -21.66, 3.51, 3.69, -0.22, -0.17, SIGN_CREAM, m2_box, 1)
		_emit_box(st_pat, cnt, -22.96, -22.34, 3.55, 3.65, -0.17, -0.15, PATINA_LIGHT, m2_box, 1)
		_emit_box(st_met, cnt, -22.28, -21.74, 3.58, 3.63, -0.17, -0.15, METAL_BRONZE, m2_box, 1)
		for mx: float in [-23.10, -21.58]:
			_emit_box(st_met, cnt, mx - 0.04, mx + 0.04, 3.47, 3.75, -0.22, -0.16, METAL_FRAME, m2_box, 1)
	else:
		_emit_box(st_min, cnt, -23.00, -21.68, 3.51, 3.69, -0.22, -0.18, SIGN_CREAM, m2_box, 1)
	records.append({"name": "FrontWestCorniceWayfinding", "support": "hall_high_cornice", "aabb": m2_box[1], "footprint": Rect2(-23.20, -0.50, 1.72, 0.36)})
	box_ref = _merge_box_ref(box_ref, m2_box)

	# =========================================================================
	# MODULE 3: Entrance Canopy Cornice & Flanking Label-Safe Piers
	# Strictly above real 30 Hz doorway/ramp jump apex (3.2927 m -> min_y=3.44 m,
	# margin +0.147 m). Sleek sloped drip-visor keeps nose top at y=3.49 m (z=-0.14)
	# so upward sightline to "ESTACIÓN DE VIAJEROS" (y=3.576..3.784, z=-0.41) stays 100% clear.
	# =========================================================================
	var m3_box: Array = [false, AABB()]
	_emit_sloped_cap(st_met, cnt, -21.52, -18.98, -0.50, -0.14, 3.48, 3.54, CANOPY_MIN_Y, 3.49, METAL_DARK, m3_box)
	_emit_box(st_pat, cnt, -21.50, -19.00, CANOPY_MIN_Y, 3.48, -0.18, -0.13, PATINA_LIGHT, m3_box, 1)
	# Flanking bronze cornice piers strictly outside TravelTitle x in [-21.07, -19.43]
	_emit_box(st_met, cnt, -21.50, -21.24, CANOPY_MIN_Y, 3.78, -0.50, -0.22, METAL_BRONZE, m3_box, 1)
	_emit_box(st_met, cnt, -19.26, -19.00, CANOPY_MIN_Y, 3.78, -0.50, -0.22, METAL_BRONZE, m3_box, 1)
	if near_lod:
		for rib_x: float in [-20.85, -20.25, -19.65]:
			_emit_box(st_met, cnt, rib_x - 0.04, rib_x + 0.04, CANOPY_MIN_Y, 3.49, -0.48, -0.15, METAL_FRAME, m3_box, 1 | 16)
		_emit_box(st_pat, cnt, -21.46, -21.28, 3.56, 3.72, -0.22, -0.18, PATINA_MAIN, m3_box, 1)
		_emit_box(st_pat, cnt, -19.22, -19.04, 3.56, 3.72, -0.22, -0.18, PATINA_MAIN, m3_box, 1)
	records.append({"name": "EntranceCanopyCornice", "support": "hall_high_cornice", "aabb": m3_box[1], "footprint": Rect2(-21.52, -0.50, 2.54, 0.37)})
	box_ref = _merge_box_ref(box_ref, m3_box)

	# =========================================================================
	# MODULE 4: Front-East Cornice Telemetry & Shuttle-Link Console
	# Strictly above real 30 Hz SE jump apex (2.8607 m -> min_y=3.42 m, margin +0.559 m)
	# and global worst-case (3.2927 m -> margin +0.127 m), AND strictly west of x=-17.66
	# (>= 0.74 m west of Alba shuttle envelope -16.92, >= 0.41 m west of east corner -17.25).
	# =========================================================================
	var m4_box: Array = [false, AABB()]
	_emit_box(st_met, cnt, -18.92, -17.70, HIGH_CORNICE_MIN_Y, 3.76, -0.50, -0.22, METAL_DARK, m4_box, 1)
	_emit_sloped_cap(st_pat, cnt, -18.96, -17.66, -0.50, -0.14, 3.75, 3.86, 3.71, 3.79, PATINA_MAIN, m4_box)
	_emit_box(st_met, cnt, -18.94, -17.68, HIGH_CORNICE_MIN_Y, 3.47, -0.50, -0.18, METAL_BRONZE, m4_box, 1)
	_emit_box(st_met, cnt, -17.90, -17.78, 3.74, 3.84, -0.48, -0.34, METAL_COPPER, m4_box, 1)
	if near_lod:
		_emit_box(st_met, cnt, -18.84, -18.36, 3.51, 3.71, -0.22, -0.18, METAL_FRAME, m4_box, 1)
		_emit_box(st_met, cnt, -18.30, -17.78, 3.51, 3.71, -0.22, -0.18, METAL_FRAME, m4_box, 1)
		_emit_box(st_met, cnt, -18.37, -18.29, 3.55, 3.67, -0.18, -0.15, METAL_BRONZE, m4_box, 1)
		_emit_box(st_pat, cnt, -18.78, -18.42, 3.59, 3.68, -0.18, -0.16, PATINA_LIGHT, m4_box, 1)
		_emit_box(st_min, cnt, -18.24, -17.84, 3.58, 3.66, -0.18, -0.16, SIGN_CREAM, m4_box, 1)
	else:
		_emit_box(st_pat, cnt, -18.80, -17.82, 3.52, 3.69, -0.22, -0.18, PATINA_LIGHT, m4_box, 1)
	records.append({"name": "FrontEastCorniceTelemetry", "support": "hall_high_cornice", "aabb": m4_box[1], "footprint": Rect2(-18.96, -0.50, 1.30, 0.36)})
	box_ref = _merge_box_ref(box_ref, m4_box)

	# =========================================================================
	# MODULE 5: Roof Transit Gantry & Climate-Telemetry Crown
	# Seated flush on real solid AuroraTravelHall roof slab top (world_y=3.78..4.56 m,
	# margin >= +0.487 m above max jump apex). Set back z <= -1.28 so TravelTitle stays clear.
	# =========================================================================
	var m5_box: Array = [false, AABB()]
	# 5a: Front-West Architectural Transit Roof Gantry (x in [-22.76, -20.78], z in [-1.70, -1.28])
	_emit_box(st_min, cnt, -22.75, -22.35, ROOF_TOP_Y, 3.90, -1.68, -1.28, STONE_MAIN, m5_box, 32)
	_emit_box(st_min, cnt, -21.20, -20.80, ROOF_TOP_Y, 3.90, -1.68, -1.28, STONE_MAIN, m5_box, 32)
	_emit_box(st_met, cnt, -22.62, -22.46, 3.90, 4.42, -1.56, -1.38, METAL_DARK, m5_box, 32)
	_emit_box(st_met, cnt, -21.08, -20.92, 3.90, 4.42, -1.56, -1.38, METAL_DARK, m5_box, 32)
	_emit_box(st_pat, cnt, -22.68, -20.86, 4.14, 4.38, -1.54, -1.40, PATINA_MAIN, m5_box)
	_emit_box(st_met, cnt, -22.76, -20.78, 4.38, 4.47, -1.62, -1.32, METAL_BRONZE, m5_box)
	# 5b: Rear-North Roof Utility & Telemetry Unit (x in [-22.35, -19.85], z in [-5.88, -4.82])
	_emit_box(st_min, cnt, -22.35, -19.85, ROOF_TOP_Y, 3.90, -5.88, -4.82, STONE_PLINTH, m5_box, 32)
	_emit_box(st_met, cnt, -22.25, -19.95, 3.90, 4.30, -5.80, -4.90, METAL_DARK, m5_box, 32)
	_emit_sloped_cap(st_pat, cnt, -22.30, -19.90, -4.86, -5.84, 4.30, 4.40, 4.27, 4.34, PATINA_MAIN, m5_box)
	# 5c: Short Bronze-Ringed Roof Signal Mast (x=-18.55, z=-5.45)
	_emit_box(st_min, cnt, -18.78, -18.32, ROOF_TOP_Y, 3.90, -5.68, -5.22, STONE_LIGHT, m5_box, 32)
	_emit_box(st_met, cnt, -18.61, -18.49, 3.90, 4.54, -5.51, -5.39, METAL_DARK, m5_box, 32)
	if near_lod:
		_emit_box(st_min, cnt, -22.28, -21.26, 4.20, 4.32, -1.40, -1.35, SIGN_CREAM, m5_box, 1)
		for lv in range(2):
			var ly: float = 3.98 + float(lv) * 0.13
			_emit_box(st_met, cnt, -22.12, -20.08, ly, ly + 0.06, -5.84, -5.80, METAL_BRONZE if lv == 1 else METAL_FRAME, m5_box, 2)
		_emit_box(st_met, cnt, -19.95, -18.61, 4.04, 4.12, -5.50, -5.40, METAL_COPPER, m5_box)
		_emit_box(st_pat, cnt, -18.65, -18.45, 4.30, 4.48, -5.55, -5.35, PATINA_LIGHT, m5_box)
		_emit_box(st_met, cnt, -18.68, -18.42, 4.48, 4.56, -5.58, -5.32, METAL_BRONZE, m5_box)
	records.append({"name": "RoofTransitGantryAndCrown", "support": "hall_roof", "aabb": m5_box[1], "footprint": Rect2(-22.76, -5.88, 4.44, 4.60)})
	box_ref = _merge_box_ref(box_ref, m5_box)

	# =========================================================================
	# MODULE 6: North High Service Friso & Elevated Conduit (Facing Vivero del Alba)
	# Strictly above real 30 Hz north jump apex (3.2168 m -> min_y=3.42 m, margin +0.203 m),
	# z in [-6.80, -6.50] (>= 2.20 m south of T-07 & Vivero), x in [-22.55, -17.75]
	# (>= 0.83 m west of Alba shuttle).
	# =========================================================================
	var m6_box: Array = [false, AABB()]
	_emit_box(st_met, cnt, -22.50, -21.25, HIGH_CORNICE_MIN_Y, 3.76, -6.74, -6.50, METAL_DARK, m6_box, 2)
	_emit_sloped_cap(st_pat, cnt, -22.55, -21.20, -6.50, -6.78, 3.75, 3.84, 3.70, 3.77, PATINA_MAIN, m6_box)
	_emit_box(st_met, cnt, -21.25, -18.30, 3.55, 3.64, -6.64, -6.50, METAL_COPPER, m6_box, 2)
	_emit_box(st_pat, cnt, -18.68, -17.75, HIGH_CORNICE_MIN_Y, 3.75, -6.72, -6.50, PATINA_DEEP, m6_box, 2)
	if near_lod:
		_emit_box(st_met, cnt, -22.42, -21.33, 3.49, 3.71, -6.77, -6.74, METAL_FRAME, m6_box, 2)
		_emit_box(st_met, cnt, -21.52, -21.44, 3.54, 3.67, -6.80, -6.77, METAL_BRONZE, m6_box, 2)
		_emit_box(st_min, cnt, -18.58, -17.85, 3.52, 3.67, -6.75, -6.72, SIGN_CREAM, m6_box, 2)
		for bx: float in [-20.75, -19.85, -19.00]:
			_emit_box(st_met, cnt, bx - 0.045, bx + 0.045, 3.51, 3.68, -6.67, -6.50, METAL_BRONZE, m6_box, 2)
	records.append({"name": "NorthHighServiceFriso", "support": "hall_high_cornice", "aabb": m6_box[1], "footprint": Rect2(-22.55, -6.80, 4.80, 0.30)})
	box_ref = _merge_box_ref(box_ref, m6_box)

	# Commit all 3 opaque surfaces into one shared ArrayMesh (Mineral + Metal + Patina)
	st_min.generate_tangents()
	var combined: ArrayMesh = st_min.commit()
	if combined == null or combined.get_surface_count() != 1:
		return {"ok": false}
	st_met.commit(combined)
	st_pat.commit(combined)
	if combined.get_surface_count() != MAX_OPAQUE_SURFACES:
		return {"ok": false}

	if near_lod:
		module_records = records

	return {
		"ok": true,
		"mesh": combined,
		"triangles": int(cnt[0]),
		"bounds": box_ref[1] as AABB,
	}


func _merge_box_ref(acc: Array, item: Array) -> Array:
	if not bool(item[0]):
		return acc
	if not bool(acc[0]):
		return [true, item[1]]
	return [true, (acc[1] as AABB).merge(item[1] as AABB)]
