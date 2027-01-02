extends Node3D
## AG-061-TRÁNSITO R2: Zero-penetration modular exterior urban furniture and
## architectural transit infrastructure for Aurora's Estación de Viajeros.
##
## R2 Redesign guarantees (addressing PR #69 independent review):
## - ZERO penetrable solid volumes in playable space (0.000 m capsule penetration
##   while walking, sliding against walls/rails, boarding/exiting Alba shuttle, or jumping):
##     * West perimeter beacon, short rail & service plinth sit strictly west of the
##       physical DistrictBoundaryWest collider face (x <= -23.96 vs barrier x = -23.93),
##       grounded directly on real AuroraBoundaryLandscape/HorizonSector0 bank triangles.
##     * All wall-mounted transit signage, telemetry cabinets, entrance eyebrow canopy,
##       and north service friso sit strictly ABOVE max player jump apex (y >= 2.78 m on
##       wings/north wall; y >= 3.06 m over doorway) and proud of the 40 mm teal panel
##       (z = -0.46 -> -0.06..-0.18), plus roof gantry & utility crown on the solid roof
##       slab (y = 3.66..4.42 m), with zero occlusion of "ESTACIÓN DE VIAJEROS" (y = 3.68).
## - 100% clear of the V73 Alba shuttle lane (x in [-16.92, -15.78], z in [-8.32, 1.62]),
##   station western dismount (-17.55, 0.60), east wall (-17.25), doorway, ramp, T-07,
##   Maia, Oren, and Vivero del Alba (all vertices x <= -17.65).
## - Budget: <= 1,200 near tris, <= 600 far tris, 3 opaque surfaces reusing authorized
##   materials (MineralFoundation, StreetLampMetal, BronzeAndAzureHall); 0 new materials,
##   0 new textures, 0 Light3D, 0 shadow casters, 0 colliders, 0 alpha overdraw.
## - Profile & LOD hysteresis:
##     * Ahorro (0): hidden (0 extra triangles / 0 extra surfaces).
##     * Equilibrado (1): near <= 22.0 m, exit >= 26.0 m (4.0 m hysteresis).
##     * Alto (2): near <= 38.0 m, exit >= 43.0 m (5.0 m hysteresis).

const MAX_NEAR_TRIANGLES := 1200
const MAX_FAR_TRIANGLES := 600
const MAX_OPAQUE_SURFACES := 3

const NEAR_ENTER := [0.0, 22.0, 38.0]
const NEAR_EXIT := [0.0, 26.0, 43.0]

# Strict physical safety envelopes (derived from main.gd DistrictBoundaryWest & Explorer capsule)
const WEST_BARRIER_PLAYABLE_X := -23.93
const HIGH_SAFE_MIN_Y := 3.10
const SHUTTLE_SAFE_MAX_X := -17.65

# Original Aurora mineral, brushed steel, copper/bronze, and verdigris patina palette
const STONE_MAIN := Color("#c4c0b0")
const STONE_PLINTH := Color("#aba796")
const STONE_LIGHT := Color("#d7d3c2")
const METAL_DARK := Color("#2f4046")
const METAL_FRAME := Color("#465d63")
const METAL_BRONZE := Color("#c49660")
const METAL_COPPER := Color("#cc925a")
const PATINA_MAIN := Color("#3d7876")
const PATINA_LIGHT := Color("#619b96")
const PATINA_DEEP := Color("#274e52")
const SIGN_CREAM := Color("#ebe0c2")

var mounted: bool = false
var mesh_node: MeshInstance3D
var near_mesh: ArrayMesh
var far_mesh: ArrayMesh
var near_triangles: int = 0
var far_triangles: int = 0
var surface_count: int = 0
var active_triangles: int = 0
var active_surfaces: int = 0
var current_mode: int = -1
var near_active: bool = false
var lod_switches: int = 0
var bounds: AABB = AABB()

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
		# Ahorro: strictly zero extra triangles/surfaces above V73 baseline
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
			box_ref[1] = AABB(p, Vector3.ZERO)
			box_ref[0] = true
	tri_cnt[0] = int(tri_cnt[0]) + 2


func _emit_box(st: SurfaceTool, tri_cnt: Array, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color, box_ref: Array, skip_mask: int = 0) -> void:
	## 1:-Z(north), 2:+Z(south), 4:-X(west), 8:+X(east), 16:+Y(top), 32:-Y(bottom)
	var a := Vector3(x0, y0, z0); var b := Vector3(x1, y0, z0)
	var c := Vector3(x1, y1, z0); var d := Vector3(x0, y1, z0)
	var e := Vector3(x0, y0, z1); var f := Vector3(x1, y0, z1)
	var g := Vector3(x1, y1, z1); var h := Vector3(x0, y1, z1)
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


func _emit_sloped_cap(st: SurfaceTool, tri_cnt: Array, x0: float, x1: float, z0: float, z1: float, y_back_bot: float, y_back_top: float, y_front_bot: float, y_front_top: float, col: Color, box_ref: Array) -> void:
	var a := Vector3(x0, y_back_bot, z0); var b := Vector3(x1, y_back_bot, z0)
	var c := Vector3(x1, y_back_top, z0); var d := Vector3(x0, y_back_top, z0)
	var e := Vector3(x0, y_front_bot, z1); var f := Vector3(x1, y_front_bot, z1)
	var g := Vector3(x1, y_front_top, z1); var h := Vector3(x0, y_front_top, z1)
	var front_hint := Vector3.BACK if z1 > z0 else Vector3.FORWARD
	_emit_quad(st, tri_cnt, d, c, g, h, Vector3.UP, col, box_ref)
	_emit_quad(st, tri_cnt, e, f, g, h, front_hint, col.darkened(0.05), box_ref)
	_emit_quad(st, tri_cnt, a, b, f, e, Vector3.DOWN, col, box_ref)
	_emit_quad(st, tri_cnt, a, e, h, d, Vector3.LEFT, col.darkened(0.04), box_ref)
	_emit_quad(st, tri_cnt, b, f, g, c, Vector3.RIGHT, col.darkened(0.04), box_ref)


func _build_lod_mesh(near_lod: bool) -> Dictionary:
	var st_min := _begin_st(mineral_material)
	var st_met := _begin_st(metal_material)
	var st_pat := _begin_st(patina_material)
	var cnt := [0]
	var box_ref: Array = [false, AABB()]
	var records: Array[Dictionary] = []

	# =========================================================================
	# MODULE 1: West Perimeter Transit Beacon, Short Guard Rail & Relay Plinth
	# Strictly OUTSIDE playable space: x in [-24.64, -23.98] (west of physical
	# DistrictBoundaryWest collider x=-23.93 -> 0.000 m capsule penetration!).
	# Rooted directly into real HorizonSector0 bank triangles.
	# =========================================================================
	var b1 := _sample_bank_rect(-24.64, -24.00, -0.25, 3.05)
	if not bool(b1.ok):
		return {"ok": false}
	var m1_box: Array = [false, AABB()]
	var y1_floor: float = float(b1.min_y) - 0.16
	var y1_curb: float = float(b1.max_y) + 0.18
	# Stepped mineral retaining plinth embedded deeply into real hillside bank
	_emit_box(st_min, cnt, -24.64, -23.98, y1_floor, y1_curb, -0.25, 3.05, STONE_PLINTH, m1_box, 32)
	# Compact exterior service relay box on northern end of plinth (z=-0.10..0.68)
	_emit_box(st_met, cnt, -24.54, -24.04, y1_curb, y1_curb + 0.94, -0.10, 0.68, METAL_DARK, m1_box, 32)
	_emit_sloped_cap(st_pat, cnt, -24.58, -24.00, -0.12, 0.72, y1_curb + 0.94, y1_curb + 1.05, y1_curb + 0.91, y1_curb + 0.98, PATINA_MAIN, m1_box)
	# Short modular guard rail (3 dark steel posts + bronze top rail + patina mid-rail)
	for pz: float in [0.92, 1.88, 2.84]:
		var p_top: float = (y1_curb + 2.28) if pz > 2.5 else (y1_curb + 1.02)
		_emit_box(st_met, cnt, -24.30, -24.16, y1_curb, p_top, pz - 0.06, pz + 0.06, METAL_DARK, m1_box, 32)
		if near_lod:
			_emit_box(st_met, cnt, -24.35, -24.11, y1_curb, y1_curb + 0.07, pz - 0.10, pz + 0.10, METAL_BRONZE, m1_box, 32)
	_emit_box(st_met, cnt, -24.28, -24.18, y1_curb + 0.94, y1_curb + 1.02, 0.84, 2.90, METAL_BRONZE, m1_box)
	_emit_box(st_pat, cnt, -24.27, -24.19, y1_curb + 0.50, y1_curb + 0.57, 0.94, 2.82, PATINA_MAIN, m1_box)
	# Beacon mast crown & directional fins (z=2.84, all x <= -23.98!)
	var bt: float = y1_curb + 2.28
	_emit_box(st_pat, cnt, -24.34, -24.12, bt - 0.34, bt - 0.06, 2.74, 2.94, PATINA_LIGHT, m1_box)
	_emit_box(st_met, cnt, -24.36, -24.10, bt - 0.06, bt + 0.05, 2.72, 2.96, METAL_BRONZE, m1_box)
	if near_lod:
		# Service cabinet east-facing door relief + louvers + bronze latch (facing player!)
		_emit_box(st_met, cnt, -24.04, -24.00, y1_curb + 0.30, y1_curb + 0.86, -0.02, 0.60, METAL_FRAME, m1_box, 4)
		_emit_box(st_met, cnt, -24.00, -23.97, y1_curb + 0.50, y1_curb + 0.70, 0.26, 0.34, METAL_BRONZE, m1_box, 4)
		_emit_box(st_pat, cnt, -24.00, -23.97, y1_curb + 0.12, y1_curb + 0.22, 0.04, 0.54, PATINA_LIGHT, m1_box, 4)
		# Directional wayfinding blades on beacon mast (strictly x <= -23.98)
		_emit_box(st_min, cnt, -24.56, -23.98, bt - 0.66, bt - 0.46, 2.79, 2.89, SIGN_CREAM, m1_box)
		_emit_box(st_met, cnt, -24.32, -24.14, bt - 0.71, bt - 0.66, 2.76, 2.92, METAL_BRONZE, m1_box)
		_emit_box(st_pat, cnt, -24.28, -24.18, bt - 0.94, bt - 0.76, 2.50, 2.78, PATINA_MAIN, m1_box)
	records.append({"name": "WestPerimeterBeaconAndRail", "support": "horizon_bank", "bank_min_y": float(b1.min_y), "aabb": m1_box[1], "footprint": Rect2(-24.64, -0.25, 0.64, 3.30)})
	box_ref = _merge_box_ref(box_ref, m1_box)

	# =========================================================================
	# MODULE 2: Front-West High Wayfinding Signbox & Rain Visor
	# Strictly above worst-case jump apex on highest SW slope (0.76+0.66+1.65=3.07m -> y >= 3.10m)
	# and proud of 40mm teal panel (z=-0.46 -> -0.14): 0.000m penetration even while jumping!
	# =========================================================================
	var m2_box: Array = [false, AABB()]
	_emit_box(st_met, cnt, -23.12, -21.64, 3.10, 3.50, -0.50, -0.22, METAL_DARK, m2_box, 1)
	_emit_sloped_cap(st_met, cnt, -23.16, -21.60, -0.50, -0.12, 3.48, 3.57, 3.42, 3.49, METAL_BRONZE, m2_box)
	_emit_box(st_pat, cnt, -23.04, -21.72, 3.14, 3.44, -0.22, -0.18, PATINA_DEEP, m2_box, 1)
	if near_lod:
		# High-contrast 3D mineral-cream & patina route bars + bronze corner brackets
		_emit_box(st_pat, cnt, -22.98, -21.78, 3.33, 3.41, -0.18, -0.15, PATINA_LIGHT, m2_box, 1)
		_emit_box(st_min, cnt, -22.84, -21.82, 3.22, 3.30, -0.18, -0.15, SIGN_CREAM, m2_box, 1)
		_emit_box(st_met, cnt, -22.98, -22.88, 3.21, 3.31, -0.18, -0.14, METAL_BRONZE, m2_box, 1)
		_emit_box(st_min, cnt, -22.84, -22.04, 3.15, 3.20, -0.18, -0.15, STONE_LIGHT, m2_box, 1)
		_emit_box(st_met, cnt, -23.10, -23.00, 3.10, 3.16, -0.46, -0.17, METAL_BRONZE, m2_box, 1)
		_emit_box(st_met, cnt, -21.76, -21.66, 3.10, 3.16, -0.46, -0.17, METAL_BRONZE, m2_box, 1)
	else:
		_emit_box(st_min, cnt, -22.96, -21.80, 3.22, 3.38, -0.18, -0.15, SIGN_CREAM, m2_box, 1)
	records.append({"name": "FrontWestHighWayfindingBox", "support": "hall_high_wall", "aabb": m2_box[1], "footprint": Rect2(-23.16, -0.50, 1.56, 0.38)})
	box_ref = _merge_box_ref(box_ref, m2_box)

	# =========================================================================
	# MODULE 3: Entrance Technical Eyebrow Canopy & Outer Jamb Brackets
	# Strictly overhead (y >= 3.10 everywhere, clear of doorway & below TravelTitle at y=3.68!)
	# =========================================================================
	var m3_box: Array = [false, AABB()]
	_emit_sloped_cap(st_met, cnt, -21.62, -18.88, -0.50, -0.06, 3.28, 3.42, 3.20, 3.29, METAL_DARK, m3_box)
	_emit_box(st_pat, cnt, -21.58, -18.92, 3.23, 3.30, -0.11, -0.05, PATINA_LIGHT, m3_box, 1)
	# Outer jamb brackets strictly outside doorway opening [-21.45, -19.05] & y >= 3.10
	_emit_box(st_met, cnt, -21.60, -21.48, 3.10, 3.28, -0.50, -0.18, METAL_BRONZE, m3_box, 1 | 16)
	_emit_box(st_met, cnt, -19.02, -18.90, 3.10, 3.28, -0.50, -0.18, METAL_BRONZE, m3_box, 1 | 16)
	if near_lod:
		_emit_box(st_met, cnt, -21.62, -18.88, 3.39, 3.45, -0.50, -0.40, METAL_BRONZE, m3_box, 1 | 32)
		for rib_x: float in [-20.85, -20.25, -19.65]:
			_emit_box(st_met, cnt, rib_x - 0.04, rib_x + 0.04, 3.18, 3.27, -0.48, -0.10, METAL_FRAME, m3_box, 1 | 16)
	records.append({"name": "EntranceCanopyEyebrow", "support": "hall_high_wall", "aabb": m3_box[1], "footprint": Rect2(-21.62, -0.50, 2.74, 0.45)})
	box_ref = _merge_box_ref(box_ref, m3_box)

	# =========================================================================
	# MODULE 4: Front-East High Telemetry & Shuttle-Link Console
	# Strictly above worst-case jump apex (y in [3.10, 3.55]) AND strictly west of x=-17.65
	# (>= 0.73m west of Alba shuttle lane -16.92, >= 0.40m west of east corner -17.25).
	# =========================================================================
	var m4_box: Array = [false, AABB()]
	_emit_box(st_met, cnt, -18.86, -17.70, 3.10, 3.48, -0.50, -0.22, METAL_DARK, m4_box, 1)
	_emit_sloped_cap(st_pat, cnt, -18.90, -17.66, -0.50, -0.14, 3.46, 3.55, 3.40, 3.47, PATINA_MAIN, m4_box)
	# Copper conduit feed running cleanly from console up into cornice (y=3.46..3.58)
	_emit_box(st_met, cnt, -17.88, -17.76, 3.46, 3.58, -0.48, -0.36, METAL_COPPER, m4_box, 1)
	if near_lod:
		_emit_box(st_met, cnt, -18.80, -18.32, 3.20, 3.43, -0.22, -0.18, METAL_FRAME, m4_box, 1)
		_emit_box(st_met, cnt, -18.26, -17.76, 3.20, 3.43, -0.22, -0.18, METAL_FRAME, m4_box, 1)
		_emit_box(st_met, cnt, -18.33, -18.25, 3.24, 3.38, -0.18, -0.15, METAL_BRONZE, m4_box, 1)
		_emit_box(st_pat, cnt, -18.74, -18.38, 3.31, 3.40, -0.18, -0.16, PATINA_LIGHT, m4_box, 1)
		for lv in range(2):
			var ly: float = 3.11 + float(lv) * 0.045
			_emit_box(st_met, cnt, -18.78, -17.78, ly, ly + 0.025, -0.22, -0.17, METAL_BRONZE if lv == 1 else METAL_FRAME, m4_box, 1)
	else:
		_emit_box(st_pat, cnt, -18.76, -17.80, 3.20, 3.40, -0.22, -0.18, PATINA_LIGHT, m4_box, 1)
	records.append({"name": "FrontEastHighTelemetryConsole", "support": "hall_high_wall", "aabb": m4_box[1], "footprint": Rect2(-18.90, -0.50, 1.24, 0.36)})
	box_ref = _merge_box_ref(box_ref, m4_box)

	# =========================================================================
	# MODULE 5: Roof Transit Gantry & Climate-Telemetry Crown
	# Seated directly on solid AuroraTravelHall roof slab (world_y=3.66..4.42).
	# Set back from front edge (z <= -1.25) so TravelTitle label is never occluded.
	# =========================================================================
	var m5_box: Array = [false, AABB()]
	# 5a: Front-West Architectural Transit Roof Gantry (x in [-22.75, -20.80], z in [-1.70, -1.25])
	_emit_box(st_min, cnt, -22.75, -22.35, 3.66, 3.78, -1.68, -1.26, STONE_MAIN, m5_box, 32)
	_emit_box(st_min, cnt, -21.20, -20.80, 3.66, 3.78, -1.68, -1.26, STONE_MAIN, m5_box, 32)
	_emit_box(st_met, cnt, -22.62, -22.46, 3.78, 4.30, -1.56, -1.38, METAL_DARK, m5_box, 32)
	_emit_box(st_met, cnt, -21.08, -20.92, 3.78, 4.30, -1.56, -1.38, METAL_DARK, m5_box, 32)
	_emit_box(st_pat, cnt, -22.68, -20.86, 4.02, 4.26, -1.54, -1.40, PATINA_MAIN, m5_box)
	_emit_box(st_met, cnt, -22.76, -20.78, 4.26, 4.35, -1.62, -1.32, METAL_BRONZE, m5_box)
	# 5b: Rear-North Roof Utility & Telemetry Unit (x in [-22.35, -19.85], z in [-5.88, -4.82])
	_emit_box(st_min, cnt, -22.35, -19.85, 3.66, 3.78, -5.88, -4.82, STONE_PLINTH, m5_box, 32)
	_emit_box(st_met, cnt, -22.25, -19.95, 3.78, 4.18, -5.80, -4.90, METAL_DARK, m5_box, 32)
	_emit_sloped_cap(st_pat, cnt, -22.30, -19.90, -4.86, -5.84, 4.18, 4.28, 4.15, 4.22, PATINA_MAIN, m5_box)
	# 5c: Short Bronze-Ringed Roof Signal Mast (x=-18.55, z=-5.45)
	_emit_box(st_min, cnt, -18.78, -18.32, 3.66, 3.78, -5.68, -5.22, STONE_LIGHT, m5_box, 32)
	_emit_box(st_met, cnt, -18.61, -18.49, 3.78, 4.42, -5.51, -5.39, METAL_DARK, m5_box, 32)
	if near_lod:
		# Gantry center mineral emblem + roof utility louvers + signal mast collar & fin
		_emit_box(st_min, cnt, -22.28, -21.26, 4.08, 4.20, -1.40, -1.35, SIGN_CREAM, m5_box, 1)
		for lv in range(2):
			var ly: float = 3.86 + float(lv) * 0.13
			_emit_box(st_met, cnt, -22.12, -20.08, ly, ly + 0.06, -5.84, -5.80, METAL_BRONZE if lv == 1 else METAL_FRAME, m5_box, 2)
		_emit_box(st_met, cnt, -19.95, -18.61, 3.92, 4.00, -5.50, -5.40, METAL_COPPER, m5_box)
		_emit_box(st_pat, cnt, -18.65, -18.45, 4.18, 4.36, -5.55, -5.35, PATINA_LIGHT, m5_box)
		_emit_box(st_met, cnt, -18.68, -18.42, 4.36, 4.44, -5.58, -5.32, METAL_BRONZE, m5_box)
	records.append({"name": "RoofTransitGantryAndCrown", "support": "hall_roof", "aabb": m5_box[1], "footprint": Rect2(-22.76, -5.88, 4.44, 4.62)})
	box_ref = _merge_box_ref(box_ref, m5_box)

	# =========================================================================
	# MODULE 6: North High Service Friso & Elevated Conduit (Facing Vivero del Alba)
	# Strictly above worst-case jump apex (y in [3.10, 3.55]), z in [-6.78, -6.50],
	# x in [-22.55, -17.75] (>= 2.22m south of T-07 & Vivero, >= 0.83m west of Alba).
	# =========================================================================
	var m6_box: Array = [false, AABB()]
	_emit_box(st_met, cnt, -22.50, -21.25, 3.10, 3.48, -6.74, -6.50, METAL_DARK, m6_box, 2)
	_emit_sloped_cap(st_pat, cnt, -22.55, -21.20, -6.50, -6.78, 3.46, 3.55, 3.41, 3.48, PATINA_MAIN, m6_box)
	_emit_box(st_met, cnt, -21.25, -18.30, 3.24, 3.33, -6.64, -6.50, METAL_COPPER, m6_box, 2)
	_emit_box(st_pat, cnt, -18.68, -17.75, 3.10, 3.46, -6.72, -6.50, PATINA_DEEP, m6_box, 2)
	if near_lod:
		_emit_box(st_met, cnt, -22.42, -21.33, 3.18, 3.43, -6.77, -6.74, METAL_FRAME, m6_box, 2)
		_emit_box(st_met, cnt, -21.52, -21.44, 3.23, 3.38, -6.80, -6.77, METAL_BRONZE, m6_box, 2)
		_emit_box(st_min, cnt, -18.58, -17.85, 3.21, 3.36, -6.75, -6.72, SIGN_CREAM, m6_box, 2)
		for bx: float in [-20.75, -19.85, -19.00]:
			_emit_box(st_met, cnt, bx - 0.045, bx + 0.045, 3.20, 3.37, -6.67, -6.50, METAL_BRONZE, m6_box, 2)
	records.append({"name": "NorthHighServiceFriso", "support": "hall_high_wall", "aabb": m6_box[1], "footprint": Rect2(-22.55, -6.80, 4.80, 0.30)})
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
