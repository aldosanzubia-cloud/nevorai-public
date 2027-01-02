extends Node3D
## AG-061-TRÁNSITO: Modular exterior urban furniture & service detail for Aurora's
## Estación de Viajeros (AuroraTravelHall).
##
## Design & safety guarantees:
## - Purely passive visual geometry: 0 colliders, 0 Light3D, 0 shadow casters,
##   0 alpha overdraw, 0 new textures, 0 new materials (reuses 3 existing authorized
##   materials from AuroraTravelHall and AuroraStreetLamps across 3 opaque surfaces:
##   Mineral, Metal, Patina).
## - Budget: <= 1,200 triangles (near LOD), <= 600 triangles (far LOD), 3 opaque surfaces.
## - Profile & LOD hysteresis:
##     * Ahorro (0): hidden (0 extra triangles / 0 extra surfaces; exact baseline complexity).
##     * Equilibrado (1): near <= 22.0 m, exit >= 26.0 m (4.0 m hysteresis).
##     * Alto (2): near <= 38.0 m, exit >= 43.0 m (5.0 m hysteresis).
## - Clearance & support:
##     * Every ground-resting module is probed against real visual terrain triangles
##       from OriginalWorldContext/Context_earth_1_0 (not only an analytic formula)
##       and buried cleanly below the lowest sampled visual ground vertex.
##     * Every element is attached to an existing solid support (station front/north walls,
##       ramp skirt edges, or west perimeter barrier) so nothing floats or invites walking through.
##     * 100% clear of the reserved Alba shuttle corridor (x in [-16.92, -15.78], z in [-8.32, 1.62])
##       and east lateral exits (all furniture strictly x <= -17.45), doorway/ramp opening,
##       T-07, Maia, Oren, and Vivero del Alba.

const MAX_NEAR_TRIANGLES := 1200
const MAX_FAR_TRIANGLES := 600
const MAX_OPAQUE_SURFACES := 3

const NEAR_ENTER := [0.0, 22.0, 38.0]
const NEAR_EXIT := [0.0, 26.0, 43.0]

# Original Aurora mineral, steel, copper/bronze, and verdigris patina palette
const STONE_MAIN := Color("#c2bfb0")
const STONE_PLINTH := Color("#a8a594")
const STONE_LIGHT := Color("#d4d0be")
const METAL_DARK := Color("#314247")
const METAL_FRAME := Color("#455b60")
const METAL_BRONZE := Color("#bf9462")
const METAL_COPPER := Color("#c78f59")
const PATINA_MAIN := Color("#3d7574")
const PATINA_LIGHT := Color("#5b938e")
const PATINA_DEEP := Color("#2c5456")
const SIGN_CREAM := Color("#e4d5b4")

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

var _earth_faces: Array[PackedVector3Array] = []
var _ramp_faces_world: Array[PackedVector3Array] = []


func setup(hall: Node3D, context_node: Node3D, street_lamps: Node3D) -> bool:
	if mounted or not is_instance_valid(hall) or not hall.enabled:
		return false
	if not is_instance_valid(context_node) or not is_instance_valid(street_lamps):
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

	# Extract real visual terrain triangles around Estación de Viajeros from Context_earth_1_0
	var earth_node := context_node.get_node_or_null("Context_earth_1_0") as MeshInstance3D
	if earth_node == null or earth_node.mesh == null:
		return false
	_earth_faces = _extract_local_earth_faces(earth_node, -25.0, -16.0, -9.5, 5.5)
	if _earth_faces.is_empty():
		return false

	# Extract real world-space ramp triangles from AuroraTravelHall
	_ramp_faces_world.clear()
	for i in range(0, hall.ramp_faces.size(), 3):
		var a: Vector3 = hall.to_global(hall.ramp_faces[i])
		var b: Vector3 = hall.to_global(hall.ramp_faces[i + 1])
		var c: Vector3 = hall.to_global(hall.ramp_faces[i + 2])
		_ramp_faces_world.append(PackedVector3Array([a, b, c]))
	if _ramp_faces_world.is_empty():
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
	# Default to Equilibrado until main.gd drives live LOD in _physics_process
	update_lod(Vector3(3.8, 0.2, 25.0), Vector3(3.8, 2.0, 29.0), 1)
	return true


func update_lod(player_pos: Vector3, camera_pos: Vector3, quality_mode: int) -> void:
	if not mounted or not is_instance_valid(mesh_node):
		return
	var mode: int = clampi(quality_mode, 0, 2)
	var mode_changed: bool = (mode != current_mode)
	current_mode = mode
	if mode == 0:
		# Ahorro: strictly zero extra triangles/surfaces above V72 baseline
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


func _extract_local_earth_faces(earth_node: MeshInstance3D, min_x: float, max_x: float, min_z: float, max_z: float) -> Array[PackedVector3Array]:
	var faces: Array[PackedVector3Array] = []
	var arr: Array = earth_node.mesh.surface_get_arrays(0)
	if arr.is_empty():
		return faces
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var xf: Transform3D = earth_node.global_transform
	for i in range(0, vs.size(), 3):
		var a: Vector3 = xf * vs[i]
		var b: Vector3 = xf * vs[i + 1]
		var c: Vector3 = xf * vs[i + 2]
		var lo_x: float = minf(a.x, minf(b.x, c.x))
		var hi_x: float = maxf(a.x, maxf(b.x, c.x))
		var lo_z: float = minf(a.z, minf(b.z, c.z))
		var hi_z: float = maxf(a.z, maxf(b.z, c.z))
		if hi_x < min_x or lo_x > max_x or hi_z < min_z or lo_z > max_z:
			continue
		faces.append(PackedVector3Array([a, b, c]))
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
			var y: float = f[0].y + (f[1].y - f[0].y) * u + (f[2].y - f[0].y) * v
			best = maxf(best, y)
	return best


func _sample_rect_ground(x0: float, x1: float, z0: float, z1: float) -> Dictionary:
	var min_y: float = INF
	var max_y: float = -INF
	var probes: int = 0
	for ix in range(3):
		for iz in range(3):
			var px: float = lerpf(x0, x1, float(ix) * 0.5)
			var pz: float = lerpf(z0, z1, float(iz) * 0.5)
			var y: float = _sample_mesh_height(_earth_faces, px, pz)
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
	var shade: Color = col.lightened(0.055) if n.y > 0.5 else (col.darkened(0.14) if n.y < -0.5 else col)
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
	## Axis-aligned architectural solid with face culling bitmask:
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
	## Sloped rain hood / visor attached to a back wall at z0 (or z1), projecting smoothly outward.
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


func _emit_sloped_beam(st: SurfaceTool, tri_cnt: Array, x0: float, x1: float, z0: float, z1: float, y0_bot: float, y0_top: float, y1_bot: float, y1_top: float, col: Color, box_ref: Array, skip_bottom: bool = false) -> void:
	## Sloped architectural coping or rail aligned with Z from z0 to z1.
	var a := Vector3(x0, y0_bot, z0); var b := Vector3(x1, y0_bot, z0)
	var c := Vector3(x1, y0_top, z0); var d := Vector3(x0, y0_top, z0)
	var e := Vector3(x0, y1_bot, z1); var f := Vector3(x1, y1_bot, z1)
	var g := Vector3(x1, y1_top, z1); var h := Vector3(x0, y1_top, z1)
	_emit_quad(st, tri_cnt, d, c, g, h, Vector3.UP, col, box_ref)
	_emit_quad(st, tri_cnt, a, e, h, d, Vector3.LEFT, col, box_ref)
	_emit_quad(st, tri_cnt, b, f, g, c, Vector3.RIGHT, col, box_ref)
	_emit_quad(st, tri_cnt, a, b, c, d, Vector3.FORWARD, col, box_ref)
	_emit_quad(st, tri_cnt, e, f, g, h, Vector3.BACK, col, box_ref)
	if not skip_bottom:
		_emit_quad(st, tri_cnt, a, b, f, e, Vector3.DOWN, col, box_ref)


func _build_lod_mesh(near_lod: bool) -> Dictionary:
	var st_min := _begin_st(mineral_material)
	var st_met := _begin_st(metal_material)
	var st_pat := _begin_st(patina_material)
	var cnt := [0]
	var box_ref: Array = [false, AABB()]
	var records: Array[Dictionary] = []

	# =========================================================================
	# MODULE 1: Front-West Wayfinding Stela (adhered to solid south wall z=-0.50)
	# x in [-23.02, -21.74] (>= 0.29m clear of ramp/doorway at x=-21.45)
	# =========================================================================
	var g1 := _sample_rect_ground(-23.02, -21.74, -0.50, -0.18)
	if not bool(g1.ok):
		return {"ok": false}
	var m1_box: Array = [false, AABB()]
	var y1_base: float = float(g1.min_y) - 0.09
	# Stepped mineral plinth fused to wall z=-0.50 and buried below visual ground
	_emit_box(st_min, cnt, -23.02, -21.74, y1_base, 0.94, -0.50, -0.22, STONE_PLINTH, m1_box, 1 | 32)
	_emit_box(st_min, cnt, -22.96, -21.80, 0.94, 1.04, -0.50, -0.24, STONE_LIGHT, m1_box, 1 | 32)
	# Dark steel outer frame & recessed patina signboard
	_emit_box(st_met, cnt, -22.94, -22.84, 1.04, 2.66, -0.50, -0.26, METAL_DARK, m1_box, 1 | 32)
	_emit_box(st_met, cnt, -21.92, -21.82, 1.04, 2.66, -0.50, -0.26, METAL_DARK, m1_box, 1 | 32)
	_emit_box(st_pat, cnt, -22.84, -21.92, 1.12, 2.58, -0.50, -0.32, PATINA_DEEP, m1_box, 1 | 4 | 8 | 32)
	# Sloped bronze/patina rain hood visor over wayfinding stela
	_emit_sloped_cap(st_met, cnt, -23.00, -21.76, -0.50, -0.14, 2.66, 2.78, 2.61, 2.68, METAL_BRONZE, m1_box)
	if near_lod:
		# Bolted bronze foot flanges on plinth
		_emit_box(st_met, cnt, -22.97, -22.81, 1.04, 1.11, -0.49, -0.23, METAL_BRONZE, m1_box, 1 | 32)
		_emit_box(st_met, cnt, -21.95, -21.79, 1.04, 1.11, -0.49, -0.23, METAL_BRONZE, m1_box, 1 | 32)
		# Horizontal steel rails framing the sign bay
		_emit_box(st_met, cnt, -22.84, -21.92, 1.04, 1.12, -0.50, -0.27, METAL_FRAME, m1_box, 1 | 4 | 8 | 32)
		_emit_box(st_met, cnt, -22.84, -21.92, 2.58, 2.66, -0.50, -0.27, METAL_FRAME, m1_box, 1 | 4 | 8 | 32)
		# 3D physical route header + 3 directional route indicator bars + node badges
		_emit_box(st_pat, cnt, -22.80, -21.96, 2.34, 2.52, -0.32, -0.28, PATINA_LIGHT, m1_box, 1)
		_emit_box(st_met, cnt, -22.78, -21.98, 2.27, 2.31, -0.32, -0.27, METAL_BRONZE, m1_box, 1)
		for row_idx in range(3):
			var ry0: float = 1.98 - float(row_idx) * 0.30
			var bar_len: float = [0.68, 0.54, 0.62][row_idx]
			_emit_box(st_pat, cnt, -22.78, -22.64, ry0, ry0 + 0.14, -0.32, -0.27, METAL_BRONZE if row_idx == 0 else PATINA_MAIN, m1_box, 1)
			_emit_box(st_min, cnt, -22.60, -22.60 + bar_len, ry0 + 0.02, ry0 + 0.12, -0.32, -0.28, SIGN_CREAM, m1_box, 1)
		# Twin metallic corner gussets supporting visor
		_emit_box(st_met, cnt, -22.95, -22.87, 2.48, 2.64, -0.30, -0.20, METAL_DARK, m1_box, 1 | 16)
		_emit_box(st_met, cnt, -21.89, -21.81, 2.48, 2.64, -0.30, -0.20, METAL_DARK, m1_box, 1 | 16)
	else:
		# Simplified far wayfinding header strip
		_emit_box(st_min, cnt, -22.78, -21.98, 2.26, 2.48, -0.32, -0.28, SIGN_CREAM, m1_box, 1)
	records.append({"name": "FrontWestWayfindingStela", "grounded": true, "ground_min_y": float(g1.min_y), "aabb": m1_box[1], "footprint": Rect2(-23.02, -0.50, 1.28, 0.32)})
	box_ref = _merge_box_ref(box_ref, m1_box)

	# =========================================================================
	# MODULE 2: Front-East Service & Telemetry Cabinet + Vertical Conduit
	# x in [-18.76, -17.54] (>= 0.29m clear of ramp -19.05, >= 0.29m west of east corner -17.25,
	# >= 0.62m west of reserved Alba shuttle envelope x=-16.92!)
	# =========================================================================
	var g2 := _sample_rect_ground(-18.76, -17.54, -0.50, -0.20)
	if not bool(g2.ok):
		return {"ok": false}
	var m2_box: Array = [false, AABB()]
	var y2_base: float = float(g2.min_y) - 0.09
	# Stepped mineral equipment pad
	_emit_box(st_min, cnt, -18.76, -17.54, y2_base, 0.94, -0.50, -0.22, STONE_PLINTH, m2_box, 1 | 32)
	_emit_box(st_min, cnt, -18.70, -17.60, 0.94, 1.03, -0.50, -0.24, STONE_MAIN, m2_box, 1 | 32)
	# Steel equipment cabinet body + sloped patina weather cap
	_emit_box(st_met, cnt, -18.66, -17.80, 1.03, 2.28, -0.50, -0.26, METAL_DARK, m2_box, 1 | 32)
	_emit_sloped_cap(st_pat, cnt, -18.71, -17.75, -0.50, -0.20, 2.28, 2.40, 2.25, 2.32, PATINA_MAIN, m2_box)
	# Vertical copper/bronze service conduit rising along solid wall to roof cornice (y=3.44)
	_emit_box(st_met, cnt, -17.72, -17.62, 1.03, 3.44, -0.50, -0.38, METAL_COPPER, m2_box, 1 | 32)
	# Upper mineral/patina relay junction box at cornice
	_emit_box(st_pat, cnt, -17.78, -17.56, 2.74, 3.04, -0.50, -0.34, PATINA_DEEP, m2_box, 1)
	if near_lod:
		# Twin raised steel cabinet door panels + bronze center latch + corner hinges
		_emit_box(st_met, cnt, -18.61, -18.25, 1.38, 2.21, -0.26, -0.23, METAL_FRAME, m2_box, 1)
		_emit_box(st_met, cnt, -18.21, -17.85, 1.38, 2.21, -0.26, -0.23, METAL_FRAME, m2_box, 1)
		_emit_box(st_met, cnt, -18.26, -18.20, 1.66, 1.94, -0.23, -0.20, METAL_BRONZE, m2_box, 1)
		# Lower intake ventilation louvers (3 angled metal slats)
		for lv in range(3):
			var ly: float = 1.10 + float(lv) * 0.08
			_emit_box(st_met, cnt, -18.58, -17.88, ly, ly + 0.04, -0.26, -0.22, METAL_BRONZE if lv == 2 else METAL_FRAME, m2_box, 1)
		# Horizontal feeder pipe connecting cabinet to vertical conduit + 2 bronze wall clamps
		_emit_box(st_met, cnt, -17.80, -17.66, 2.04, 2.14, -0.48, -0.38, METAL_COPPER, m2_box, 1 | 4)
		for clamp_y: float in [1.55, 2.46, 3.22]:
			_emit_box(st_met, cnt, -17.76, -17.58, clamp_y, clamp_y + 0.05, -0.50, -0.35, METAL_BRONZE, m2_box, 1)
		# Patina telemetry bezel strip on upper cabinet door
		_emit_box(st_pat, cnt, -18.56, -18.30, 1.96, 2.12, -0.23, -0.21, PATINA_LIGHT, m2_box, 1)
	records.append({"name": "FrontEastServiceCabinet", "grounded": true, "ground_min_y": float(g2.min_y), "aabb": m2_box[1], "footprint": Rect2(-18.76, -0.50, 1.22, 0.30)})
	box_ref = _merge_box_ref(box_ref, m2_box)

	# =========================================================================
	# MODULE 3: Entrance Technical Eyebrow Canopy & Jamb Brackets
	# Strictly overhead y >= 2.86..3.42, below TravelTitle label at world_y=3.68
	# Brackets sit outside doorway [-21.45, -19.05]
	# =========================================================================
	var m3_box: Array = [false, AABB()]
	_emit_sloped_cap(st_met, cnt, -21.62, -18.88, -0.50, -0.10, 3.24, 3.38, 3.18, 3.26, METAL_DARK, m3_box)
	_emit_box(st_pat, cnt, -21.58, -18.92, 3.22, 3.27, -0.15, -0.09, PATINA_LIGHT, m3_box, 1)
	# Outer jamb corbel brackets (strictly outside doorway x=-21.45 and x=-19.05)
	_emit_box(st_met, cnt, -21.60, -21.48, 2.88, 3.24, -0.50, -0.22, METAL_BRONZE, m3_box, 1 | 16)
	_emit_box(st_met, cnt, -19.02, -18.90, 2.88, 3.24, -0.50, -0.22, METAL_BRONZE, m3_box, 1 | 16)
	if near_lod:
		# Stepped bronze fascia ribs & vertical stiffeners under canopy
		_emit_box(st_met, cnt, -21.62, -18.88, 3.35, 3.40, -0.50, -0.42, METAL_BRONZE, m3_box, 1 | 32)
		for rib_x: float in [-20.85, -20.25, -19.65]:
			_emit_box(st_met, cnt, rib_x - 0.04, rib_x + 0.04, 3.18, 3.25, -0.48, -0.14, METAL_FRAME, m3_box, 1 | 16)
	records.append({"name": "EntranceCanopyEyebrow", "grounded": false, "aabb": m3_box[1], "footprint": Rect2(-21.62, -0.50, 2.74, 0.41)})
	box_ref = _merge_box_ref(box_ref, m3_box)

	# =========================================================================
	# MODULE 4: Low Chamfered Mineral & Bronze Ramp Edge Copings
	# Seated flush along solid ramp skirt edges x=-21.45 and x=-19.05 (height <= 0.055m
	# above deck -> crisp architectural finish, zero walkthrough or doorway blockage)
	# =========================================================================
	var m4_box: Array = [false, AABB()]
	for side_x: float in [-21.45, -19.05]:
		var x_lo: float = side_x - 0.045 if side_x < -20.0 else side_x - 0.025
		var x_hi: float = side_x + 0.025 if side_x < -20.0 else side_x + 0.045
		var y_top_ramp: float = _sample_mesh_height(_ramp_faces_world, clampf(side_x, -21.42, -19.08), -0.42)
		var y_toe_ramp: float = _sample_mesh_height(_ramp_faces_world, clampf(side_x, -21.42, -19.08), 3.00)
		var y_toe_ground: float = _sample_mesh_height(_earth_faces, side_x, 3.02)
		if not is_finite(y_top_ramp) or not is_finite(y_toe_ramp) or not is_finite(y_toe_ground):
			return {"ok": false}
		# Sloped mineral curb along outer ramp edge
		_emit_sloped_beam(st_min, cnt, x_lo, x_hi, -0.46, 3.02, y_top_ramp - 0.06, y_top_ramp + 0.045, y_toe_ramp - 0.06, y_toe_ramp + 0.045, STONE_LIGHT, m4_box, true)
		if near_lod:
			# Bronze/patina cap strip + grounded toe end-shoe anchored into visual terrain
			_emit_sloped_beam(st_met, cnt, x_lo + 0.008, x_hi - 0.008, -0.44, 2.98, y_top_ramp + 0.045, y_top_ramp + 0.065, y_toe_ramp + 0.045, y_toe_ramp + 0.065, METAL_BRONZE, m4_box, true)
			_emit_box(st_pat, cnt, x_lo - 0.01, x_hi + 0.01, y_toe_ground - 0.08, y_toe_ramp + 0.075, 2.94, 3.06, PATINA_MAIN, m4_box, 32)
	records.append({"name": "RampEdgeCopingTrim", "grounded": true, "ground_min_y": _sample_mesh_height(_earth_faces, -21.45, 3.02), "aabb": m4_box[1], "footprint": Rect2(-21.50, -0.46, 2.50, 3.52)})
	box_ref = _merge_box_ref(box_ref, m4_box)

	# =========================================================================
	# MODULE 5: West Perimeter Short Guard Rail & Transit Wayfinding Beacon
	# Pressed directly against solid west perimeter wall x=-24.00 (x in [-23.98, -23.64],
	# z in [0.15, 2.65]) -> 2.19m clear of ramp, anchored against perimeter wall!
	# =========================================================================
	var g5 := _sample_rect_ground(-23.96, -23.64, 0.15, 2.65)
	if not bool(g5.ok):
		return {"ok": false}
	var m5_box: Array = [false, AABB()]
	var y5_base: float = float(g5.min_y) - 0.10
	var y5_curb_top: float = float(g5.max_y) + 0.16
	# Continuous mineral curb hugging the west perimeter wall
	_emit_box(st_min, cnt, -23.98, -23.66, y5_base, y5_curb_top, 0.15, 2.65, STONE_PLINTH, m5_box, 4 | 32)
	# 3 vertical dark-steel posts + bronze top handrail + patina mid-rail
	for pz: float in [0.32, 1.38, 2.46]:
		var post_top: float = (y5_curb_top + 2.08) if pz > 2.0 else (y5_curb_top + 0.96)
		_emit_box(st_met, cnt, -23.86, -23.74, y5_curb_top, post_top, pz - 0.055, pz + 0.055, METAL_DARK, m5_box, 32)
		if near_lod:
			# Bolted bronze base shoe on curb
			_emit_box(st_met, cnt, -23.90, -23.70, y5_curb_top, y5_curb_top + 0.06, pz - 0.09, pz + 0.09, METAL_BRONZE, m5_box, 32)
	# Top bronze handrail + middle patina bar spanning the 3 posts
	_emit_box(st_met, cnt, -23.84, -23.76, y5_curb_top + 0.90, y5_curb_top + 0.97, 0.24, 2.52, METAL_BRONZE, m5_box)
	_emit_box(st_pat, cnt, -23.83, -23.77, y5_curb_top + 0.48, y5_curb_top + 0.54, 0.34, 2.44, PATINA_MAIN, m5_box)
	# Beacon mast crown: directional transit fins pointing toward Estación & Vivero
	var b_top: float = y5_curb_top + 2.08
	_emit_box(st_pat, cnt, -23.89, -23.71, b_top - 0.30, b_top - 0.06, 2.38, 2.54, PATINA_LIGHT, m5_box)
	_emit_box(st_met, cnt, -23.91, -23.69, b_top - 0.06, b_top + 0.04, 2.36, 2.56, METAL_BRONZE, m5_box)
	if near_lod:
		# Twin chamfered mineral/bronze directional transit blades mounted on beacon mast
		_emit_box(st_min, cnt, -23.80, -23.56, b_top - 0.62, b_top - 0.44, 2.42, 2.50, SIGN_CREAM, m5_box)
		_emit_box(st_met, cnt, -23.88, -23.72, b_top - 0.66, b_top - 0.62, 2.39, 2.53, METAL_BRONZE, m5_box)
		_emit_box(st_pat, cnt, -23.84, -23.76, b_top - 0.88, b_top - 0.72, 2.18, 2.42, PATINA_MAIN, m5_box)
	records.append({"name": "WestPerimeterBeaconAndRail", "grounded": true, "ground_min_y": float(g5.min_y), "aabb": m5_box[1], "footprint": Rect2(-23.98, 0.15, 0.42, 2.50)})
	box_ref = _merge_box_ref(box_ref, m5_box)

	# =========================================================================
	# MODULE 6: North Facade Service Relay & Wall-Mounted Pipe Rail
	# Adhered flush to solid north wall z=-6.50 (z in [-6.74, -6.50], x in [-22.40, -18.30])
	# >= 2.26m south of T-07 & Vivero del Alba (z=-9.00), >= 1.05m west of east wall (-17.25)
	# =========================================================================
	var g6 := _sample_rect_ground(-22.40, -18.30, -6.74, -6.50)
	if not bool(g6.ok):
		return {"ok": false}
	var m6_box: Array = [false, AABB()]
	var y6_base: float = float(g6.min_y) - 0.09
	# Mineral service plinth on NW corner of north wall + dark-steel relay box + patina rain cap
	_emit_box(st_min, cnt, -22.40, -21.30, y6_base, 0.94, -6.74, -6.50, STONE_PLINTH, m6_box, 2 | 32)
	_emit_box(st_met, cnt, -22.32, -21.38, 0.94, 2.02, -6.72, -6.50, METAL_DARK, m6_box, 2 | 32)
	_emit_sloped_cap(st_pat, cnt, -22.36, -21.34, -6.50, -6.76, 2.02, 2.12, 1.99, 2.05, PATINA_MAIN, m6_box)
	# Horizontal copper conduit & wall-mounted protective bumper rail along north wall
	_emit_box(st_met, cnt, -21.38, -18.42, 1.48, 1.56, -6.62, -6.50, METAL_COPPER, m6_box, 2)
	_emit_box(st_pat, cnt, -18.68, -18.30, 1.24, 1.82, -6.68, -6.50, PATINA_DEEP, m6_box, 2)
	if near_lod:
		# Relay cabinet access door + bronze clasp + 2 louvers
		_emit_box(st_met, cnt, -22.24, -21.46, 1.28, 1.94, -6.75, -6.72, METAL_FRAME, m6_box, 2)
		_emit_box(st_met, cnt, -21.58, -21.51, 1.52, 1.72, -6.77, -6.75, METAL_BRONZE, m6_box, 2)
		_emit_box(st_met, cnt, -22.20, -21.50, 1.06, 1.13, -6.75, -6.72, METAL_BRONZE, m6_box, 2)
		# Wall-mounted bronze mounting brackets along the horizontal conduit
		for bx: float in [-20.75, -19.85, -18.95]:
			_emit_box(st_met, cnt, bx - 0.04, bx + 0.04, 1.43, 1.61, -6.65, -6.50, METAL_BRONZE, m6_box, 2)
		# Secondary mineral bumper curb under the eastern sensor box
		_emit_box(st_min, cnt, -18.74, -18.26, y6_base, 0.94, -6.70, -6.50, STONE_MAIN, m6_box, 2 | 32)
	records.append({"name": "NorthFacadeServiceModule", "grounded": true, "ground_min_y": float(g6.min_y), "aabb": m6_box[1], "footprint": Rect2(-22.40, -6.76, 4.14, 0.26)})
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
