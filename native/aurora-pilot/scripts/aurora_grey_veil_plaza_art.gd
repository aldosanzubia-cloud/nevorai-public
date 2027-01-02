extends Node3D
## Batched PBR architectural builder for the «Plazuela del Relé de Alba».
## Uses ONLY credited CC0 PBR textures already included in native/aurora-pilot/assets/
## with shared materials, SurfaceTool batching (low draw calls), and distance LOD
## with hysteresis. 0 dynamic Light3D, 0 shadow casters, 0 new colliders.

const TEX_PAV_COL = preload("res://assets/scans/concrete_pavement_02-color.jpg")
const TEX_PAV_NRM = preload("res://assets/scans/concrete_pavement_02-normal.webp")
const TEX_PAV_ARM = preload("res://assets/scans/concrete_pavement_02-arm.jpg")

const TEX_CON_COL = preload("res://assets/scans/concrete_wall_009-color.jpg")
const TEX_CON_NRM = preload("res://assets/scans/concrete_wall_009-normal.png")
const TEX_CON_RGH = preload("res://assets/scans/concrete_wall_009-rough.jpg")

const TEX_BRK_COL = preload("res://assets/aurora-district_brick_wall_13-color.jpg")
const TEX_BRK_NRM = preload("res://assets/aurora-district_brick_wall_13-normal.webp")
const TEX_BRK_ARM = preload("res://assets/aurora-district_brick_wall_13-arm.jpg")

const TEX_ASP_COL = preload("res://assets/scans/asphalt_02-color.jpg")
const TEX_ASP_NRM = preload("res://assets/scans/asphalt_02-normal.png")
const TEX_ASP_RGH = preload("res://assets/scans/asphalt_02-rough.jpg")

const TEX_MET_NRM = preload("res://assets/rover/rover_paint_normal.png")
const TEX_MET_RGH = preload("res://assets/rover/rover_paint_rough.png")

const DETAIL_HIDE_DIST := 19.5
const DETAIL_SHOW_DIST := 16.5

var materials: Dictionary = {}
var base_batch_node: MeshInstance3D
var detail_batch_node: MeshInstance3D
var relay_core_mat: StandardMaterial3D
var relay_ring_mat: StandardMaterial3D
var relay_ring_outer: MeshInstance3D
var relay_ring_inner: MeshInstance3D

var base_triangles: int = 0
var detail_triangles: int = 0
var relay_triangles: int = 0
var base_vertices: int = 0
var detail_vertices: int = 0
var relay_vertices: int = 0
var surface_count: int = 0
var detail_visible: bool = true

var _base_tools: Dictionary = {}
var _detail_tools: Dictionary = {}
const FLOOR_GRID_MIN_X := -12.5
const FLOOR_GRID_MIN_Z := -13.5
const FLOOR_GRID_COLS := 25
const FLOOR_GRID_ROWS := 28
const FLOOR_NON_UNIFORM := -999.0

var _relay_mesh_nodes: Array[MeshInstance3D] = []
var _solid_audit_boxes: Array[Dictionary] = []
var _tri_v0: PackedVector3Array = PackedVector3Array()
var _tri_v1: PackedVector3Array = PackedVector3Array()
var _tri_v2: PackedVector3Array = PackedVector3Array()
var _tri_min_x: PackedFloat32Array = PackedFloat32Array()
var _tri_max_x: PackedFloat32Array = PackedFloat32Array()
var _tri_min_z: PackedFloat32Array = PackedFloat32Array()
var _tri_max_z: PackedFloat32Array = PackedFloat32Array()
var _tri_max_y: PackedFloat32Array = PackedFloat32Array()
var _tri_is_detail: PackedByteArray = PackedByteArray()
var _grid_cells: Array = [] # Array[PackedInt32Array] of size FLOOR_GRID_COLS * FLOOR_GRID_ROWS
var _grid_uniform_y_base: PackedFloat32Array = PackedFloat32Array()
var _grid_uniform_y_detail: PackedFloat32Array = PackedFloat32Array()
var _grid_max_y_base: PackedFloat32Array = PackedFloat32Array()
var _grid_max_y_detail: PackedFloat32Array = PackedFloat32Array()


func _make_shared_materials() -> void:
	var pav := StandardMaterial3D.new()
	pav.albedo_color = Color("#d9d5c8")
	pav.albedo_texture = TEX_PAV_COL
	pav.normal_enabled = true
	pav.normal_texture = TEX_PAV_NRM
	pav.normal_scale = 0.55
	pav.ao_enabled = true
	pav.ao_texture = TEX_PAV_ARM
	pav.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	pav.ao_light_affect = 0.55
	pav.roughness_texture = TEX_PAV_ARM
	pav.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	pav.roughness = 0.90
	pav.metallic = 0.04

	var con := StandardMaterial3D.new()
	con.albedo_color = Color("#cfc9bc")
	con.albedo_texture = TEX_CON_COL
	con.normal_enabled = true
	con.normal_texture = TEX_CON_NRM
	con.normal_scale = 0.48
	con.roughness_texture = TEX_CON_RGH
	con.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	con.roughness = 0.86
	con.metallic = 0.05

	var brk := StandardMaterial3D.new()
	brk.albedo_color = Color("#b8ada0")
	brk.albedo_texture = TEX_BRK_COL
	brk.normal_enabled = true
	brk.normal_texture = TEX_BRK_NRM
	brk.normal_scale = 0.50
	brk.ao_enabled = true
	brk.ao_texture = TEX_BRK_ARM
	brk.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	brk.roughness_texture = TEX_BRK_ARM
	brk.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	brk.roughness = 0.88

	var asp := StandardMaterial3D.new()
	asp.albedo_color = Color("#6a7372")
	asp.albedo_texture = TEX_ASP_COL
	asp.normal_enabled = true
	asp.normal_texture = TEX_ASP_NRM
	asp.normal_scale = 0.45
	asp.roughness_texture = TEX_ASP_RGH
	asp.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	asp.roughness = 0.82
	asp.metallic = 0.08

	var cop := StandardMaterial3D.new()
	cop.albedo_color = Color("#ac7949")
	cop.metallic = 0.64
	cop.roughness = 0.36
	cop.normal_enabled = true
	cop.normal_texture = TEX_MET_NRM
	cop.normal_scale = 0.25
	cop.roughness_texture = TEX_MET_RGH
	cop.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	var dmet := StandardMaterial3D.new()
	dmet.albedo_color = Color("#2d4447")
	dmet.metallic = 0.48
	dmet.roughness = 0.44
	dmet.normal_enabled = true
	dmet.normal_texture = TEX_MET_NRM
	dmet.normal_scale = 0.26
	dmet.roughness_texture = TEX_MET_RGH
	dmet.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	var teal := StandardMaterial3D.new()
	teal.albedo_color = Color("#39cad2")
	teal.roughness = 0.24
	teal.metallic = 0.15
	teal.emission_enabled = true
	teal.emission = Color("#39cad2")
	teal.emission_energy_multiplier = 0.95

	var fol := StandardMaterial3D.new()
	fol.albedo_color = Color("#466e5d")
	fol.roughness = 0.84
	fol.metallic = 0.02
	fol.normal_enabled = true
	fol.normal_texture = TEX_CON_NRM
	fol.normal_scale = 0.32

	var sky_bldg := StandardMaterial3D.new()
	sky_bldg.albedo_color = Color("#87928d")
	sky_bldg.albedo_texture = TEX_CON_COL
	sky_bldg.roughness = 0.88
	sky_bldg.metallic = 0.06

	materials = {
		"pavement": pav,
		"concrete": con,
		"brick": brk,
		"asphalt": asp,
		"copper": cop,
		"dark_metal": dmet,
		"teal": teal,
		"foliage": fol,
		"skyline": sky_bldg,
	}


func _get_st(bucket: Dictionary, mat_key: String) -> SurfaceTool:
	if not bucket.has(mat_key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(materials[mat_key])
		bucket[mat_key] = st
	return bucket[mat_key]


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uv_scale: float) -> int:
	var u_axis := (b - a)
	var u_len := u_axis.length()
	if u_len < 0.0001:
		return 0
	u_axis /= u_len
	var v_axis := n.cross(u_axis).normalized()
	var pts := [a, b, c, d]
	var uvs: Array[Vector2] = []
	for p: Vector3 in pts:
		uvs.append(Vector2(p.dot(u_axis) * uv_scale, p.dot(v_axis) * uv_scale))
	var cw_ok: bool = (c - a).cross(b - a).dot(n) >= 0.0
	var order: Array = [0, 1, 2, 0, 2, 3] if cw_ok else [0, 2, 1, 0, 3, 2]
	for idx in order:
		st.set_normal(n)
		st.set_uv(uvs[idx])
		st.add_vertex(pts[idx])
	return 2


func _record_solid(col_name: String, center: Vector3, sz: Vector3) -> void:
	if col_name.is_empty():
		return
	_solid_audit_boxes.append({
		"collider": col_name,
		"aabb": AABB(center - sz * 0.5, sz),
	})


func _add_box(bucket: Dictionary, mat_key: String, center: Vector3, sz: Vector3, uv_scale: float = 0.45, skip_bottom: bool = false, audit_col: String = "") -> int:
	_record_solid(audit_col, center, sz)
	var st := _get_st(bucket, mat_key)
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var p000 := center + Vector3(-hx, -hy, -hz)
	var p100 := center + Vector3(hx, -hy, -hz)
	var p110 := center + Vector3(hx, hy, -hz)
	var p010 := center + Vector3(-hx, hy, -hz)
	var p001 := center + Vector3(-hx, -hy, hz)
	var p101 := center + Vector3(hx, -hy, hz)
	var p111 := center + Vector3(hx, hy, hz)
	var p011 := center + Vector3(-hx, hy, hz)
	var tris := 0
	tris += _add_quad(st, p011, p111, p110, p010, Vector3.UP, uv_scale)
	if not skip_bottom:
		tris += _add_quad(st, p000, p100, p101, p001, Vector3.DOWN, uv_scale)
	tris += _add_quad(st, p001, p101, p111, p011, Vector3.BACK, uv_scale)
	tris += _add_quad(st, p100, p000, p010, p110, Vector3.FORWARD, uv_scale)
	tris += _add_quad(st, p101, p100, p110, p111, Vector3.RIGHT, uv_scale)
	tris += _add_quad(st, p000, p001, p011, p010, Vector3.LEFT, uv_scale)
	return tris


func _add_prism(bucket: Dictionary, mat_key: String, center: Vector3, top_r: float, bot_r: float, h: float, sides: int, uv_scale: float = 0.45, audit_col: String = "") -> int:
	var max_r := maxf(top_r, bot_r)
	_record_solid(audit_col, center, Vector3(max_r * 2.0, h, max_r * 2.0))
	var st := _get_st(bucket, mat_key)
	var y0 := center.y - h * 0.5
	var y1 := center.y + h * 0.5
	var tris := 0
	var top_c := Vector3(center.x, y1, center.z)
	for i in range(sides):
		var a0 := TAU * float(i) / float(sides) + PI / float(sides)
		var a1 := TAU * float(i + 1) / float(sides) + PI / float(sides)
		var b0 := Vector3(center.x + cos(a0) * bot_r, y0, center.z + sin(a0) * bot_r)
		var b1 := Vector3(center.x + cos(a1) * bot_r, y0, center.z + sin(a1) * bot_r)
		var t0 := Vector3(center.x + cos(a0) * top_r, y1, center.z + sin(a0) * top_r)
		var t1 := Vector3(center.x + cos(a1) * top_r, y1, center.z + sin(a1) * top_r)
		if (t0 - top_c).cross(t1 - top_c).dot(Vector3.UP) >= 0.0:
			st.set_normal(Vector3.UP); st.set_uv(Vector2(center.x * uv_scale, center.z * uv_scale)); st.add_vertex(top_c)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(t1.x * uv_scale, t1.z * uv_scale)); st.add_vertex(t1)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(t0.x * uv_scale, t0.z * uv_scale)); st.add_vertex(t0)
		else:
			st.set_normal(Vector3.UP); st.set_uv(Vector2(center.x * uv_scale, center.z * uv_scale)); st.add_vertex(top_c)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(t0.x * uv_scale, t0.z * uv_scale)); st.add_vertex(t0)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(t1.x * uv_scale, t1.z * uv_scale)); st.add_vertex(t1)
		tris += 1
		var out_dir := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5)).normalized()
		var n := (b1 - b0).cross(t0 - b0).normalized()
		if n.dot(out_dir) < 0.0:
			n = -n
		tris += _add_quad(st, b0, b1, t1, t0, n, uv_scale)
	return tris


func _commit_bucket(bucket: Dictionary, node_name: String) -> MeshInstance3D:
	var combined := ArrayMesh.new()
	var keys := bucket.keys()
	keys.sort()
	for k: String in keys:
		var st: SurfaceTool = bucket[k]
		st.generate_tangents()
		st.commit(combined)
		surface_count += 1
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = combined
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _mesh_tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var total := 0
	for s in range(mesh.get_surface_count()):
		var a := mesh.surface_get_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			total += idx.size() / 3
		else:
			total += a[Mesh.ARRAY_VERTEX].size() / 3
	return total


func _mesh_verts(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var total := 0
	for s in range(mesh.get_surface_count()):
		var a := mesh.surface_get_arrays(s)
		total += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total


func build_plaza(cover_pillars: Array[Vector3], relay_pos: Vector3, citizen_pos: Vector3) -> void:
	name = "AlbaPlazaArt"
	_make_shared_materials()
	base_triangles = 0
	detail_triangles = 0
	relay_triangles = 0
	base_vertices = 0
	detail_vertices = 0
	relay_vertices = 0
	surface_count = 0
	_relay_mesh_nodes.clear()
	_solid_audit_boxes.clear()

	# 1. Courtyard stone pavement slab + architectural border apron (flush with FloorCol)
	base_triangles += _add_box(_base_tools, "pavement", Vector3(0.0, -0.20, 0.4), Vector3(24.0, 0.40, 26.0), 0.34, true)
	base_triangles += _add_box(_base_tools, "asphalt", Vector3(0.0, 0.008, -11.45), Vector3(22.2, 0.016, 0.90), 0.5, true)
	base_triangles += _add_box(_base_tools, "asphalt", Vector3(0.0, 0.008, 12.25), Vector3(22.2, 0.016, 0.90), 0.5, true)
	base_triangles += _add_box(_base_tools, "asphalt", Vector3(-10.65, 0.008, 0.4), Vector3(0.90, 0.016, 22.8), 0.5, true)
	base_triangles += _add_box(_base_tools, "asphalt", Vector3(10.65, 0.008, 0.4), Vector3(0.90, 0.016, 22.8), 0.5, true)

	# 2. Central octagonal stone & copper medallion (all walkable inlays in base batch so floor height is LOD-invariant)
	base_triangles += _add_prism(_base_tools, "asphalt", Vector3(0.0, 0.009, -0.6), 6.55, 6.70, 0.018, 8, 0.38)
	base_triangles += _add_prism(_base_tools, "pavement", Vector3(0.0, 0.019, -0.6), 5.85, 5.95, 0.014, 8, 0.42)
	base_triangles += _add_prism(_base_tools, "copper", Vector3(0.0, 0.029, -0.6), 3.38, 3.45, 0.012, 8, 0.6)
	base_triangles += _add_prism(_base_tools, "concrete", Vector3(0.0, 0.036, -0.6), 3.10, 3.16, 0.012, 8, 0.5)

	# 3. Approach walkway with copper curb trims (meets octagonal medallion flush at z=5.85)
	base_triangles += _add_box(_base_tools, "asphalt", Vector3(0.0, 0.008, 9.05), Vector3(2.35, 0.016, 6.4), 0.48, true)
	base_triangles += _add_box(_base_tools, "copper", Vector3(0.0, 0.017, 9.05), Vector3(0.54, 0.010, 6.2), 0.65, true)
	detail_triangles += _add_box(_detail_tools, "copper", Vector3(-1.18, 0.018, 9.05), Vector3(0.10, 0.016, 6.4), 0.8, true)
	detail_triangles += _add_box(_detail_tools, "copper", Vector3(1.18, 0.018, 9.05), Vector3(0.10, 0.016, 6.4), 0.8, true)

	# 4. Perimeter Alba parapets — strictly enclosed inside original Wall*Col boxes (thickness <= 0.68 vs 0.70)
	var wall_specs := [
		["WallNorthCol", Vector3(0.0, 0.46, -12.25), Vector3(24.0, 0.92, 0.66), true],
		["WallSouthCol", Vector3(0.0, 0.28, 13.05), Vector3(24.0, 0.56, 0.66), true],
		["WallWestCol", Vector3(-11.45, 0.40, 0.4), Vector3(0.66, 0.80, 26.0), false],
		["WallEastCol", Vector3(11.45, 0.40, 0.4), Vector3(0.66, 0.80, 26.0), false],
	]
	for ws: Array in wall_specs:
		var cname: String = str(ws[0])
		var wp: Vector3 = ws[1]
		var wsz: Vector3 = ws[2]
		var horiz: bool = bool(ws[3])
		var h_low := wsz.y * 0.42
		base_triangles += _add_box(_base_tools, "brick", Vector3(wp.x, h_low * 0.5, wp.z), Vector3(wsz.x, h_low, wsz.z), 0.55, true, cname)
		var h_up := wsz.y - h_low
		var upper_sz := Vector3(wsz.x if horiz else 0.54, h_up, 0.54 if horiz else wsz.z)
		base_triangles += _add_box(_base_tools, "concrete", Vector3(wp.x, h_low + h_up * 0.5, wp.z), upper_sz, 0.48, true, cname)
		var cap_sz := Vector3(wsz.x if horiz else 0.68, 0.08, 0.68 if horiz else wsz.z)
		detail_triangles += _add_box(_detail_tools, "dark_metal", Vector3(wp.x, wsz.y + 0.04, wp.z), cap_sz, 0.6, true, cname)

	# Rhythmic parapet pilasters & glowing civic bollards strictly inside WallWestCol / WallEastCol (<= 0.68 wide)
	for z_p: float in [-8.6, -2.6, 3.4, 9.4]:
		for sx: float in [-1.0, 1.0]:
			var px := sx * 11.45
			var cname := "WallWestCol" if sx < 0.0 else "WallEastCol"
			base_triangles += _add_box(_base_tools, "concrete", Vector3(px, 0.56, z_p), Vector3(0.66, 1.12, 0.86), 0.5, true, cname)
			detail_triangles += _add_box(_detail_tools, "copper", Vector3(px, 1.15, z_p), Vector3(0.68, 0.08, 0.90), 0.7, true, cname)
			detail_triangles += _add_box(_detail_tools, "teal", Vector3(px - sx * 0.31, 0.92, z_p), Vector3(0.05, 0.22, 0.34), 1.0, true, cname)

	# 5. Four sculpted Alba Cover Monoliths — strictly enclosed inside PillarCol0..3 (1.45 x 2.35 x 1.45)
	for i in range(cover_pillars.size()):
		var cp: Vector3 = cover_pillars[i]
		var cname := "PillarCol%d" % i
		# Stepped brick base plinth (1.44 <= 1.45)
		base_triangles += _add_box(_base_tools, "brick", cp + Vector3(0.0, 0.21, 0.0), Vector3(1.44, 0.42, 1.44), 0.6, true, cname)
		# Recessed concrete monolith shaft (1.32) for real architectural relief inside collider
		base_triangles += _add_box(_base_tools, "concrete", cp + Vector3(0.0, 1.32, 0.0), Vector3(1.32, 1.66, 1.32), 0.52, true, cname)
		# Stepped architectural cap (y = 2.15..2.35, width 1.44 <= 1.45)
		base_triangles += _add_box(_base_tools, "dark_metal", cp + Vector3(0.0, 2.22, 0.0), Vector3(1.44, 0.14, 1.44), 0.6, true, cname)
		detail_triangles += _add_box(_detail_tools, "concrete", cp + Vector3(0.0, 2.32, 0.0), Vector3(1.20, 0.06, 1.20), 0.6, true, cname)
		# Double copper architectural cornice bands (1.44 <= 1.45)
		detail_triangles += _add_box(_detail_tools, "copper", cp + Vector3(0.0, 0.455, 0.0), Vector3(1.44, 0.07, 1.44), 0.7, true, cname)
		detail_triangles += _add_box(_detail_tools, "copper", cp + Vector3(0.0, 1.56, 0.0), Vector3(1.42, 0.10, 1.42), 0.7, true, cname)
		# 4 corner dark-metal chamfer pilasters (0.62 + 0.09 = 0.71 <= 0.725) + 2 teal conduits (0.675 + 0.02 = 0.695 <= 0.725)
		for cx: float in [-0.62, 0.62]:
			for cz: float in [-0.62, 0.62]:
				detail_triangles += _add_box(_detail_tools, "dark_metal", cp + Vector3(cx, 1.32, cz), Vector3(0.18, 1.66, 0.18), 0.8, true, cname)
		detail_triangles += _add_box(_detail_tools, "teal", cp + Vector3(0.0, 1.12, 0.675), Vector3(0.14, 0.82, 0.04), 1.0, true, cname)
		detail_triangles += _add_box(_detail_tools, "teal", cp + Vector3(0.0, 1.12, -0.675), Vector3(0.14, 0.82, 0.04), 1.0, true, cname)

	# 6. North Monumental Alba Arch — columns strictly inside NorthArchColL/RCol (0.95 x 4.60 x 0.95 at ±4.2, -10.8)
	for side: float in [-1.0, 1.0]:
		var ax := side * 4.2
		var cname := "NorthArchColLCol" if side < 0.0 else "NorthArchColRCol"
		base_triangles += _add_box(_base_tools, "brick", Vector3(ax, 0.39, -10.8), Vector3(0.94, 0.78, 0.94), 0.55, true, cname)
		base_triangles += _add_box(_base_tools, "concrete", Vector3(ax, 2.48, -10.8), Vector3(0.82, 3.24, 0.82), 0.45, true, cname)
		detail_triangles += _add_box(_detail_tools, "dark_metal", Vector3(ax, 4.20, -10.8), Vector3(0.94, 0.20, 0.94), 0.6, true, cname)
		detail_triangles += _add_box(_detail_tools, "copper", Vector3(ax, 0.82, -10.8), Vector3(0.94, 0.08, 0.94), 0.7, true, cname)
		detail_triangles += _add_box(_detail_tools, "teal", Vector3(ax, 2.48, -10.375), Vector3(0.12, 2.55, 0.04), 1.0, true, cname)
	# Overhead lintel (y = 4.30..5.10, well above playable height)
	base_triangles += _add_box(_base_tools, "concrete", Vector3(0.0, 4.66, -10.8), Vector3(9.4, 0.66, 1.06), 0.42, true)
	detail_triangles += _add_box(_detail_tools, "copper", Vector3(0.0, 4.31, -10.8), Vector3(9.6, 0.12, 1.12), 0.65, true)
	detail_triangles += _add_box(_detail_tools, "dark_metal", Vector3(0.0, 5.05, -10.8), Vector3(9.6, 0.14, 1.16), 0.65, true)
	# Flanking low crest aligned strictly on WallNorthCol (z = -12.25)
	for side: float in [-1.0, 1.0]:
		detail_triangles += _add_box(_detail_tools, "concrete", Vector3(side * 7.8, 1.24, -12.25), Vector3(5.6, 0.48, 0.54), 0.5, true, "WallNorthCol")

	# 7. Exterior Alba Planters & Stylized Shrubs (strictly outside ARENA_BOUNDS, 0 collision)
	var planter_spots := [
		Vector3(-13.2, 0.0, -7.2), Vector3(13.2, 0.0, -7.2),
		Vector3(-13.2, 0.0, 5.6), Vector3(13.2, 0.0, 5.6),
		Vector3(-8.4, 0.0, -13.6), Vector3(8.4, 0.0, -13.6),
	]
	for ps: Vector3 in planter_spots:
		base_triangles += _add_box(_base_tools, "brick", ps + Vector3(0.0, 0.36, 0.0), Vector3(2.2, 0.72, 2.2), 0.6, true)
		detail_triangles += _add_box(_detail_tools, "copper", ps + Vector3(0.0, 0.75, 0.0), Vector3(2.32, 0.08, 2.32), 0.7, true)
		detail_triangles += _add_prism(_detail_tools, "foliage", ps + Vector3(0.0, 1.38, 0.0), 0.45, 0.92, 1.18, 7, 0.8)
		detail_triangles += _add_prism(_detail_tools, "foliage", ps + Vector3(0.45, 1.08, 0.25), 0.32, 0.62, 0.68, 6, 0.8)

	# 8. Distant Alba District Skyline Backdrop (framed wide & low so North Arch shines cleanly)
	var skyline := [
		[Vector3(-30.0, 2.4, -36.0), Vector3(11.0, 8.0, 7.0)],
		[Vector3(-17.5, 1.4, -40.0), Vector3(9.5, 6.0, 6.5)],
		[Vector3(17.5, 1.6, -40.0), Vector3(9.5, 6.4, 6.5)],
		[Vector3(30.0, 2.6, -35.0), Vector3(11.0, 8.4, 7.5)],
		[Vector3(-32.0, 1.8, -8.0), Vector3(8.0, 6.8, 13.0)],
		[Vector3(32.0, 2.0, -7.0), Vector3(8.0, 7.2, 13.0)],
		[Vector3(-30.0, 1.2, 16.0), Vector3(9.0, 5.6, 9.0)],
		[Vector3(30.0, 1.4, 16.0), Vector3(9.0, 6.0, 9.0)],
	]
	for sb: Array in skyline:
		var sp: Vector3 = sb[0]
		var ssz: Vector3 = sb[1]
		base_triangles += _add_box(_base_tools, "skyline", sp, ssz, 0.14, true)
		detail_triangles += _add_box(_detail_tools, "copper", Vector3(sp.x, sp.y + ssz.y * 0.5 + 0.16, sp.z), Vector3(ssz.x + 0.25, 0.32, ssz.z + 0.25), 0.2, true)
	base_triangles += _add_box(_base_tools, "concrete", Vector3(0.0, -1.65, -4.0), Vector3(110.0, 0.6, 110.0), 0.08, true)

	# 9. Elian's Diagnostic Console — strictly inside DiagnosticPedestalCol (0.58 x 1.25 x 0.46)
	var ped_p := citizen_pos + Vector3(-1.35, 0.0, 0.0)
	base_triangles += _add_box(_base_tools, "dark_metal", ped_p + Vector3(0.0, 0.09, 0.0), Vector3(0.56, 0.18, 0.44), 0.8, true, "DiagnosticPedestalCol")
	base_triangles += _add_box(_base_tools, "dark_metal", ped_p + Vector3(0.0, 0.53, 0.0), Vector3(0.42, 0.70, 0.30), 0.8, true, "DiagnosticPedestalCol")
	detail_triangles += _add_box(_detail_tools, "copper", ped_p + Vector3(0.0, 0.91, 0.0), Vector3(0.54, 0.06, 0.42), 0.9, true, "DiagnosticPedestalCol")
	var scr_m := BoxMesh.new()
	scr_m.size = Vector3(0.44, 0.22, 0.04)
	var scr_mi := MeshInstance3D.new()
	scr_mi.name = "DiagnosticScreen"
	scr_mi.mesh = scr_m
	scr_mi.material_override = materials["teal"]
	scr_mi.position = ped_p + Vector3(0.0, 1.06, 0.04)
	scr_mi.rotation = Vector3(-0.35, 0.0, 0.0)
	scr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scr_mi)
	_record_solid("DiagnosticPedestalCol", ped_p + Vector3(0.0, 1.06, 0.04), Vector3(0.44, 0.24, 0.14))
	relay_triangles += _mesh_tris(scr_m)
	relay_vertices += _mesh_verts(scr_m)
	surface_count += 1

	# Commit static batched meshes
	base_batch_node = _commit_bucket(_base_tools, "PlazaBaseBatch")
	detail_batch_node = _commit_bucket(_detail_tools, "PlazaDetailBatch")
	base_vertices = _mesh_verts(base_batch_node.mesh)
	detail_vertices = _mesh_verts(detail_batch_node.mesh)
	_build_walkable_floor_cache()

	# 10. North Arch Civic Plaque Sign
	var sign_lbl := Label3D.new()
	sign_lbl.name = "PlazaSign"
	sign_lbl.text = "PLAZUELA DEL RELÉ DE ALBA"
	sign_lbl.position = Vector3(0.0, 4.66, -10.22)
	sign_lbl.font_size = 46
	sign_lbl.pixel_size = 0.0068
	sign_lbl.outline_size = 3
	sign_lbl.outline_modulate = Color("#eef2ea")
	sign_lbl.modulate = Color("#1b2e33")
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sign_lbl)

	# 11. Hero Centerpiece: Alba Relay Pylon — 100% strictly enclosed inside RelayCol (1.50 x 2.80 x 1.50)
	_build_hero_relay(relay_pos)


func _build_hero_relay(relay_pos: Vector3) -> void:
	relay_core_mat = StandardMaterial3D.new()
	relay_core_mat.albedo_color = Color("#f08c3a")
	relay_core_mat.roughness = 0.18
	relay_core_mat.metallic = 0.12
	relay_core_mat.emission_enabled = true
	relay_core_mat.emission = Color("#f08c3a")
	relay_core_mat.emission_energy_multiplier = 1.45

	relay_ring_mat = StandardMaterial3D.new()
	relay_ring_mat.albedo_color = Color("#b56cff")
	relay_ring_mat.roughness = 0.18
	relay_ring_mat.metallic = 0.15
	relay_ring_mat.emission_enabled = true
	relay_ring_mat.emission = Color("#b56cff")
	relay_ring_mat.emission_energy_multiplier = 1.65

	# All solid relay tiers strictly within ±0.74 m XZ and [0.0, 2.76] m Y (inside RelayCol 1.50 x 2.80 x 1.50)
	var r_bucket: Dictionary = {}
	relay_triangles += _add_prism(r_bucket, "dark_metal", relay_pos + Vector3(0.0, 0.12, 0.0), 0.69, 0.74, 0.24, 8, 0.55, "RelayCol")
	relay_triangles += _add_prism(r_bucket, "concrete", relay_pos + Vector3(0.0, 0.33, 0.0), 0.57, 0.64, 0.18, 8, 0.65, "RelayCol")
	relay_triangles += _add_prism(r_bucket, "copper", relay_pos + Vector3(0.0, 0.47, 0.0), 0.46, 0.52, 0.10, 8, 0.8, "RelayCol")
	relay_triangles += _add_prism(r_bucket, "dark_metal", relay_pos + Vector3(0.0, 0.76, 0.0), 0.34, 0.44, 0.48, 8, 0.8, "RelayCol")
	relay_triangles += _add_prism(r_bucket, "dark_metal", relay_pos + Vector3(0.0, 2.34, 0.0), 0.42, 0.34, 0.32, 8, 0.8, "RelayCol")
	relay_triangles += _add_prism(r_bucket, "copper", relay_pos + Vector3(0.0, 2.63, 0.0), 0.08, 0.26, 0.26, 8, 0.9, "RelayCol")
	for i in range(4):
		var a := float(i) * PI * 0.5 + PI * 0.25
		var rx := cos(a) * 0.41
		var rz := sin(a) * 0.41
		relay_triangles += _add_box(r_bucket, "copper", relay_pos + Vector3(rx, 1.62, rz), Vector3(0.10, 1.44, 0.10), 0.9, false, "RelayCol")
	var relay_struct := _commit_bucket(r_bucket, "AlbaRelayStructure")
	_relay_mesh_nodes.append(relay_struct)
	relay_vertices += _mesh_verts(relay_struct.mesh)

	# Glowing hexagonal crystal core floating cleanly inside the open bay
	var core_m := CylinderMesh.new()
	core_m.top_radius = 0.22
	core_m.bottom_radius = 0.22
	core_m.height = 0.98
	core_m.radial_segments = 6
	core_m.rings = 1
	var core_mi := MeshInstance3D.new()
	core_mi.name = "RelayCore"
	core_mi.mesh = core_m
	core_mi.material_override = relay_core_mat
	core_mi.position = relay_pos + Vector3(0.0, 1.62, 0.0)
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core_mi)
	_relay_mesh_nodes.append(core_mi)
	_record_solid("RelayCol", core_mi.position, Vector3(0.44, 0.98, 0.44))
	relay_triangles += _mesh_tris(core_m)
	relay_vertices += _mesh_verts(core_m)
	surface_count += 1

	# Outer & inner counter-rotating resonance rings (strictly within ±0.72 m XZ and <= 2.66 m Y)
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.60
	ring_m.outer_radius = 0.71
	ring_m.rings = 14
	ring_m.ring_segments = 6
	relay_ring_outer = MeshInstance3D.new()
	relay_ring_outer.name = "RelayRing"
	relay_ring_outer.mesh = ring_m
	relay_ring_outer.material_override = relay_ring_mat
	relay_ring_outer.position = relay_pos + Vector3(0.0, 2.48, 0.0)
	relay_ring_outer.rotation = Vector3(0.14, 0.0, 0.0)
	relay_ring_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(relay_ring_outer)
	_relay_mesh_nodes.append(relay_ring_outer)
	relay_triangles += _mesh_tris(ring_m)
	relay_vertices += _mesh_verts(ring_m)
	surface_count += 1

	var ring_in := TorusMesh.new()
	ring_in.inner_radius = 0.43
	ring_in.outer_radius = 0.50
	ring_in.rings = 12
	ring_in.ring_segments = 6
	relay_ring_inner = MeshInstance3D.new()
	relay_ring_inner.name = "RelayRingInner"
	relay_ring_inner.mesh = ring_in
	relay_ring_inner.material_override = relay_core_mat
	relay_ring_inner.position = relay_pos + Vector3(0.0, 2.48, 0.0)
	relay_ring_inner.rotation = Vector3(-0.20, 0.0, 0.16)
	relay_ring_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(relay_ring_inner)
	_relay_mesh_nodes.append(relay_ring_inner)
	relay_triangles += _mesh_tris(ring_in)
	relay_vertices += _mesh_verts(ring_in)
	surface_count += 1


func _collect_floor_tris_from_mesh(mesh: Mesh, is_detail: bool, out_list: Array) -> void:
	if mesh == null:
		return
	for s in range(mesh.get_surface_count()):
		var arr: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var idx = arr[Mesh.ARRAY_INDEX]
		var has_idx: bool = (idx != null and idx.size() > 0)
		var tri_count: int = (idx.size() / 3) if has_idx else (verts.size() / 3)
		for t in range(tri_count):
			var i0: int = idx[t * 3] if has_idx else (t * 3)
			var i1: int = idx[t * 3 + 1] if has_idx else (t * 3 + 1)
			var i2: int = idx[t * 3 + 2] if has_idx else (t * 3 + 2)
			var v0: Vector3 = verts[i0]
			var v1: Vector3 = verts[i1]
			var v2: Vector3 = verts[i2]
			var max_y := maxf(v0.y, maxf(v1.y, v2.y))
			var min_y := minf(v0.y, minf(v1.y, v2.y))
			if max_y > 0.15 or min_y < -0.05:
				continue
			var n := (v1 - v0).cross(v2 - v0)
			var n_len := n.length()
			if n_len < 1e-6 or absf(n.y / n_len) < 0.70:
				continue
			out_list.append([max_y, v0, v1, v2, 1 if is_detail else 0])


func _exact_hit_tri_local(origin: Vector3, ti: int) -> float:
	## Exact Geometry3D vertical ray intersection with zero artificial tolerance expansion.
	var v0: Vector3 = _tri_v0[ti]
	var v1: Vector3 = _tri_v1[ti]
	var v2: Vector3 = _tri_v2[ti]
	var hit = Geometry3D.ray_intersects_triangle(origin, Vector3.DOWN, v0, v1, v2)
	if hit == null:
		hit = Geometry3D.ray_intersects_triangle(origin, Vector3.DOWN, v0, v2, v1)
	if hit != null:
		return (hit as Vector3).y
	return -INF


func _raycast_local_cell_tris(lx: float, lz: float, cell_tris: PackedInt32Array, show_detail: bool, ray_top_y: float) -> float:
	var origin := Vector3(lx, ray_top_y, lz)
	var best_y: float = -INF
	for ti: int in cell_tris:
		if _tri_is_detail[ti] != 0 and not show_detail:
			continue
		# Triangles are sorted by max_y descending: once max_y <= best_y, no higher hit is possible
		if _tri_max_y[ti] <= best_y:
			break
		if lx < _tri_min_x[ti] or lx > _tri_max_x[ti] or lz < _tri_min_z[ti] or lz > _tri_max_z[ti]:
			continue
		var hy: float = _exact_hit_tri_local(origin, ti)
		if hy > best_y:
			best_y = hy
	return best_y if is_finite(best_y) else 0.0


func _clip_poly_halfplane(poly: Array[Vector2], axis: int, bound: float, keep_ge: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n: int = poly.size()
	if n == 0:
		return out
	for i in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var va: float = a.x if axis == 0 else a.y
		var vb: float = b.x if axis == 0 else b.y
		var in_a: bool = (va >= bound) if keep_ge else (va <= bound)
		var in_b: bool = (vb >= bound) if keep_ge else (vb <= bound)
		if in_a:
			out.append(a)
			if not in_b:
				var t: float = (bound - va) / (vb - va)
				out.append(a.lerp(b, t))
		elif in_b:
			var t: float = (bound - va) / (vb - va)
			out.append(a.lerp(b, t))
	return out


func _clip_tri_area_in_rect(ti: int, x0: float, z0: float, x1: float, z1: float) -> float:
	## Exact 2D area of triangle ti intersected with [x0, x1] x [z0, z1] via Sutherland-Hodgman clipping.
	var poly: Array[Vector2] = [
		Vector2(_tri_v0[ti].x, _tri_v0[ti].z),
		Vector2(_tri_v1[ti].x, _tri_v1[ti].z),
		Vector2(_tri_v2[ti].x, _tri_v2[ti].z),
	]
	poly = _clip_poly_halfplane(poly, 0, x0, true)
	poly = _clip_poly_halfplane(poly, 0, x1, false)
	poly = _clip_poly_halfplane(poly, 1, z0, true)
	poly = _clip_poly_halfplane(poly, 1, z1, false)
	var m: int = poly.size()
	if m < 3:
		return 0.0
	var area2: float = 0.0
	for i in range(m):
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % m]
		area2 += p.x * q.y - q.x * p.y
	return absf(area2) * 0.5


func _tri_sep_axis(a0: Vector2, a1: Vector2, a2: Vector2, b0: Vector2, b1: Vector2, b2: Vector2) -> bool:
	var edges := [[a0, a1, a2], [a1, a2, a0], [a2, a0, a1]]
	for e: Array in edges:
		var p0: Vector2 = e[0]
		var p1: Vector2 = e[1]
		var p2: Vector2 = e[2]
		var d: Vector2 = p1 - p0
		var n := Vector2(-d.y, d.x)
		if n.length_squared() < 1e-12:
			continue
		if (p2 - p0).dot(n) > 0.0:
			n = -n
		if (b0 - p0).dot(n) >= -1e-7 and (b1 - p0).dot(n) >= -1e-7 and (b2 - p0).dot(n) >= -1e-7:
			return true
	return false


func _tris_overlap_2d_interior(ti: int, tj: int) -> bool:
	var a0 := Vector2(_tri_v0[ti].x, _tri_v0[ti].z)
	var a1 := Vector2(_tri_v1[ti].x, _tri_v1[ti].z)
	var a2 := Vector2(_tri_v2[ti].x, _tri_v2[ti].z)
	var b0 := Vector2(_tri_v0[tj].x, _tri_v0[tj].z)
	var b1 := Vector2(_tri_v1[tj].x, _tri_v1[tj].z)
	var b2 := Vector2(_tri_v2[tj].x, _tri_v2[tj].z)
	if _tri_sep_axis(a0, a1, a2, b0, b1, b2):
		return false
	if _tri_sep_axis(b0, b1, b2, a0, a1, a2):
		return false
	return true


func _compute_uniform_cell_height(x0: float, z0: float, cell_tris: PackedInt32Array, show_detail: bool) -> float:
	## Airtight mathematical uniformity proof (zero false positives):
	## Marks a 1x1 m cell uniform at constant height h ONLY when:
	##   1) No visible triangle overlapping the cell has max_y > h + 1e-6, AND
	##   2) Either a pairwise-disjoint set S of flat horizontal triangles at y == h covers
	##      100% of the padded cell [x0-1mm, x1+1mm] x [z0-1mm, z1+1mm] (proven by exact
	##      Sutherland-Hodgman clipped area sum == area(C_pad) + all 4 corners hitting S),
	##      OR ALL overlapping visible triangles are flat at y == 0 inside the main courtyard slab.
	var x1 := x0 + 1.0
	var z1 := z0 + 1.0
	var max_cell_y: float = -INF
	var min_cell_y: float = INF
	for ti: int in cell_tris:
		if _tri_is_detail[ti] != 0 and not show_detail:
			continue
		var ty: float = _tri_max_y[ti]
		if ty > max_cell_y:
			max_cell_y = ty
		var tmin: float = minf(_tri_v0[ti].y, minf(_tri_v1[ti].y, _tri_v2[ti].y))
		if tmin < min_cell_y:
			min_cell_y = tmin
	if not is_finite(max_cell_y):
		return 0.0

	# Collect flat horizontal triangles at max_cell_y that actually intersect the padded cell
	var m := 0.001
	var px0 := x0 - m
	var pz0 := z0 - m
	var px1 := x1 + m
	var pz1 := z1 + m
	var pad_area := (px1 - px0) * (pz1 - pz0)
	var top_tris: Array[int] = []
	var area_sum: float = 0.0
	for ti: int in cell_tris:
		if _tri_is_detail[ti] != 0 and not show_detail:
			continue
		var v0: Vector3 = _tri_v0[ti]
		var v1: Vector3 = _tri_v1[ti]
		var v2: Vector3 = _tri_v2[ti]
		if absf(v0.y - max_cell_y) <= 1e-5 and absf(v1.y - max_cell_y) <= 1e-5 and absf(v2.y - max_cell_y) <= 1e-5:
			var a: float = _clip_tri_area_in_rect(ti, px0, pz0, px1, pz1)
			if a > 1e-9:
				top_tris.append(ti)
				area_sum += a

	if not top_tris.is_empty() and area_sum >= pad_area - 1e-5:
		# Verify pairwise disjointness of top_tris (no interior overlap that could inflate area_sum)
		var disjoint := true
		var tn: int = top_tris.size()
		for i in range(tn):
			for j in range(i + 1, tn):
				if _tris_overlap_2d_interior(top_tris[i], top_tris[j]):
					disjoint = false
					break
			if not disjoint:
				break
		if disjoint:
			var corners_ok := true
			for pt: Vector2 in [Vector2(px0, pz0), Vector2(px1, pz0), Vector2(px0, pz1), Vector2(px1, pz1)]:
				var hit_any := false
				for ti: int in top_tris:
					if _exact_hit_tri_local(Vector3(pt.x, 1.0, pt.y), ti) > -100.0:
						hit_any = true
						break
				if not hit_any:
					corners_ok = false
					break
			if corners_ok:
				return max_cell_y

	# Otherwise, ONLY allow uniform fast-path if ALL triangles in the cell share identical flat y == 0
	# AND the cell sits strictly inside the main courtyard slab ([-11.98, +11.98] x [-12.58, +13.38])
	if absf(max_cell_y - min_cell_y) <= 1e-5 and absf(max_cell_y) <= 1e-5:
		if x0 >= -11.98 and x1 <= 11.98 and z0 >= -12.58 and z1 <= 13.38:
			return 0.0
	return FLOOR_NON_UNIFORM


func _build_walkable_floor_cache() -> void:
	var raw_tris: Array = []
	if is_instance_valid(base_batch_node):
		_collect_floor_tris_from_mesh(base_batch_node.mesh, false, raw_tris)
	if is_instance_valid(detail_batch_node):
		_collect_floor_tris_from_mesh(detail_batch_node.mesh, true, raw_tris)
	# Sort once by max_y descending so first valid hit in any cell is the highest visible surface
	raw_tris.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))

	var n := raw_tris.size()
	_tri_v0.resize(n)
	_tri_v1.resize(n)
	_tri_v2.resize(n)
	_tri_min_x.resize(n)
	_tri_max_x.resize(n)
	_tri_min_z.resize(n)
	_tri_max_z.resize(n)
	_tri_max_y.resize(n)
	_tri_is_detail.resize(n)
	for i in range(n):
		var item: Array = raw_tris[i]
		var v0: Vector3 = item[1]
		var v1: Vector3 = item[2]
		var v2: Vector3 = item[3]
		_tri_v0[i] = v0
		_tri_v1[i] = v1
		_tri_v2[i] = v2
		_tri_min_x[i] = minf(v0.x, minf(v1.x, v2.x)) - 0.002
		_tri_max_x[i] = maxf(v0.x, maxf(v1.x, v2.x)) + 0.002
		_tri_min_z[i] = minf(v0.z, minf(v1.z, v2.z)) - 0.002
		_tri_max_z[i] = maxf(v0.z, maxf(v1.z, v2.z)) + 0.002
		_tri_max_y[i] = float(item[0])
		_tri_is_detail[i] = int(item[4])

	# Build 25x28 XZ spatial grid (1.0 m cells) with exact triangle-cell intersection + airtight uniform lookup
	var total_cells := FLOOR_GRID_COLS * FLOOR_GRID_ROWS
	_grid_cells.resize(total_cells)
	_grid_uniform_y_base.resize(total_cells)
	_grid_uniform_y_detail.resize(total_cells)
	_grid_max_y_base.resize(total_cells)
	_grid_max_y_detail.resize(total_cells)
	for cz in range(FLOOR_GRID_ROWS):
		var z0 := FLOOR_GRID_MIN_Z + float(cz)
		var z1 := z0 + 1.0
		for cx in range(FLOOR_GRID_COLS):
			var x0 := FLOOR_GRID_MIN_X + float(cx)
			var x1 := x0 + 1.0
			var cell_list: Array[int] = []
			var my_base: float = 0.0
			var my_detail: float = 0.0
			for ti in range(n):
				if _tri_max_x[ti] < x0 or _tri_min_x[ti] > x1 or _tri_max_z[ti] < z0 or _tri_min_z[ti] > z1:
					continue
				if _clip_tri_area_in_rect(ti, x0 - 0.002, z0 - 0.002, x1 + 0.002, z1 + 0.002) <= 0.0:
					continue
				cell_list.append(ti)
				var ty: float = _tri_max_y[ti]
				if ty > my_detail:
					my_detail = ty
				if _tri_is_detail[ti] == 0 and ty > my_base:
					my_base = ty
			var packed := PackedInt32Array(cell_list)
			var ci := cz * FLOOR_GRID_COLS + cx
			_grid_cells[ci] = packed
			_grid_uniform_y_base[ci] = _compute_uniform_cell_height(x0, z0, packed, false)
			_grid_uniform_y_detail[ci] = _compute_uniform_cell_height(x0, z0, packed, true)
			_grid_max_y_base[ci] = my_base
			_grid_max_y_detail[ci] = my_detail


func get_floor_state_key() -> int:
	## Live visibility key of walkable floor geometry so rig grounding caches invalidate
	## immediately on ANY detail toggle (OFF->ON or ON->OFF), even when actors stand still.
	return 1 if (is_instance_valid(detail_batch_node) and detail_batch_node.visible) else 0


func get_uniform_floor_y_for_aabb(min_x: float, max_x: float, min_z: float, max_z: float) -> float:
	## Exact O(1) region query: returns the constant world floor Y if EVERY 1x1 m cell
	## overlapping [min_x, max_x] x [min_z, max_z] is mathematically proven uniform at the
	## exact same height; otherwise returns FLOOR_NON_UNIFORM so caller raycasts exact vertices.
	var gt: Transform3D = global_transform
	if gt.basis != Basis.IDENTITY:
		return FLOOR_NON_UNIFORM
	var show_detail: bool = is_instance_valid(detail_batch_node) and detail_batch_node.visible
	var ox: float = gt.origin.x
	var oz: float = gt.origin.z
	var cx0: int = int(floorf((min_x - ox) - FLOOR_GRID_MIN_X))
	var cx1: int = int(floorf((max_x - ox) - FLOOR_GRID_MIN_X))
	var cz0: int = int(floorf((min_z - oz) - FLOOR_GRID_MIN_Z))
	var cz1: int = int(floorf((max_z - oz) - FLOOR_GRID_MIN_Z))
	if cx0 < 0 or cx1 >= FLOOR_GRID_COLS or cz0 < 0 or cz1 >= FLOOR_GRID_ROWS:
		return FLOOR_NON_UNIFORM
	var arr: PackedFloat32Array = _grid_uniform_y_detail if show_detail else _grid_uniform_y_base
	var first_y: float = FLOOR_NON_UNIFORM
	for cz in range(cz0, cz1 + 1):
		var row_off: int = cz * FLOOR_GRID_COLS
		for cx in range(cx0, cx1 + 1):
			var uy: float = arr[row_off + cx]
			if uy <= FLOOR_NON_UNIFORM + 1.0:
				return FLOOR_NON_UNIFORM
			if first_y <= FLOOR_NON_UNIFORM + 1.0:
				first_y = uy
			elif absf(uy - first_y) > 1e-5:
				return FLOOR_NON_UNIFORM
	return gt.origin.y + first_y


func get_cell_max_floor_y(world_pos: Vector3) -> float:
	## Exact mathematical upper bound on raycast_visible_floor_y(world_pos) for branch pruning.
	## Precondition: the plaza is horizontal and fixed (global_transform.basis == Basis.IDENTITY).
	## For any rotated/tilted/scaled or out-of-grid transform, returns INF so callers never prune
	## and always fall back to exact vertical raycasts.
	var gt: Transform3D = global_transform
	if gt.basis != Basis.IDENTITY:
		return INF
	var cx: int = int(floorf((world_pos.x - gt.origin.x) - FLOOR_GRID_MIN_X))
	var cz: int = int(floorf((world_pos.z - gt.origin.z) - FLOOR_GRID_MIN_Z))
	if cx < 0 or cx >= FLOOR_GRID_COLS or cz < 0 or cz >= FLOOR_GRID_ROWS:
		return INF
	var show_detail: bool = is_instance_valid(detail_batch_node) and detail_batch_node.visible
	var ci: int = cz * FLOOR_GRID_COLS + cx
	return gt.origin.y + (_grid_max_y_detail[ci] if show_detail else _grid_max_y_base[ci])


func raycast_visible_floor_y(world_pos: Vector3, ray_top_y: float = 0.45) -> float:
	## Exact visible-floor vertical query using XZ spatial grid + Geometry3D.ray_intersects_triangle.
	## Guaranteed bit-for-bit equivalent to raycast_visible_floor_y_exact() everywhere.
	var show_detail: bool = is_instance_valid(detail_batch_node) and detail_batch_node.visible
	var gt: Transform3D = global_transform
	var unrotated: bool = (gt.basis == Basis.IDENTITY)
	var lx: float
	var lz: float
	var origin_y: float
	if unrotated:
		lx = world_pos.x - gt.origin.x
		lz = world_pos.z - gt.origin.z
		origin_y = gt.origin.y
	else:
		var lp: Vector3 = to_local(world_pos)
		lx = lp.x
		lz = lp.z
		origin_y = 0.0

	var cx: int = int(floorf(lx - FLOOR_GRID_MIN_X))
	var cz: int = int(floorf(lz - FLOOR_GRID_MIN_Z))
	var best_y: float = 0.0
	if cx >= 0 and cx < FLOOR_GRID_COLS and cz >= 0 and cz < FLOOR_GRID_ROWS:
		var ci: int = cz * FLOOR_GRID_COLS + cx
		var uy: float = _grid_uniform_y_detail[ci] if show_detail else _grid_uniform_y_base[ci]
		if uy > FLOOR_NON_UNIFORM + 1.0 and uy <= ray_top_y - 1e-5:
			best_y = uy
		else:
			best_y = _raycast_local_cell_tris(lx, lz, _grid_cells[ci], show_detail, ray_top_y)
	else:
		var origin := Vector3(lx, ray_top_y, lz)
		var n := _tri_v0.size()
		var hit_y: float = -INF
		for ti in range(n):
			if _tri_is_detail[ti] != 0 and not show_detail:
				continue
			if _tri_max_y[ti] <= hit_y:
				break
			if lx < _tri_min_x[ti] or lx > _tri_max_x[ti] or lz < _tri_min_z[ti] or lz > _tri_max_z[ti]:
				continue
			var hy: float = _exact_hit_tri_local(origin, ti)
			if hy > hit_y:
				hit_y = hy
		best_y = hit_y if is_finite(hit_y) else 0.0

	if unrotated:
		return origin_y + best_y
	return to_global(Vector3(lx, best_y, lz)).y


func raycast_visible_floor_y_exact(world_pos: Vector3, ray_top_y: float = 0.45) -> float:
	## Reference unaccelerated brute-force vertical raycast via Geometry3D.ray_intersects_triangle
	## used by verification suites to prove exact parity with the spatial XZ grid.
	var lp: Vector3 = to_local(world_pos)
	var origin := Vector3(lp.x, ray_top_y, lp.z)
	var best_y: float = -INF
	var show_detail: bool = is_instance_valid(detail_batch_node) and detail_batch_node.visible
	var n := _tri_v0.size()
	for ti in range(n):
		if _tri_is_detail[ti] != 0 and not show_detail:
			continue
		if lp.x < _tri_min_x[ti] or lp.x > _tri_max_x[ti] or lp.z < _tri_min_z[ti] or lp.z > _tri_max_z[ti]:
			continue
		var hy: float = _exact_hit_tri_local(origin, ti)
		if hy > best_y:
			best_y = hy
	if not is_finite(best_y):
		best_y = 0.0
	return to_global(Vector3(lp.x, best_y, lp.z)).y


func get_walkable_floor_triangle_count() -> int:
	return _tri_v0.size()


func get_solid_audit_boxes() -> Array[Dictionary]:
	return _solid_audit_boxes


func get_relay_mesh_nodes() -> Array[MeshInstance3D]:
	return _relay_mesh_nodes


func update_lod_for_camera(cam_pos: Vector3, plaza_center: Vector3) -> void:
	if not is_instance_valid(detail_batch_node):
		return
	var dist := cam_pos.distance_to(plaza_center)
	if detail_visible and dist >= DETAIL_HIDE_DIST:
		detail_visible = false
		detail_batch_node.visible = false
	elif not detail_visible and dist <= DETAIL_SHOW_DIST:
		detail_visible = true
		detail_batch_node.visible = true


func get_active_triangles() -> int:
	return base_triangles + relay_triangles + (detail_triangles if detail_visible else 0)


func get_active_vertices() -> int:
	return base_vertices + relay_vertices + (detail_vertices if detail_visible else 0)


func get_lod_triangles() -> Array[int]:
	return [base_triangles + relay_triangles + detail_triangles, base_triangles + relay_triangles]


func get_lod_vertices() -> Array[int]:
	return [base_vertices + relay_vertices + detail_vertices, base_vertices + relay_vertices]
