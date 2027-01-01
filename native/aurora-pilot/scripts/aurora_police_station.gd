extends Node3D
## Standalone, configurable, walkable futuristic Police Station for NÉVORAI Aurora.
## Reuses ONLY existing CC0 VRAM-compressed scans in res://assets/scans/.
## Designed for Godot 4.8 gl_compatibility on Android: zero SSAO, zero volumetric
## fog, no dynamic lights or shadow casting, shared batched materials, solid
## colliders, open access thresholds and explicit two-level detail LOD.
## Architecture adapted from Antigravity PR25 reviewed against V41; unsafe
## external door/controller logic was intentionally excluded.

const FLOOR_Y: float = 0.16
const DECK_Y: float = 0.04
const WALL: float = 0.24
const PLINTH_BOTTOM: float = -0.45

# Volume A — High Civic Atrium (Lobby, Waiting Area & Reception)
const A_W: float = -6.60
const A_E: float = 1.80
const A_N: float = -5.20
const A_S: float = 4.40
const A_CEIL: float = 3.76
const A_ROOF_TOP: float = 4.02
const PORTAL_X0: float = -2.00
const PORTAL_X1: float = 0.40
const PORTAL_TOP: float = 2.76

# Volume B — Setback Tactical Wing & Commander Office
const B_W: float = 1.80
const B_E: float = 6.20
const B_N: float = -5.20
const B_S: float = 3.60
const B_CEIL: float = 3.36
const B_ROOF_TOP: float = 3.60
const SIDE_DOOR_Z0: float = -0.20
const SIDE_DOOR_Z1: float = 1.60
const SIDE_DOOR_TOP: float = 2.68

# Volume C — Front Cantilever Canopy & Accessible Landing/Ramp
const CANOPY_X0: float = -3.55
const CANOPY_X1: float = 1.95
const CANOPY_Z0: float = 4.40
const CANOPY_Z1: float = 6.25
const CANOPY_BOT: float = 3.04

# Volume D — Side Patrol Parking Canopy
const BAY_X0: float = 6.20
const BAY_X1: float = 12.60
const BAY_Z0: float = -4.80
const BAY_Z1: float = 5.80
const BAY_ROOF_Z0: float = -4.60
const BAY_ROOF_Z1: float = 3.50
const BAY_ROOF_BOT: float = 3.22


@export var station_title: String = "COMISARÍA DE AURORA":
	set(value):
		station_title = value
		_sync_signs()

@export var station_subtitle: String = "SEGURIDAD CÍVICA · GUARDIA":
	set(value):
		station_subtitle = value
		_sync_signs()

@export var accent_color: Color = Color("#2f93c4"):
	set(value):
		accent_color = value
		if is_instance_valid(_accent_mat):
			_accent_mat.albedo_color = accent_color

const enable_parking_bay := false # Bay remains outside this verified standalone scope.

@export_enum("Ahorro:0", "Equilibrado:1", "Alto:2") var quality_mode: int = 1:
	set(value):
		quality_mode = clampi(value, 0, 2)
		_update_lod(true)

var triangles_near: int = 0
var triangles_far: int = 0
var selected_triangles: int = 0
var surface_count: int = 0
var collider_count: int = 0
var lod_far_active: bool = false

var structure_body: StaticBody3D
var main_mesh_inst: MeshInstance3D
var detail_mesh_inst: MeshInstance3D
var detail_near_mesh: ArrayMesh
var detail_far_mesh: ArrayMesh
var service_points_root: Node3D
var patrol_points_root: Node3D
var parking_points_root: Node3D

var _observer: Node3D
var _camera: Camera3D
var _signs: Dictionary = {}
var _accent_mat: StandardMaterial3D
var _metal_mat: StandardMaterial3D
var _matte_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _concrete_mat: StandardMaterial3D
var _pave_mat: StandardMaterial3D
var _asphalt_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _base_triangles: int = 0
var _detail_near_tris: int = 0
var _detail_far_tris: int = 0
var _built: bool = false


func _ready() -> void:
	name = "AuroraPoliceStation"
	rebuild()


func set_observer(actor: Node3D, cam: Camera3D = null) -> void:
	_observer = actor
	_camera = cam
	_update_lod(true)


func set_quality_mode(mode: int) -> void:
	quality_mode = clampi(mode, 0, 2)


func get_service_points() -> Dictionary:
	var out: Dictionary = {}
	if is_instance_valid(service_points_root):
		for child in service_points_root.get_children():
			if child is Marker3D:
				out[child.name] = child
	return out


func get_patrol_points() -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	if is_instance_valid(patrol_points_root):
		for child in patrol_points_root.get_children():
			if child is Marker3D:
				out.append(child)
	return out


func get_parking_bays() -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	if is_instance_valid(parking_points_root):
		for child in parking_points_root.get_children():
			if child is Marker3D:
				out.append(child)
	return out


func inside_building(world_feet: Vector3) -> bool:
	var p := to_local(world_feet)
	if p.y < FLOOR_Y - 0.06:
		return false
	# Volume A interior clear room (lobby, waiting, reception)
	if p.x > A_W + WALL and p.x < A_E - WALL and p.z > A_N + WALL and p.z < A_S - WALL and p.y <= A_CEIL - 1.55:
		return true
	# Main doorway threshold
	if p.x > PORTAL_X0 and p.x < PORTAL_X1 and p.z >= A_S - WALL and p.z <= A_S and p.y <= PORTAL_TOP - 1.55:
		return true
	# Interior arch connecting Volume A and B
	if p.x >= A_E - WALL and p.x <= B_W and p.z > -0.30 and p.z < 1.70 and p.y <= 2.84 - 1.55:
		return true
	# Volume B interior clear room (tactical office)
	if p.x > B_W and p.x < B_E - WALL and p.z > B_N + WALL and p.z < B_S - WALL and p.y <= B_CEIL - 1.55:
		return true
	# Side patrol doorway threshold
	if enable_parking_bay and p.x >= B_E - WALL and p.x <= B_E and p.z > SIDE_DOOR_Z0 and p.z < SIDE_DOOR_Z1 and p.y <= SIDE_DOOR_TOP - 1.55:
		return true
	return false


func inside_compact_room(world_feet: Vector3) -> bool:
	var p := to_local(world_feet)
	if p.y < FLOOR_Y - 0.06 or p.y > B_CEIL - 1.55:
		return false
	return p.x > B_W and p.x < B_E - WALL and p.z > B_N + WALL and p.z < B_S - WALL


func covered(world_feet: Vector3) -> bool:
	if inside_building(world_feet):
		return true
	var p := to_local(world_feet)
	# Front portico canopy overhang
	if p.x >= CANOPY_X0 and p.x <= CANOPY_X1 and p.z >= CANOPY_Z0 and p.z <= CANOPY_Z1:
		if p.y >= -0.06 and p.y <= CANOPY_BOT - 1.55:
			return true
	# Side patrol parking canopy
	if enable_parking_bay:
		if p.x >= BAY_X0 and p.x <= BAY_X1 - 0.10 and p.z >= BAY_ROOF_Z0 and p.z <= BAY_ROOF_Z1:
			if p.y >= -0.06 and p.y <= BAY_ROOF_BOT - 1.55:
				return true
	return false


func zone_name(world_feet: Vector3) -> String:
	var p := to_local(world_feet)
	if inside_compact_room(world_feet):
		return "Interior · Oficina táctica"
	if inside_building(world_feet):
		if p.z < -1.10 and p.x < A_E - WALL:
			return "Interior · Recepción"
		if p.x < -2.20 and p.z > 0.35:
			return "Interior · Sala de espera"
		return "Interior · Pasillo central"
	if p.x >= CANOPY_X0 and p.x <= CANOPY_X1 and p.z >= CANOPY_Z0 and p.z <= CANOPY_Z1 and p.y <= CANOPY_BOT - 1.55:
		return "Exterior · Pórtico policial"
	if enable_parking_bay and p.x >= BAY_X0 and p.x <= BAY_X1 and p.z >= BAY_Z0 and p.z <= BAY_Z1:
		return "Exterior · Bahía de patrullas"
	return "Exterior · Plaza de acceso"


func _scan_material(stem: String, normal_name: String, rough_name: String, rough_val: float, channel: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = load("res://assets/scans/" + stem + "-color.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/scans/" + normal_name)
	m.normal_scale = 0.42
	m.roughness = rough_val
	m.roughness_texture = load("res://assets/scans/" + rough_name)
	m.roughness_texture_channel = channel
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _init_materials() -> void:
	_concrete_mat = _scan_material("concrete_wall_009", "concrete_wall_009-normal.png", "concrete_wall_009-rough.jpg", 0.86, BaseMaterial3D.TEXTURE_CHANNEL_RED)
	_pave_mat = _scan_material("concrete_pavement_02", "concrete_pavement_02-normal.webp", "concrete_pavement_02-arm.jpg", 0.80, BaseMaterial3D.TEXTURE_CHANNEL_GREEN)
	_asphalt_mat = _scan_material("asphalt_02-soft", "asphalt_02-normal.png", "asphalt_02-rough.jpg", 0.90, BaseMaterial3D.TEXTURE_CHANNEL_RED)
	# Use exact existing filename for asphalt scan (normal/rough do not carry -soft)
	_asphalt_mat.albedo_texture = load("res://assets/scans/asphalt_02-soft-color.jpg")
	_wood_mat = _scan_material("wood_floor", "wood_floor-normal.png", "wood_floor-rough.jpg", 0.72, BaseMaterial3D.TEXTURE_CHANNEL_RED)

	_metal_mat = StandardMaterial3D.new()
	_metal_mat.vertex_color_use_as_albedo = true
	_metal_mat.vertex_color_is_srgb = true
	_metal_mat.metallic = 0.46
	_metal_mat.roughness = 0.38

	_matte_mat = StandardMaterial3D.new()
	_matte_mat.vertex_color_use_as_albedo = true
	_matte_mat.vertex_color_is_srgb = true
	_matte_mat.roughness = 0.74

	_accent_mat = StandardMaterial3D.new()
	_accent_mat.vertex_color_use_as_albedo = true
	_accent_mat.vertex_color_is_srgb = true
	_accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_accent_mat.albedo_color = accent_color

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.vertex_color_use_as_albedo = true
	_glass_mat.vertex_color_is_srgb = true
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.roughness = 0.14
	_glass_mat.metallic = 0.10
	_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func _batch(mat: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	return st


func _quad(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, n: Vector3, color: Color, uv_scale: float = 1.8) -> void:
	var pts := [c - u - v, c + u - v, c + u + v, c - u + v]
	var order := [0, 2, 1, 0, 3, 2] if u.cross(v).dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]
	var uw: float = u.length() * 2.0 / uv_scale
	var vw: float = v.length() * 2.0 / uv_scale
	var uvs := [Vector2.ZERO, Vector2(uw, 0.0), Vector2(uw, vw), Vector2(0.0, vw)]
	for idx: int in order:
		st.set_normal(n)
		st.set_uv(uvs[idx])
		st.set_color(color)
		st.add_vertex(pts[idx])


func _box(st: SurfaceTool, mn: Vector3, mx: Vector3, col: Color, solid: bool = true, uv_scale: float = 1.8) -> void:
	var c := (mn + mx) * 0.5
	var h := (mx - mn) * 0.5
	if h.x <= 0.0005 or h.y <= 0.0005 or h.z <= 0.0005:
		return
	_quad(st, c + Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3(0, h.y, 0), Vector3.RIGHT, col, uv_scale)
	_quad(st, c - Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3(0, h.y, 0), Vector3.LEFT, col, uv_scale)
	_quad(st, c + Vector3(0, h.y, 0), Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3.UP, col, uv_scale)
	_quad(st, c - Vector3(0, h.y, 0), Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3.DOWN, col, uv_scale)
	_quad(st, c + Vector3(0, 0, h.z), Vector3(h.x, 0, 0), Vector3(0, h.y, 0), Vector3.BACK, col, uv_scale)
	_quad(st, c - Vector3(0, 0, h.z), Vector3(h.x, 0, 0), Vector3(0, h.y, 0), Vector3.FORWARD, col, uv_scale)
	if solid:
		_add_box_collider(c, mx - mn)


func _add_box_collider(center: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	cs.position = center
	structure_body.add_child(cs)
	collider_count += 1


func _add_wedge_ramp(st: SurfaceTool, x0: float, x1: float, z_lo: float, z_hi: float, y_lo: float, y_hi: float, base_y: float, slope_on_z: bool, col: Color, uv_scale: float = 1.8) -> void:
	var pts: PackedVector3Array
	if slope_on_z:
		# Ramp rises from (z_hi, y_lo) to (z_lo, y_hi) along Z
		var v0 := Vector3(x0, base_y, z_lo)
		var v1 := Vector3(x1, base_y, z_lo)
		var v2 := Vector3(x1, base_y, z_hi)
		var v3 := Vector3(x0, base_y, z_hi)
		var v4 := Vector3(x0, y_hi, z_lo)
		var v5 := Vector3(x1, y_hi, z_lo)
		var v6 := Vector3(x1, y_lo, z_hi)
		var v7 := Vector3(x0, y_lo, z_hi)
		pts = PackedVector3Array([v0, v1, v2, v3, v4, v5, v6, v7])
		var n_slope := Vector3(0.0, z_hi - z_lo, y_hi - y_lo).normalized()
		_tri_list(st, [v4, v6, v5, v4, v7, v6], n_slope, col, uv_scale) # top slope
		_tri_list(st, [v0, v5, v1, v0, v4, v5], Vector3.FORWARD, col, uv_scale) # high back
		_tri_list(st, [v3, v2, v6, v3, v6, v7], Vector3.BACK, col, uv_scale) # low lip
		_tri_list(st, [v0, v7, v4, v0, v3, v7], Vector3.LEFT, col, uv_scale) # left side
		_tri_list(st, [v1, v5, v6, v1, v6, v2], Vector3.RIGHT, col, uv_scale) # right side
	else:
		# Ramp rises from (x_hi = z_hi, y_lo) to (x_lo = z_lo, y_hi) along X; here x0/x1 are z0/z1
		var z0 := x0
		var z1 := x1
		var xa := z_lo
		var xb := z_hi
		var w0 := Vector3(xa, base_y, z0)
		var w1 := Vector3(xb, base_y, z0)
		var w2 := Vector3(xb, base_y, z1)
		var w3 := Vector3(xa, base_y, z1)
		var w4 := Vector3(xa, y_hi, z0)
		var w5 := Vector3(xb, y_lo, z0)
		var w6 := Vector3(xb, y_lo, z1)
		var w7 := Vector3(xa, y_hi, z1)
		pts = PackedVector3Array([w0, w1, w2, w3, w4, w5, w6, w7])
		var n_slope := Vector3(y_hi - y_lo, xb - xa, 0.0).normalized()
		_tri_list(st, [w4, w6, w5, w4, w7, w6], n_slope, col, uv_scale)
		_tri_list(st, [w0, w7, w4, w0, w3, w7], Vector3.LEFT, col, uv_scale)
		_tri_list(st, [w1, w5, w6, w1, w6, w2], Vector3.RIGHT, col, uv_scale)
		_tri_list(st, [w0, w5, w1, w0, w4, w5], Vector3.FORWARD, col, uv_scale)
		_tri_list(st, [w3, w2, w6, w3, w6, w7], Vector3.BACK, col, uv_scale)

	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	structure_body.add_child(cs)
	collider_count += 1


func _tri_list(st: SurfaceTool, verts: Array, n: Vector3, col: Color, uv_scale: float) -> void:
	for i in range(0, verts.size(), 3):
		var a: Vector3 = verts[i]
		var b: Vector3 = verts[i + 1]
		var c: Vector3 = verts[i + 2]
		# Enforce Godot clockwise front face winding matching normal n
		var tri_verts := [a, c, b] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c]
		for v: Vector3 in tri_verts:
			st.set_normal(n)
			st.set_color(col)
			st.set_uv(Vector2(v.x + v.z, v.y + v.z) / uv_scale)
			st.add_vertex(v)


func _window_unit_x(wall_st: SurfaceTool, metal_st: SurfaceTool, glass_st: SurfaceTool, detail_st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float, sill_y: float, lintel_y: float, mullions: int, outer_dir: float, wall_col: Color, frame_col: Color, add_louvers: bool = true) -> void:
	_box(wall_st, Vector3(x0, y_bot, z0), Vector3(x1, sill_y, z1), wall_col)
	_box(wall_st, Vector3(x0, lintel_y, z0), Vector3(x1, y_top, z1), wall_col)
	var z_mid := (z0 + z1) * 0.5
	_box(glass_st, Vector3(x0 + 0.02, sill_y + 0.02, z_mid - 0.013), Vector3(x1 - 0.02, lintel_y - 0.02, z_mid + 0.013), Color(0.56, 0.76, 0.86, 0.36), true)
	# Perimeter anodized metal frame
	_box(metal_st, Vector3(x0, sill_y, z0 + 0.03), Vector3(x1, sill_y + 0.055, z1 - 0.03), frame_col, false)
	_box(metal_st, Vector3(x0, lintel_y - 0.055, z0 + 0.03), Vector3(x1, lintel_y, z1 - 0.03), frame_col, false)
	_box(metal_st, Vector3(x0, sill_y, z0 + 0.03), Vector3(x0 + 0.05, lintel_y, z1 - 0.03), frame_col, false)
	_box(metal_st, Vector3(x1 - 0.05, sill_y, z0 + 0.03), Vector3(x1, lintel_y, z1 - 0.03), frame_col, false)
	for m in range(1, mullions + 1):
		var mx := lerpf(x0, x1, float(m) / float(mullions + 1))
		_box(metal_st, Vector3(mx - 0.028, sill_y + 0.05, z0 + 0.045), Vector3(mx + 0.028, lintel_y - 0.05, z1 - 0.045), frame_col, false)
	if add_louvers and outer_dir != 0.0:
		var z_face := z1 if outer_dir > 0.0 else z0
		var z_a := z_face + (0.02 if outer_dir > 0.0 else -0.14)
		var z_b := z_face + (0.14 if outer_dir > 0.0 else -0.02)
		# Architectural vertical brise-soleil blades in LOD detail batch
		var step_count := maxi(3, int((x1 - x0) / 0.55))
		for k in range(1, step_count):
			var lx := lerpf(x0, x1, float(k) / float(step_count))
			_box(detail_st, Vector3(lx - 0.022, sill_y + 0.04, z_a), Vector3(lx + 0.022, lintel_y - 0.02, z_b), frame_col, false)
		# Top sunshade eyebrow bar
		_box(detail_st, Vector3(x0 - 0.04, lintel_y - 0.02, z_a - 0.04), Vector3(x1 + 0.04, lintel_y + 0.06, z_b + 0.04), frame_col, false)


func _window_unit_z(wall_st: SurfaceTool, metal_st: SurfaceTool, glass_st: SurfaceTool, detail_st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float, sill_y: float, lintel_y: float, mullions: int, outer_dir: float, wall_col: Color, frame_col: Color, add_louvers: bool = true) -> void:
	_box(wall_st, Vector3(x0, y_bot, z0), Vector3(x1, sill_y, z1), wall_col)
	_box(wall_st, Vector3(x0, lintel_y, z0), Vector3(x1, y_top, z1), wall_col)
	var x_mid := (x0 + x1) * 0.5
	_box(glass_st, Vector3(x_mid - 0.013, sill_y + 0.02, z0 + 0.02), Vector3(x_mid + 0.013, lintel_y - 0.02, z1 - 0.02), Color(0.56, 0.76, 0.86, 0.36), true)
	_box(metal_st, Vector3(x0 + 0.03, sill_y, z0), Vector3(x1 - 0.03, sill_y + 0.055, z1), frame_col, false)
	_box(metal_st, Vector3(x0 + 0.03, lintel_y - 0.055, z0), Vector3(x1 - 0.03, lintel_y, z1), frame_col, false)
	_box(metal_st, Vector3(x0 + 0.03, sill_y, z0), Vector3(x1 - 0.03, lintel_y, z0 + 0.05), frame_col, false)
	_box(metal_st, Vector3(x0 + 0.03, sill_y, z1 - 0.05), Vector3(x1 - 0.03, lintel_y, z1), frame_col, false)
	for m in range(1, mullions + 1):
		var mz := lerpf(z0, z1, float(m) / float(mullions + 1))
		_box(metal_st, Vector3(x0 + 0.045, sill_y + 0.05, mz - 0.028), Vector3(x1 - 0.045, lintel_y - 0.05, mz + 0.028), frame_col, false)
	if add_louvers and outer_dir != 0.0:
		var x_face := x1 if outer_dir > 0.0 else x0
		var x_a := x_face + (0.02 if outer_dir > 0.0 else -0.14)
		var x_b := x_face + (0.14 if outer_dir > 0.0 else -0.02)
		for hy: float in [sill_y + 0.42, sill_y + 0.88, sill_y + 1.34]:
			if hy < lintel_y - 0.08:
				_box(detail_st, Vector3(x_a, hy - 0.02, z0 + 0.04), Vector3(x_b, hy + 0.02, z1 - 0.04), frame_col, false)


func _count_mesh_tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var total := 0
	for s in range(mesh.get_surface_count()):
		var arr := mesh.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			total += idx.size() / 3
		else:
			total += arr[Mesh.ARRAY_VERTEX].size() / 3
	return total


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_signs.clear()
	collider_count = 0
	surface_count = 0

	_init_materials()

	structure_body = StaticBody3D.new()
	structure_body.name = "PoliceStationStructure"
	structure_body.collision_layer = 1
	structure_body.collision_mask = 6
	add_child(structure_body)

	var concrete := _batch(_concrete_mat)
	var pave := _batch(_pave_mat)
	var asphalt := _batch(_asphalt_mat)
	var wood := _batch(_wood_mat)
	var metal := _batch(_metal_mat)
	var matte := _batch(_matte_mat)
	var accent := _batch(_accent_mat)
	var glass := _batch(_glass_mat)

	var det_near_metal := _batch(_metal_mat)
	var det_near_accent := _batch(_accent_mat)
	var det_far_metal := _batch(_metal_mat)
	var det_far_accent := _batch(_accent_mat)

	# Palette coherent with Aurora (cool concrete, dark anodized slate steel, warm oak, civic blue-cyan)
	var wall_pale := Color("#c6cbc8")
	var wall_mid := Color("#9ca6a5")
	var slate := Color("#2f4350")
	var steel := Color("#465d6a")
	var dark_trim := Color("#23323b")
	var floor_tint := Color("#b6bfc0")
	var road_tint := Color("#747d82")
	var wood_tint := Color("#b69a74")
	var ceiling_tint := Color("#dde3e2")
	var cyan_strip := Color.WHITE # Modulated by _accent_mat.albedo_color
	var glass_tint := Color(0.56, 0.78, 0.88, 0.34)

	# ---------------------------------------------------------
	# 1. Plinths, Floor Slabs, Approach Landing & Ramp
	# ---------------------------------------------------------
	_box(pave, Vector3(A_W, PLINTH_BOTTOM, A_N), Vector3(A_E, FLOOR_Y, A_S), floor_tint, true, 2.0)
	_box(pave, Vector3(B_W, PLINTH_BOTTOM, B_N), Vector3(B_E, FLOOR_Y, B_S), floor_tint, true, 2.0)
	# Dark base plinth reveal skirting around exterior foundation
	# The foundation trim stops either side of the open portal, never draws across the route.
	_box(metal, Vector3(A_W - 0.03, -0.02, A_S - 0.02), Vector3(PORTAL_X0, 0.24, A_S + 0.03), dark_trim, false)
	_box(metal, Vector3(PORTAL_X1, -0.02, A_S - 0.02), Vector3(A_E + 0.03, 0.24, A_S + 0.03), dark_trim, false)
	_box(metal, Vector3(A_W - 0.03, -0.02, A_N - 0.03), Vector3(A_W + 0.02, 0.24, A_S + 0.03), dark_trim, false)
	_box(metal, Vector3(B_W - 0.02, -0.02, B_S - 0.02), Vector3(B_E + 0.03, 0.24, B_S + 0.03), dark_trim, false)
	_box(metal, Vector3(A_W - 0.03, -0.02, A_N - 0.03), Vector3(B_E + 0.03, 0.24, A_N + 0.02), dark_trim, false)

	# Front portico flat landing (z: 4.40..5.15) & gentle accessible ramp (z: 6.65 -> 5.15)
	_box(pave, Vector3(-2.60, -0.25, 4.40), Vector3(1.00, FLOOR_Y, 5.15), floor_tint, true, 1.8)
	_add_wedge_ramp(pave, -2.60, 1.00, 5.15, 6.65, 0.0, FLOOR_Y, -0.25, true, floor_tint, 1.8)
	# Low concrete side curbs framing the landing and ramp (outside clear 3.60 m path)
	_box(concrete, Vector3(-2.82, -0.25, 4.40), Vector3(-2.60, 0.24, 6.65), wall_mid, true)
	_box(concrete, Vector3(1.00, -0.25, 4.40), Vector3(1.22, 0.24, 6.65), wall_mid, true)
	# Exterior walkway apron tiles flanking front portico
	_box(pave, Vector3(A_W - 0.20, -0.25, 4.40), Vector3(-2.82, 0.03, 6.10), Color("#9fa8a8"), true, 2.0)
	_box(pave, Vector3(1.22, -0.25, 3.60), Vector3(B_E, 0.03, 6.10), Color("#9fa8a8"), true, 2.0)

	# Subtle non-colliding interior guidance inlays (+4 mm)
	_quad(accent, Vector3(-0.80, FLOOR_Y + 0.004, 1.75), Vector3(0.035, 0, 0), Vector3(0, 0, 2.30), Vector3.UP, cyan_strip)
	_quad(accent, Vector3(-0.80, FLOOR_Y + 0.004, -0.60), Vector3(1.85, 0, 0), Vector3(0, 0, 0.035), Vector3.UP, cyan_strip)
	_quad(accent, Vector3(2.80, FLOOR_Y + 0.004, 0.70), Vector3(2.90, 0, 0), Vector3(0, 0, 0.035), Vector3.UP, cyan_strip)

	# ---------------------------------------------------------
	# 2. Volume A — High Civic Atrium Walls, Skylight & Roof
	# ---------------------------------------------------------
	# Front facade z in [4.16, 4.40]
	_box(concrete, Vector3(A_W, FLOOR_Y, A_S - WALL), Vector3(-5.80, A_CEIL, A_S), wall_pale)
	_window_unit_x(concrete, metal, glass, det_near_metal, -5.80, -3.40, A_S - WALL, A_S, FLOOR_Y, A_CEIL, 0.90, 2.68, 2, 1.0, wall_pale, slate)
	_box(concrete, Vector3(-3.40, FLOOR_Y, A_S - WALL), Vector3(PORTAL_X0, A_CEIL, A_S), wall_pale)
	_box(concrete, Vector3(PORTAL_X0, PORTAL_TOP, A_S - WALL), Vector3(PORTAL_X1, A_CEIL, A_S), slate)
	_box(concrete, Vector3(PORTAL_X1, FLOOR_Y, A_S - WALL), Vector3(A_E, A_CEIL, A_S), wall_pale)
	# Portal frame jambs
	_box(metal, Vector3(PORTAL_X0 - 0.06, FLOOR_Y, A_S - WALL - 0.02), Vector3(PORTAL_X0 + 0.01, PORTAL_TOP + 0.06, A_S + 0.03), dark_trim, false)
	_box(metal, Vector3(PORTAL_X1 - 0.01, FLOOR_Y, A_S - WALL - 0.02), Vector3(PORTAL_X1 + 0.06, PORTAL_TOP + 0.06, A_S + 0.03), dark_trim, false)

	# West facade x in [-6.60, -6.36]
	_box(concrete, Vector3(A_W, FLOOR_Y, A_N), Vector3(A_W + WALL, A_CEIL, -3.70), wall_pale)
	_window_unit_z(concrete, metal, glass, det_near_metal, A_W, A_W + WALL, -3.70, -1.30, FLOOR_Y, A_CEIL, 0.90, 2.68, 2, -1.0, wall_pale, slate)
	_box(concrete, Vector3(A_W, FLOOR_Y, -1.30), Vector3(A_W + WALL, A_CEIL, 0.50), wall_pale)
	_window_unit_z(concrete, metal, glass, det_near_metal, A_W, A_W + WALL, 0.50, 2.90, FLOOR_Y, A_CEIL, 0.90, 2.68, 2, -1.0, wall_pale, slate)
	_box(concrete, Vector3(A_W, FLOOR_Y, 2.90), Vector3(A_W + WALL, A_CEIL, A_S - WALL), wall_pale)

	# North rear wall A z in [-5.20, -4.96] — clerestory sits cleanly above reception board
	_box(concrete, Vector3(A_W + WALL, FLOOR_Y, A_N), Vector3(-5.20, A_CEIL, A_N + WALL), wall_pale)
	_window_unit_x(concrete, metal, glass, det_near_metal, -5.20, -2.20, A_N, A_N + WALL, FLOOR_Y, A_CEIL, 2.58, 3.36, 2, -1.0, wall_pale, slate, false)
	_box(concrete, Vector3(-2.20, FLOOR_Y, A_N), Vector3(A_E, A_CEIL, A_N + WALL), wall_pale)

	# Interior partition & setback closure x in [1.56, 1.80]
	_box(concrete, Vector3(A_E - WALL, FLOOR_Y, B_S - WALL), Vector3(A_E, A_CEIL, A_S - WALL), wall_pale) # setback closure
	_box(concrete, Vector3(A_E - WALL, FLOOR_Y, A_N + WALL), Vector3(A_E, A_CEIL, -3.80), wall_pale)
	_window_unit_z(concrete, metal, glass, det_near_metal, A_E - WALL, A_E, -3.80, -1.10, FLOOR_Y, A_CEIL, 1.02, 2.48, 2, 0.0, wall_pale, slate, false)
	_box(concrete, Vector3(A_E - WALL, FLOOR_Y, -1.10), Vector3(A_E, A_CEIL, -0.30), wall_pale)
	_box(concrete, Vector3(A_E - WALL, 2.84, -0.30), Vector3(A_E, A_CEIL, 1.70), slate)
	_box(metal, Vector3(A_E - WALL - 0.02, FLOOR_Y, -0.32), Vector3(A_E + 0.02, 2.86, -0.24), dark_trim, false)
	_box(metal, Vector3(A_E - WALL - 0.02, FLOOR_Y, 1.64), Vector3(A_E + 0.02, 2.86, 1.72), dark_trim, false)
	_box(concrete, Vector3(A_E - WALL, FLOOR_Y, 1.70), Vector3(A_E, A_CEIL, B_S - WALL), wall_pale)
	# Roof step-up wall sealing Volume A roof above Volume B ceiling
	_box(metal, Vector3(A_E - WALL, B_CEIL, A_N), Vector3(A_E, A_ROOF_TOP, B_S), slate)

	# Volume A perforated roof slab (slate exterior fascia + matte interior ceiling lining)
	_box(metal, Vector3(A_W, A_CEIL, A_N), Vector3(-4.30, A_ROOF_TOP, A_S), slate)
	_box(metal, Vector3(-1.70, A_CEIL, A_N), Vector3(A_E, A_ROOF_TOP, A_S), slate)
	_box(metal, Vector3(-4.30, A_CEIL, A_N), Vector3(-1.70, A_ROOF_TOP, -1.60), slate)
	_box(metal, Vector3(-4.30, A_CEIL, 1.20), Vector3(-1.70, A_ROOF_TOP, A_S), slate)
	_quad(matte, Vector3(-5.45, A_CEIL - 0.003, -0.40), Vector3(1.15, 0, 0), Vector3(0, 0, 4.56), Vector3.DOWN, ceiling_tint)
	_quad(matte, Vector3(-0.07, A_CEIL - 0.003, -0.40), Vector3(1.63, 0, 0), Vector3(0, 0, 4.56), Vector3.DOWN, ceiling_tint)
	_quad(matte, Vector3(-3.00, A_CEIL - 0.003, -3.28), Vector3(1.30, 0, 0), Vector3(0, 0, 1.68), Vector3.DOWN, ceiling_tint)
	_quad(matte, Vector3(-3.00, A_CEIL - 0.003, 2.68), Vector3(1.30, 0, 0), Vector3(0, 0, 1.48), Vector3.DOWN, ceiling_tint)

	# Skylight curb, structural mullions and solid translucent pane
	_box(metal, Vector3(-4.44, A_ROOF_TOP, -1.74), Vector3(-1.56, A_ROOF_TOP + 0.28, -1.60), slate)
	_box(metal, Vector3(-4.44, A_ROOF_TOP, 1.20), Vector3(-1.56, A_ROOF_TOP + 0.28, 1.34), slate)
	_box(metal, Vector3(-4.44, A_ROOF_TOP, -1.60), Vector3(-4.30, A_ROOF_TOP + 0.28, 1.20), slate)
	_box(metal, Vector3(-1.70, A_ROOF_TOP, -1.60), Vector3(-1.56, A_ROOF_TOP + 0.28, 1.20), slate)
	_box(glass, Vector3(-4.30, A_ROOF_TOP + 0.22, -1.60), Vector3(-1.70, A_ROOF_TOP + 0.25, 1.20), glass_tint, true)
	for sx: float in [-3.44, -2.56]:
		_box(metal, Vector3(sx - 0.04, A_ROOF_TOP + 0.16, -1.60), Vector3(sx + 0.04, A_ROOF_TOP + 0.27, 1.20), dark_trim, false)
	_box(metal, Vector3(-4.30, A_ROOF_TOP + 0.16, -0.24), Vector3(-1.70, A_ROOF_TOP + 0.27, -0.16), dark_trim, false)

	# Volume A parapet crown and subtle blue-cyan roofline light band
	_box(metal, Vector3(A_W - 0.08, A_ROOF_TOP, A_S - 0.20), Vector3(A_E + 0.08, A_ROOF_TOP + 0.50, A_S + 0.08), slate)
	_box(metal, Vector3(A_W - 0.08, A_ROOF_TOP, A_N - 0.08), Vector3(A_E + 0.08, A_ROOF_TOP + 0.50, A_N + 0.20), slate)
	_box(metal, Vector3(A_W - 0.08, A_ROOF_TOP, A_N + 0.20), Vector3(A_W + 0.20, A_ROOF_TOP + 0.50, A_S - 0.20), slate)
	_box(metal, Vector3(A_E - 0.20, A_ROOF_TOP, A_N + 0.20), Vector3(A_E + 0.08, A_ROOF_TOP + 0.50, A_S - 0.20), slate)
	_box(accent, Vector3(A_W + 0.10, A_ROOF_TOP + 0.34, A_S + 0.082), Vector3(A_E - 0.10, A_ROOF_TOP + 0.39, A_S + 0.095), cyan_strip, false)
	_box(accent, Vector3(A_W - 0.095, A_ROOF_TOP + 0.34, A_N + 0.15), Vector3(A_W - 0.082, A_ROOF_TOP + 0.39, A_S - 0.15), cyan_strip, false)

	# Exterior vertical fluted concrete pilasters for rich architectural silhouette
	for px: float in [-6.46, -3.22, 0.62, 1.66]:
		_box(concrete, Vector3(px - 0.14, 0.22, A_S), Vector3(px + 0.14, A_ROOF_TOP, A_S + 0.22), wall_mid, false)
	for pz: float in [-5.06, -4.05, -0.95, 0.15, 3.25, 4.26]:
		_box(concrete, Vector3(A_W - 0.22, 0.22, pz - 0.14), Vector3(A_W, A_ROOF_TOP, pz + 0.14), wall_mid, false)

	# ---------------------------------------------------------
	# 3. Volume B — Tactical Wing & Commander Office
	# ---------------------------------------------------------
	# Front wall z in [3.36, 3.60]
	_box(concrete, Vector3(B_W, FLOOR_Y, B_S - WALL), Vector3(2.45, B_CEIL, B_S), wall_pale)
	_window_unit_x(concrete, metal, glass, det_near_metal, 2.45, 5.35, B_S - WALL, B_S, FLOOR_Y, B_CEIL, 1.08, 2.46, 2, 1.0, wall_pale, slate)
	_box(concrete, Vector3(5.35, FLOOR_Y, B_S - WALL), Vector3(B_E, B_CEIL, B_S), wall_pale)

	# Rear wall z in [-5.20, -4.96]
	_box(concrete, Vector3(B_W, FLOOR_Y, B_N), Vector3(2.60, B_CEIL, B_N + WALL), wall_pale)
	_window_unit_x(concrete, metal, glass, det_near_metal, 2.60, 5.20, B_N, B_N + WALL, FLOOR_Y, B_CEIL, 1.65, 2.65, 1, -1.0, wall_pale, slate, false)
	_box(concrete, Vector3(5.20, FLOOR_Y, B_N), Vector3(B_E, B_CEIL, B_N + WALL), wall_pale)

	# East facade toward Patrol Bay x in [5.96, 6.20]
	_box(concrete, Vector3(B_E - WALL, FLOOR_Y, B_N + WALL), Vector3(B_E, B_CEIL, -3.90), wall_pale)
	_window_unit_z(concrete, metal, glass, det_near_metal, B_E - WALL, B_E, -3.90, -2.10, FLOOR_Y, B_CEIL, 1.12, 2.46, 1, 1.0, wall_pale, slate)
	_box(concrete, Vector3(B_E - WALL, FLOOR_Y, -2.10), Vector3(B_E, B_CEIL, SIDE_DOOR_Z0), wall_pale)
	_box(concrete, Vector3(B_E - WALL, SIDE_DOOR_TOP, SIDE_DOOR_Z0), Vector3(B_E, B_CEIL, SIDE_DOOR_Z1), slate)
	if not enable_parking_bay:
		_box(concrete, Vector3(B_E - WALL, FLOOR_Y, SIDE_DOOR_Z0), Vector3(B_E, SIDE_DOOR_TOP, SIDE_DOOR_Z1), wall_pale)
	else:
		_box(metal, Vector3(B_E - WALL - 0.02, FLOOR_Y, SIDE_DOOR_Z0 - 0.06), Vector3(B_E + 0.03, SIDE_DOOR_TOP + 0.05, SIDE_DOOR_Z0 + 0.01), dark_trim, false)
		_box(metal, Vector3(B_E - WALL - 0.02, FLOOR_Y, SIDE_DOOR_Z1 - 0.01), Vector3(B_E + 0.03, SIDE_DOOR_TOP + 0.05, SIDE_DOOR_Z1 + 0.06), dark_trim, false)
	_box(concrete, Vector3(B_E - WALL, FLOOR_Y, SIDE_DOOR_Z1), Vector3(B_E, B_CEIL, B_S - WALL), wall_pale)

	# Roof B slab (slate exterior fascia + matte interior ceiling lining) & parapet
	_box(metal, Vector3(B_W, B_CEIL, B_N), Vector3(B_E, B_ROOF_TOP, B_S), slate)
	_quad(matte, Vector3(3.88, B_CEIL - 0.003, -0.80), Vector3(2.08, 0, 0), Vector3(0, 0, 4.16), Vector3.DOWN, ceiling_tint)
	_box(metal, Vector3(B_W, B_ROOF_TOP, B_S - 0.16), Vector3(B_E + 0.06, B_ROOF_TOP + 0.30, B_S + 0.06), steel)
	_box(metal, Vector3(B_W, B_ROOF_TOP, B_N - 0.06), Vector3(B_E + 0.06, B_ROOF_TOP + 0.30, B_N + 0.16), steel)
	_box(metal, Vector3(B_E - 0.16, B_ROOF_TOP, B_N + 0.16), Vector3(B_E + 0.06, B_ROOF_TOP + 0.30, B_S - 0.16), steel)
	_box(accent, Vector3(B_W + 0.12, B_ROOF_TOP + 0.19, B_S + 0.062), Vector3(B_E - 0.08, B_ROOF_TOP + 0.23, B_S + 0.075), cyan_strip, false)

	# Rooftop tactical communications array (LOD near rich vs far silhouette)
	_box(det_far_metal, Vector3(4.18, B_ROOF_TOP, -3.22), Vector3(4.62, B_ROOF_TOP + 0.22, -2.78), dark_trim, false)
	_box(det_far_metal, Vector3(4.36, B_ROOF_TOP + 0.22, -3.04), Vector3(4.44, B_ROOF_TOP + 2.15, -2.96), steel, false)
	_box(det_far_accent, Vector3(4.35, B_ROOF_TOP + 2.15, -3.05), Vector3(4.45, B_ROOF_TOP + 2.27, -2.95), cyan_strip, false)

	_box(det_near_metal, Vector3(4.14, B_ROOF_TOP, -3.26), Vector3(4.66, B_ROOF_TOP + 0.24, -2.74), dark_trim, false)
	_box(det_near_metal, Vector3(4.35, B_ROOF_TOP + 0.24, -3.05), Vector3(4.45, B_ROOF_TOP + 2.20, -2.95), steel, false)
	_box(det_near_metal, Vector3(3.75, B_ROOF_TOP + 1.55, -3.03), Vector3(5.05, B_ROOF_TOP + 1.62, -2.97), dark_trim, false)
	_box(det_near_metal, Vector3(4.37, B_ROOF_TOP + 1.85, -3.45), Vector3(4.43, B_ROOF_TOP + 1.91, -2.55), dark_trim, false)
	for dy: float in [0.65, 1.05, 1.45]:
		_box(det_near_metal, Vector3(4.26, B_ROOF_TOP + dy, -3.14), Vector3(4.54, B_ROOF_TOP + dy + 0.04, -2.86), dark_trim, false)
	_box(det_near_metal, Vector3(3.85, B_ROOF_TOP + 1.62, -3.05), Vector3(3.90, B_ROOF_TOP + 2.02, -3.00), slate, false)
	_box(det_near_metal, Vector3(4.90, B_ROOF_TOP + 1.62, -3.05), Vector3(4.95, B_ROOF_TOP + 2.02, -3.00), slate, false)
	_box(det_near_metal, Vector3(3.05, B_ROOF_TOP, -3.35), Vector3(3.55, B_ROOF_TOP + 0.42, -2.85), wall_mid, false)
	_box(det_near_metal, Vector3(2.90, B_ROOF_TOP + 0.42, -3.20), Vector3(3.70, B_ROOF_TOP + 0.56, -3.00), slate, false)
	_box(det_near_accent, Vector3(4.34, B_ROOF_TOP + 2.20, -3.06), Vector3(4.46, B_ROOF_TOP + 2.34, -2.94), cyan_strip, false)
	# Secondary HVAC utility enclosure on roof A east side
	_box(det_near_metal, Vector3(-0.70, A_ROOF_TOP, -4.35), Vector3(0.95, A_ROOF_TOP + 0.62, -2.95), wall_mid, false)
	_box(det_near_metal, Vector3(-0.52, A_ROOF_TOP + 0.62, -4.15), Vector3(0.77, A_ROOF_TOP + 0.72, -3.15), dark_trim, false)

	# ---------------------------------------------------------
	# 4. Volume C — Cantilever Front Canopy, Shield Emblem & Bollards
	# ---------------------------------------------------------
	_box(metal, Vector3(CANOPY_X0, CANOPY_BOT, CANOPY_Z0), Vector3(CANOPY_X1, CANOPY_BOT + 0.30, CANOPY_Z1), slate, true)
	_box(metal, Vector3(CANOPY_X0 - 0.06, CANOPY_BOT + 0.24, CANOPY_Z1), Vector3(CANOPY_X1 + 0.06, CANOPY_BOT + 0.34, CANOPY_Z1 + 0.12), steel, false)
	_box(accent, Vector3(CANOPY_X0 + 0.20, CANOPY_BOT - 0.015, CANOPY_Z0 + 0.18), Vector3(CANOPY_X1 - 0.20, CANOPY_BOT, CANOPY_Z0 + 0.25), cyan_strip, false)
	_box(accent, Vector3(CANOPY_X0 + 0.20, CANOPY_BOT - 0.015, CANOPY_Z1 - 0.25), Vector3(CANOPY_X1 - 0.20, CANOPY_BOT, CANOPY_Z1 - 0.18), cyan_strip, false)
	# Two slender steel columns well outside the 3.60 m ramp corridor
	_box(metal, Vector3(-3.44, 0.0, 5.86), Vector3(-3.26, CANOPY_BOT, 6.04), dark_trim, true)
	_box(metal, Vector3(1.66, 0.0, 5.86), Vector3(1.84, CANOPY_BOT, 6.04), dark_trim, true)
	# Low illuminated security bollards flanking the ramp entrance
	for bx: float in [-2.94, 1.34]:
		_box(metal, Vector3(bx - 0.09, 0.0, 6.46), Vector3(bx + 0.09, 0.86, 6.64), dark_trim, true)
		_box(accent, Vector3(bx - 0.095, 0.68, 6.455), Vector3(bx + 0.095, 0.77, 6.645), cyan_strip, false)
	# Geometric 3D shield emblem on front fascia
	_add_shield_emblem(metal, accent, Vector3(-2.85, CANOPY_BOT + 0.16, CANOPY_Z1 + 0.13), 0.16, false)

	# ---------------------------------------------------------
	# 5. Volume D — Side Patrol Parking Bay & Inductive Chargers
	# ---------------------------------------------------------
	if enable_parking_bay:
		_box(asphalt, Vector3(BAY_X0, -0.40, BAY_Z0), Vector3(BAY_X1, DECK_Y, BAY_Z1), road_tint, true, 2.4)
		# Driveway ramp down to plaza level z: 6.30 -> 5.80
		_add_wedge_ramp(asphalt, 6.95, 12.40, BAY_Z1, 6.30, 0.0, DECK_Y, -0.40, true, road_tint, 2.4)
		# Pedestrian curb walkway alongside east building wall (x: 6.20..7.00)
		_quad(pave, Vector3(6.60, DECK_Y + 0.003, 0.50), Vector3(0.40, 0, 0), Vector3(0, 0, 5.20), Vector3.UP, Color("#adb7b8"), 1.6)
		# Pedestrian ramp from side patrol door (x: 6.20 -> 7.00, y: 0.16 -> 0.04)
		_add_wedge_ramp(pave, -0.45, 1.85, 6.20, 7.00, DECK_Y, FLOOR_Y, -0.10, false, floor_tint, 1.6)
		# Perimeter edge curbs (back and east outside columns)
		_box(concrete, Vector3(BAY_X0, DECK_Y, BAY_Z0), Vector3(BAY_X1, DECK_Y + 0.18, BAY_Z0 + 0.22), wall_mid, true)
		_box(concrete, Vector3(BAY_X1 - 0.18, DECK_Y, BAY_Z0 + 0.22), Vector3(BAY_X1, DECK_Y + 0.18, BAY_Z1), wall_mid, true)

		# Solar cantilever canopy roof & 3 exterior steel columns (6.0 m clear span inside)
		_box(metal, Vector3(BAY_X0, BAY_ROOF_BOT, BAY_ROOF_Z0), Vector3(BAY_X1 - 0.10, BAY_ROOF_BOT + 0.26, BAY_ROOF_Z1), slate, true)
		_box(accent, Vector3(BAY_X0 + 0.15, BAY_ROOF_BOT - 0.014, BAY_ROOF_Z1 - 0.22), Vector3(BAY_X1 - 0.35, BAY_ROOF_BOT, BAY_ROOF_Z1 - 0.15), cyan_strip, false)
		for cz: float in [-4.10, -0.55, 3.00]:
			_box(metal, Vector3(12.15, DECK_Y, cz - 0.10), Vector3(12.35, BAY_ROOF_BOT, cz + 0.10), dark_trim, true)
			_box(metal, Vector3(12.10, DECK_Y, cz - 0.15), Vector3(12.40, DECK_Y + 0.22, cz + 0.15), steel, false)

		# Marked parking bays P-01 (x=8.10) and P-02 (x=10.75)
		for bx: float in [8.10, 10.75]:
			# Bay side stripes (+3 mm above asphalt deck, zero collision)
			for side: float in [-1.05, 1.05]:
				_quad(matte, Vector3(bx + side, DECK_Y + 0.004, -0.60), Vector3(0.045, 0, 0), Vector3(0, 0, 2.55), Vector3.UP, Color("#dce7ee"))
			_quad(matte, Vector3(bx, DECK_Y + 0.004, -3.15), Vector3(1.05, 0, 0), Vector3(0, 0, 0.045), Vector3.UP, Color("#dce7ee"))
			_quad(accent, Vector3(bx, DECK_Y + 0.005, 1.95), Vector3(0.95, 0, 0), Vector3(0, 0, 0.045), Vector3.UP, cyan_strip)
			# Wheel stop bumper
			_box(concrete, Vector3(bx - 0.88, DECK_Y, -3.44), Vector3(bx + 0.88, DECK_Y + 0.12, -3.22), Color("#36424a"), true)
			# Inductive charging / diagnostic totem
			_box(metal, Vector3(bx - 0.22, DECK_Y, -4.30), Vector3(bx + 0.22, DECK_Y + 1.56, -4.02), dark_trim, true)
			_box(accent, Vector3(bx - 0.14, DECK_Y + 0.96, -4.02), Vector3(bx + 0.14, DECK_Y + 1.38, -4.00), cyan_strip, false)
			_box(det_near_metal, Vector3(bx - 0.26, DECK_Y + 1.56, -4.34), Vector3(bx + 0.26, DECK_Y + 1.66, -3.96), steel, false)
			_box(det_near_accent, Vector3(bx - 0.20, DECK_Y + 0.26, -4.01), Vector3(bx + 0.20, DECK_Y + 0.31, -3.995), cyan_strip, false)

		# Small solar panel arrays on carport roof (LOD near detail)
		for px: float in [7.40, 9.50, 11.40]:
			_box(det_near_metal, Vector3(px - 0.78, BAY_ROOF_BOT + 0.26, -3.60), Vector3(px + 0.78, BAY_ROOF_BOT + 0.36, 2.20), Color("#1f2e3b"), false)

	# ---------------------------------------------------------
	# 6. Interior Finishes (Wainscot, Ceiling Fixtures, Strips)
	# ---------------------------------------------------------
	# Acoustic wood wainscot along solid lower interior wall bands
	_quad(wood, Vector3(-2.40, FLOOR_Y + 0.45, A_N + WALL + 0.008), Vector3(4.0, 0, 0), Vector3(0, 0.45, 0), Vector3.BACK, wood_tint, 1.2)
	_quad(wood, Vector3(A_E - WALL - 0.008, FLOOR_Y + 0.45, -2.50), Vector3(0, 0, 1.60), Vector3(0, 0.45, 0), Vector3.LEFT, wood_tint, 1.2)
	_quad(wood, Vector3(A_E - WALL - 0.008, FLOOR_Y + 0.45, 2.88), Vector3(0, 0, 1.20), Vector3(0, 0.45, 0), Vector3.LEFT, wood_tint, 1.2)
	_quad(wood, Vector3(B_W + 0.008, FLOOR_Y + 0.45, -2.50), Vector3(0, 0, 1.60), Vector3(0, 0.45, 0), Vector3.RIGHT, wood_tint, 1.2)
	_quad(wood, Vector3(B_W + 0.008, FLOOR_Y + 0.45, 2.52), Vector3(0, 0, 0.80), Vector3(0, 0.45, 0), Vector3.RIGHT, wood_tint, 1.2)
	_quad(wood, Vector3(B_E - WALL - 0.008, FLOOR_Y + 0.45, -3.00), Vector3(0, 0, 1.85), Vector3(0, 0.45, 0), Vector3.LEFT, wood_tint, 1.2)
	# Linear architectural ceiling light bars (unshaded emissive, zero GPU light cost)
	for lx: float in [-5.10, -0.50]:
		_quad(accent, Vector3(lx, A_CEIL - 0.008, -0.40), Vector3(0.08, 0, 0), Vector3(0, 0, 3.20), Vector3.DOWN, Color("#eef7fb"))
	_quad(accent, Vector3(-3.00, A_CEIL - 0.008, -3.30), Vector3(2.20, 0, 0), Vector3(0, 0, 0.08), Vector3.DOWN, Color("#eef7fb"))
	for lx: float in [3.10, 4.90]:
		_quad(accent, Vector3(lx, B_CEIL - 0.008, -1.20), Vector3(0.08, 0, 0), Vector3(0, 0, 3.00), Vector3.DOWN, Color("#eef7fb"))

	# ---------------------------------------------------------
	# 7. Interior Furniture — Waiting Area, Reception & Office
	# ---------------------------------------------------------
	# Waiting Area benches (wide open center >= 3.30 m x 2.80 m)
	_build_bench(wood, metal, matte, Vector3(-5.93, FLOOR_Y, 1.80), false, 2.00, wood_tint, dark_trim)
	_build_bench(wood, metal, matte, Vector3(-4.30, FLOOR_Y, 3.75), true, 2.00, wood_tint, dark_trim)
	# Corner architectural planter with stylized foliage block
	_box(concrete, Vector3(-6.24, FLOOR_Y, 3.36), Vector3(-5.54, FLOOR_Y + 0.56, 4.06), wall_mid, true)
	_box(matte, Vector3(-6.16, FLOOR_Y + 0.56, 3.44), Vector3(-5.62, FLOOR_Y + 0.60, 3.98), Color("#3b3025"), false)
	_box(matte, Vector3(-6.12, FLOOR_Y + 0.60, 3.48), Vector3(-5.66, FLOOR_Y + 1.04, 3.94), Color("#3f6f52"), false)
	# Digital queue & citizen report kiosk
	_box(metal, Vector3(-2.95, FLOOR_Y, 3.42), Vector3(-2.45, FLOOR_Y + 1.66, 3.92), dark_trim, true)
	_box(accent, Vector3(-2.89, FLOOR_Y + 0.88, 3.41), Vector3(-2.51, FLOOR_Y + 1.48, 3.425), cyan_strip, false)
	_box(det_near_metal, Vector3(-2.98, FLOOR_Y + 1.66, 3.39), Vector3(-2.42, FLOOR_Y + 1.72, 3.95), steel, false)
	# Wall alerts board between west windows
	_box(metal, Vector3(A_W + WALL, FLOOR_Y + 1.06, -1.06), Vector3(A_W + WALL + 0.06, FLOOR_Y + 2.28, 0.26), dark_trim, false)
	_quad(matte, Vector3(A_W + WALL + 0.065, FLOOR_Y + 1.67, -0.40), Vector3(0, 0, 0.60), Vector3(0, 0.54, 0), Vector3.RIGHT, Color("#243946"))

	# Reception L-shaped counter (staff aisle x in [-6.36, -5.10] = 1.26 m clear!)
	_box(matte, Vector3(-5.10, FLOOR_Y, -2.10), Vector3(-2.15, FLOOR_Y + 1.04, -1.42), slate, true)
	_box(wood, Vector3(-5.14, FLOOR_Y + 1.04, -2.12), Vector3(-2.11, FLOOR_Y + 1.10, -1.38), wood_tint, false)
	_box(matte, Vector3(-2.75, FLOOR_Y, -3.55), Vector3(-2.15, FLOOR_Y + 1.04, -2.10), slate, true)
	_box(wood, Vector3(-2.77, FLOOR_Y + 1.04, -3.57), Vector3(-2.13, FLOOR_Y + 1.10, -2.08), wood_tint, false)
	_box(accent, Vector3(-5.02, FLOOR_Y + 0.88, -1.418), Vector3(-2.22, FLOOR_Y + 0.94, -1.405), cyan_strip, false)
	# Security glass partition above reception with open central speaking window [-4.05, -3.15]
	_box(glass, Vector3(-5.08, FLOOR_Y + 1.10, -1.56), Vector3(-4.05, FLOOR_Y + 1.76, -1.53), glass_tint, true)
	_box(glass, Vector3(-3.15, FLOOR_Y + 1.10, -1.56), Vector3(-2.18, FLOOR_Y + 1.76, -1.53), glass_tint, true)
	_box(metal, Vector3(-5.10, FLOOR_Y + 1.76, -1.58), Vector3(-2.15, FLOOR_Y + 1.81, -1.51), dark_trim, false)
	# Guard monitors (LOD near detail) & ergonomic guard chair (pushed back for clear post)
	for mx: float in [-4.05, -3.25]:
		_box(det_near_metal, Vector3(mx - 0.24, FLOOR_Y + 1.18, -1.94), Vector3(mx + 0.24, FLOOR_Y + 1.48, -1.89), dark_trim, false)
		_box(det_near_metal, Vector3(mx - 0.04, FLOOR_Y + 1.10, -1.95), Vector3(mx + 0.04, FLOOR_Y + 1.18, -1.88), steel, false)
		_box(det_near_accent, Vector3(mx - 0.20, FLOOR_Y + 1.22, -1.945), Vector3(mx + 0.20, FLOOR_Y + 1.44, -1.938), cyan_strip, false)
	_build_chair(metal, matte, det_near_metal, Vector3(-3.65, FLOOR_Y, -3.38), Vector3(0.0, 0.0, 1.0), dark_trim, Color("#243946"))
	# Civic backdrop panel + 3D shield behind reception (sits cleanly below raised clerestory sill 2.58)
	_box(metal, Vector3(-5.05, FLOOR_Y + 1.04, A_N + WALL), Vector3(-2.25, 2.50, A_N + WALL + 0.05), dark_trim, false)
	_box(accent, Vector3(-4.95, 2.42, A_N + WALL + 0.052), Vector3(-2.35, 2.46, A_N + WALL + 0.062), cyan_strip, false)
	_add_shield_emblem(metal, accent, Vector3(-3.65, FLOOR_Y + 1.98, A_N + WALL + 0.065), 0.19, false)

	# Tactical Office — Patrol Lockers, Duty Console, Commander Desk & Wall Map
	# 4 patrol lockers (south-east corner)
	_box(metal, Vector3(5.34, FLOOR_Y, 1.85), Vector3(5.92, FLOOR_Y + 1.95, 3.22), steel, true)
	for lz: float in [2.19, 2.53, 2.87]:
		_box(det_near_metal, Vector3(5.32, FLOOR_Y + 0.08, lz - 0.01), Vector3(5.345, FLOOR_Y + 1.88, lz + 0.01), dark_trim, false)
	# Duty console under front ribbon window
	_box(metal, Vector3(2.55, FLOOR_Y, 2.82), Vector3(4.45, FLOOR_Y + 0.78, 3.32), dark_trim, true)
	_box(wood, Vector3(2.52, FLOOR_Y + 0.78, 2.80), Vector3(4.48, FLOOR_Y + 0.83, 3.34), wood_tint, false)
	_box(det_near_metal, Vector3(3.15, FLOOR_Y + 0.83, 3.12), Vector3(3.85, FLOOR_Y + 1.24, 3.18), dark_trim, false)
	_box(det_near_accent, Vector3(3.20, FLOOR_Y + 0.88, 3.11), Vector3(3.80, FLOOR_Y + 1.19, 3.125), cyan_strip, false)
	# Armored filing cabinets (north-west back wall)
	_box(metal, Vector3(1.90, FLOOR_Y, -4.92), Vector3(2.95, FLOOR_Y + 1.38, -4.38), slate, true)
	# Commander tactical desk
	_box(metal, Vector3(3.15, FLOOR_Y, -3.25), Vector3(4.85, FLOOR_Y + 0.76, -2.55), dark_trim, true)
	_box(wood, Vector3(3.10, FLOOR_Y + 0.76, -3.28), Vector3(4.90, FLOOR_Y + 0.82, -2.52), wood_tint, false)
	_box(accent, Vector3(3.22, FLOOR_Y + 0.62, -2.548), Vector3(4.78, FLOOR_Y + 0.67, -2.535), cyan_strip, false)
	# Holographic multi-screen console on commander desk (LOD near detail, slim rear status strip)
	for hx: float in [3.55, 4.00, 4.45]:
		_box(det_near_metal, Vector3(hx - 0.19, FLOOR_Y + 0.89, -3.02), Vector3(hx + 0.19, FLOOR_Y + 1.22, -2.98), dark_trim, false)
		_box(det_near_accent, Vector3(hx - 0.16, FLOOR_Y + 0.92, -3.026), Vector3(hx + 0.16, FLOOR_Y + 1.19, -3.018), cyan_strip, false)
		_box(det_near_accent, Vector3(hx - 0.12, FLOOR_Y + 1.16, -2.982), Vector3(hx + 0.12, FLOOR_Y + 1.185, -2.974), cyan_strip, false)
	# Commander chair (pushed north so CommanderDeskPost at z=-3.62 clears desk & chair cleanly)
	_build_chair(metal, matte, det_near_metal, Vector3(4.00, FLOOR_Y, -4.24), Vector3(0.0, 0.0, 1.0), dark_trim, Color("#1f3340"))
	# Visitor chair (east offset so OfficeVisitorSpot clears freely)
	_build_chair(metal, matte, det_near_metal, Vector3(4.58, FLOOR_Y, -1.50), Vector3(-0.3, 0.0, -1.0), dark_trim, Color("#334854"))
	# Luminous tactical wall map of Aurora Sector (east wall — clean title header above district grid)
	_box(metal, Vector3(B_E - WALL - 0.06, FLOOR_Y + 0.96, -3.58), Vector3(B_E - WALL, FLOOR_Y + 2.34, -2.09), dark_trim, false)
	_quad(matte, Vector3(B_E - WALL - 0.064, FLOOR_Y + 1.65, -2.835), Vector3(0, 0, 0.69), Vector3(0, 0.63, 0), Vector3.LEFT, Color("#102430"))
	# Grid avenues + sector zone blocks sitting below title at FLOOR_Y + 2.08
	_quad(accent, Vector3(B_E - WALL - 0.068, FLOOR_Y + 1.48, -2.835), Vector3(0, 0, 0.56), Vector3(0, 0.018, 0), Vector3.LEFT, cyan_strip)
	_quad(accent, Vector3(B_E - WALL - 0.068, FLOOR_Y + 1.48, -2.835), Vector3(0, 0, 0.018), Vector3(0, 0.36, 0), Vector3.LEFT, cyan_strip)
	_quad(matte, Vector3(B_E - WALL - 0.066, FLOOR_Y + 1.64, -3.14), Vector3(0, 0, 0.18), Vector3(0, 0.10, 0), Vector3.LEFT, Color("#1f5a75"))
	_quad(matte, Vector3(B_E - WALL - 0.066, FLOOR_Y + 1.31, -2.52), Vector3(0, 0, 0.22), Vector3(0, 0.11, 0), Vector3.LEFT, Color("#1f5a75"))
	_quad(matte, Vector3(B_E - WALL - 0.066, FLOOR_Y + 1.66, -2.56), Vector3(0, 0, 0.14), Vector3(0, 0.12, 0), Vector3.LEFT, Color("#24748f"))

	# V50: a distinct Alba-inspired architectural crown, mounted on the
	# original solid atrium parapet. It reuses both existing LOD batches,
	# not new surfaces, lights, colliders or textures.
	_build_alba_crown(det_near_metal, det_near_accent, false)
	_build_alba_crown(det_far_metal, det_far_accent, true)

	# ---------------------------------------------------------
	# 8. Commit Shared Meshes & Explicit 2-Level Detail LOD
	# ---------------------------------------------------------
	var main_mesh := ArrayMesh.new()
	var main_surfaces: Array[SurfaceTool] = [concrete, pave, wood, metal, matte, accent, glass]
	if enable_parking_bay:
		main_surfaces.append(asphalt)
	for st: SurfaceTool in main_surfaces:
		st.generate_tangents()
		st.commit(main_mesh)

	main_mesh_inst = MeshInstance3D.new()
	main_mesh_inst.name = "PoliceStationMesh"
	main_mesh_inst.mesh = main_mesh
	main_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(main_mesh_inst)

	detail_near_mesh = ArrayMesh.new()
	det_near_metal.commit(detail_near_mesh)
	det_near_accent.commit(detail_near_mesh)

	detail_far_mesh = ArrayMesh.new()
	det_far_metal.commit(detail_far_mesh)
	det_far_accent.commit(detail_far_mesh)

	detail_mesh_inst = MeshInstance3D.new()
	detail_mesh_inst.name = "DetailLODMeshInstance"
	detail_mesh_inst.mesh = detail_near_mesh
	detail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(detail_mesh_inst)

	_base_triangles = _count_mesh_tris(main_mesh)
	_detail_near_tris = _count_mesh_tris(detail_near_mesh)
	_detail_far_tris = _count_mesh_tris(detail_far_mesh)

	# Open portal only; no moving leaves or collision state.
	triangles_near = _base_triangles + _detail_near_tris
	triangles_far = _base_triangles + _detail_far_tris
	selected_triangles = triangles_near
	surface_count = main_mesh.get_surface_count() + detail_near_mesh.get_surface_count()

	# ---------------------------------------------------------
	# 10. Signage (Non-billboard, Attached to Architecture)
	# ---------------------------------------------------------
	_build_sign("title", station_title, Vector3(-0.45, CANOPY_BOT + 0.25, CANOPY_Z1 + 0.145), 0.0, 62, 0.0038, Color("#f4f9fc"))
	_build_sign("subtitle", station_subtitle, Vector3(-0.45, CANOPY_BOT + 0.08, CANOPY_Z1 + 0.145), 0.0, 38, 0.0026, Color("#9fe2f7"))
	_build_sign("reception", "ATENCIÓN CIUDADANA\nGUARDIA · TURNOS", Vector3(-3.65, FLOOR_Y + 1.50, A_N + WALL + 0.070), 0.0, 44, 0.0032, Color("#eef7fa"))
	_build_sign("alerts", "ALERTAS Y\nPROTOCOLOS\nAURORA", Vector3(A_W + WALL + 0.072, FLOOR_Y + 1.68, -0.40), PI * 0.5, 42, 0.0029, Color("#d6f0f8"))
	_build_sign("map", "SECTOR AURORA · MAPA TÁCTICO", Vector3(B_E - WALL - 0.076, FLOOR_Y + 2.08, -2.835), -PI * 0.5, 32, 0.0021, Color("#b0e8fa"))
	if enable_parking_bay:
		_build_sign("bay01", "PATRULLA P-01", Vector3(8.10, BAY_ROOF_BOT + 0.13, BAY_ROOF_Z1 + 0.03), 0.0, 52, 0.0034, Color("#f0f8fc"))
		_build_sign("bay02", "PATRULLA P-02", Vector3(10.75, BAY_ROOF_BOT + 0.13, BAY_ROOF_Z1 + 0.03), 0.0, 52, 0.0034, Color("#f0f8fc"))

	# No dynamic interior lights in mobile pilot.

	# ---------------------------------------------------------
	# 12. Future Integration Markers (Service, Patrol, Parking)
	# ---------------------------------------------------------
	_build_markers()

	_built = true
	_update_lod(true)


# Original Alba motif: two climbing faceted metal wings, a recessed
# blue-green seed of light, and a roof-mounted structural foot.
# The actual parapet ends at y=4.52; all new material intersects it at
# y=4.38..4.52, above and behind the existing canopy signs.
func _build_alba_crown(metal: SurfaceTool, accent: SurfaceTool, far: bool) -> void:
	var graphite := Color("#263d48")
	var steel := Color("#587780")
	var facet := Color("#376369")
	var edge := Color("#82a6a5")
	var light := Color(0.72, 1.0, 0.77)
	# One continuous foot attaches the assembly across the solid roof/crest.
	_box(metal, Vector3(-3.39,4.38,4.07),Vector3(1.79,4.64,4.52),graphite,false)
	var left: Array[Vector2] = [Vector2(-3.25,4.57),Vector2(-1.39,4.57),Vector2(-1.15,5.12),Vector2(-1.75,5.54),Vector2(-3.25,4.86)]
	var right: Array[Vector2] = []
	for i in range(left.size()-1,-1,-1):
		right.append(Vector2(-1.60-left[i].x,left[i].y))
	for wing: Array[Vector2] in [left,right]:
		_crown_prism(metal,wing,4.10,4.56 if far else 4.62,0.0 if far else 0.12,steel,graphite,edge)
	# A compact solid mount holds the luminous seed between the two wings.
	_box(metal,Vector3(-1.00,4.49,4.18),Vector3(-0.60,4.77,4.57),graphite,false)
	var jewel: Array[Vector2] = [Vector2(-0.8,4.65),Vector2(-0.43,5.05),Vector2(-0.8,5.49),Vector2(-1.17,5.05)]
	_crown_prism(metal,jewel,4.16,4.61,0.0 if far else 0.09,facet,graphite,edge)
	var core: Array[Vector2] = [Vector2(-0.8,4.77),Vector2(-0.56,5.05),Vector2(-0.8,5.37),Vector2(-1.04,5.05)]
	# The small glass-like accent is physically seated in the front housing.
	# It is unshaded like the existing architectural trim; no light emitted.
	_crown_prism(accent,core,4.605,4.665,0.0,light,Color(0.50,.70,.60),light)
	if not far:
		# A second shallow raised facet on each wing gives architectural depth
		# at close range, rather than adding a flat decal/logo.
		var left_panel: Array[Vector2] = [Vector2(-2.98,4.83),Vector2(-1.80,5.35),Vector2(-1.42,5.09),Vector2(-1.64,4.77)]
		var right_panel: Array[Vector2] = []
		for i in range(left_panel.size()-1,-1,-1):
			right_panel.append(Vector2(-1.60-left_panel[i].x,left_panel[i].y))
		for panel: Array[Vector2] in [left_panel,right_panel]:
			_crown_prism(metal,panel,4.605,4.70,.055,facet,graphite,edge)
		# Two shallow seat brackets and two tiny cyan inlays, physically
		# interlocked into the foot, away from the support paths and signage.
		for x: float in [-2.70,1.10]:
			_box(metal,Vector3(x-.12,4.38,4.00),Vector3(x+.12,4.72,4.45),steel,false)
			_box(accent,Vector3(x-.08,4.53,4.510),Vector3(x+.08,4.58,4.536),light,false)

# Convex polygon extrusion with finite front/back/side normals and an
# optional shallow bevel in the existing metal material. All surfaces use
# the same batched vertex attributes and clockwise Godot face convention.
func _crown_prism(st: SurfaceTool, poly: Array[Vector2], back: float, front: float, bevel: float, color: Color, side_color: Color, edge_color: Color) -> void:
	var center:=Vector2.ZERO
	for p: Vector2 in poly:center+=p
	center/=float(poly.size())
	var inner: Array[Vector2]=[]
	for p: Vector2 in poly:inner.append(p.lerp(center,bevel))
	var outer_z:=front if bevel<=0.0 else front-0.055
	for i in range(1,poly.size()-1):
		_tri_list(st,[Vector3(poly[0].x,poly[0].y,back),Vector3(poly[i].x,poly[i].y,back),Vector3(poly[i+1].x,poly[i+1].y,back)],Vector3.FORWARD,side_color,1.0)
		_tri_list(st,[Vector3(inner[0].x,inner[0].y,front),Vector3(inner[i].x,inner[i].y,front),Vector3(inner[i+1].x,inner[i+1].y,front)],Vector3.BACK,color,1.0)
	for i in range(poly.size()):
		var j:=(i+1)%poly.size()
		var a:=Vector3(poly[i].x,poly[i].y,back)
		var b:=Vector3(poly[j].x,poly[j].y,back)
		var c:=Vector3(poly[j].x,poly[j].y,outer_z)
		var d:=Vector3(poly[i].x,poly[i].y,outer_z)
		var side_n:=(b-a).cross(c-a).normalized()
		var xy_out:=(poly[i]+poly[j])*.5-center
		if side_n.dot(Vector3(xy_out.x,xy_out.y,0))<0:side_n=-side_n
		_tri_list(st,[a,b,c,a,c,d],side_n,side_color,1.0)
		if bevel>0.0:
			var e:=Vector3(inner[j].x,inner[j].y,front)
			var f:=Vector3(inner[i].x,inner[i].y,front)
			var edge_n:=(c-d).cross(f-d).normalized()
			if edge_n.z<0:edge_n=-edge_n
			_tri_list(st,[d,c,e,d,e,f],edge_n,edge_color,1.0)


func _build_bench(wood_st: SurfaceTool, metal_st: SurfaceTool, _matte_st: SurfaceTool, center: Vector3, along_x: bool, length_: float, wood_col: Color, frame_col: Color) -> void:
	var hs := Vector3(length_ * 0.5, 0.0, 0.26) if along_x else Vector3(0.26, 0.0, length_ * 0.5)
	_box(wood_st, center + Vector3(-hs.x, 0.42, -hs.z), center + Vector3(hs.x, 0.49, hs.z), wood_col, true, 1.2)
	# Backrest against wall side
	if along_x:
		_box(wood_st, center + Vector3(-hs.x, 0.50, 0.17), center + Vector3(hs.x, 0.86, 0.24), wood_col.darkened(0.08), true, 1.2)
		for lx: float in [-hs.x + 0.16, hs.x - 0.16]:
			_box(metal_st, center + Vector3(lx - 0.04, 0.0, -0.20), center + Vector3(lx + 0.04, 0.42, 0.20), frame_col, false)
	else:
		_box(wood_st, center + Vector3(-0.24, 0.50, -hs.z), center + Vector3(-0.17, 0.86, hs.z), wood_col.darkened(0.08), true, 1.2)
		for lz: float in [-hs.z + 0.16, hs.z - 0.16]:
			_box(metal_st, center + Vector3(-0.20, 0.0, lz - 0.04), center + Vector3(0.20, 0.42, lz + 0.04), frame_col, false)


func _build_chair(metal_st: SurfaceTool, matte_st: SurfaceTool, detail_st: SurfaceTool, pos: Vector3, facing: Vector3, frame_col: Color, pad_col: Color) -> void:
	var back_dir := -facing.normalized()
	_box(matte_st, pos + Vector3(-0.26, 0.44, -0.26), pos + Vector3(0.26, 0.52, 0.26), pad_col, true)
	_box(metal_st, pos + Vector3(-0.05, 0.08, -0.05), pos + Vector3(0.05, 0.44, 0.05), frame_col, false)
	_box(detail_st, pos + Vector3(-0.22, 0.0, -0.04), pos + Vector3(0.22, 0.08, 0.04), frame_col, false)
	_box(detail_st, pos + Vector3(-0.04, 0.0, -0.22), pos + Vector3(0.04, 0.08, 0.22), frame_col, false)
	var b_off := Vector3(back_dir.x * 0.22, 0.0, back_dir.z * 0.22)
	_box(matte_st, pos + b_off + Vector3(-0.24, 0.54, -0.06), pos + b_off + Vector3(0.24, 0.98, 0.06), pad_col.lightened(0.05), true)


func _add_shield_emblem(metal_st: SurfaceTool, accent_st: SurfaceTool, center: Vector3, radius: float, solid: bool) -> void:
	_box(metal_st, center + Vector3(-radius * 0.78, -radius * 0.85, -0.015), center + Vector3(radius * 0.78, radius * 0.85, 0.015), Color("#1e313d"), solid)
	_box(accent_st, center + Vector3(-radius * 0.52, -radius * 0.58, 0.016), center + Vector3(radius * 0.52, radius * 0.58, 0.025), Color.WHITE, false)
	_box(metal_st, center + Vector3(-radius * 0.20, -radius * 0.22, 0.026), center + Vector3(radius * 0.20, radius * 0.22, 0.032), Color("#0d222e"), false)


func _build_sign(key: String, txt: String, pos: Vector3, rot_y: float, font_sz: int, px_sz: float, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.name = "Sign_" + key
	lbl.text = txt
	lbl.position = pos
	lbl.rotation.y = rot_y
	lbl.font_size = font_sz
	lbl.pixel_size = px_sz
	lbl.outline_size = 5
	lbl.outline_modulate = Color("#0c1c26")
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lbl)
	_signs[key] = lbl


func _sync_signs() -> void:
	if _signs.has("title") and is_instance_valid(_signs["title"]):
		_signs["title"].text = station_title
	if _signs.has("subtitle") and is_instance_valid(_signs["subtitle"]):
		_signs["subtitle"].text = station_subtitle


func _build_markers() -> void:
	service_points_root = Node3D.new()
	service_points_root.name = "ServicePoints"
	add_child(service_points_root)
	var service_defs := [
		["ReceptionOfficerPost", Vector3(-3.65, FLOOR_Y, -2.55), 0.0, "officer_desk"],
		["ReceptionCitizenSpot", Vector3(-3.65, FLOOR_Y, -0.78), PI, "citizen_counter"],
		["WaitingSeatWest", Vector3(-5.25, FLOOR_Y, 1.80), PI * 0.5, "waiting"],
		["WaitingSeatSouth", Vector3(-4.30, FLOOR_Y, 3.02), 0.0, "waiting"],
		["InfoKioskSpot", Vector3(-2.70, FLOOR_Y, 2.92), PI, "kiosk"],
		["CommanderDeskPost", Vector3(4.00, FLOOR_Y, -3.62), 0.0, "commander_desk"],
		["OfficeVisitorSpot", Vector3(3.65, FLOOR_Y, -1.95), PI, "visitor"],
		["DutyLockerSpot", Vector3(4.82, FLOOR_Y, 2.54), PI * 0.5, "lockers"],
	]
	for d: Array in service_defs:
		_add_marker(service_points_root, d[0], d[1], d[2], {"role": d[3]})

	patrol_points_root = Node3D.new()
	patrol_points_root.name = "PatrolPoints"
	add_child(patrol_points_root)
	var patrol_defs := [
		["PatrolPlazaEntry", Vector3(-0.80, 0.0, 7.60), PI],
		["PatrolPorticoThreshold", Vector3(-0.80, FLOOR_Y, 4.80), PI],
		["PatrolLobbyCenter", Vector3(-0.80, FLOOR_Y, 1.10), PI],
		["PatrolWaitingCheck", Vector3(-4.10, FLOOR_Y, 1.20), -PI * 0.5],
		["PatrolReceptionFront", Vector3(-3.65, FLOOR_Y, -0.78), PI],
		["PatrolOfficeCheck", Vector3(3.20, FLOOR_Y, 0.70), PI * 0.5],
	]
	for p: Array in patrol_defs:
		_add_marker(patrol_points_root, p[0], p[1], p[2], {"kind": "waypoint"})

	parking_points_root = Node3D.new()
	parking_points_root.name = "ParkingPoints"
	add_child(parking_points_root)
	if enable_parking_bay:
		_add_marker(patrol_points_root, "PatrolSideThreshold", Vector3(5.30, FLOOR_Y, 0.70), PI * 0.5, {"kind": "waypoint"})
		_add_marker(patrol_points_root, "PatrolCarportWalkway", Vector3(6.62, DECK_Y, 2.60), 0.0, {"kind": "waypoint"})
		_add_marker(parking_points_root, "PatrolBay01", Vector3(8.10, DECK_Y, -0.60), 0.0, {"bay_size": Vector3(2.2, 2.2, 5.2), "vehicle_class": "patrol_unit", "bay_id": "P-01"})
		_add_marker(parking_points_root, "PatrolBay02", Vector3(10.75, DECK_Y, -0.60), 0.0, {"bay_size": Vector3(2.2, 2.2, 5.2), "vehicle_class": "patrol_unit", "bay_id": "P-02"})
		_add_marker(parking_points_root, "PatrolDrivewayEntry", Vector3(9.42, 0.0, 7.20), PI, {"vehicle_class": "patrol_entry"})


func _add_marker(parent: Node3D, m_name: String, pos: Vector3, rot_y: float, meta: Dictionary) -> Marker3D:
	var mk := Marker3D.new()
	mk.name = m_name
	mk.position = pos
	mk.rotation.y = rot_y
	for k in meta.keys():
		mk.set_meta(str(k), meta[k])
	parent.add_child(mk)
	return mk


func _apply_lod(use_far: bool, force: bool = false) -> void:
	if not is_instance_valid(detail_mesh_inst):
		return
	if not force and lod_far_active == use_far:
		return
	lod_far_active = use_far
	detail_mesh_inst.mesh = detail_far_mesh if use_far else detail_near_mesh
	selected_triangles = triangles_far if use_far else triangles_near


func _update_lod(force: bool = false) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(detail_mesh_inst):
		return
	if quality_mode == 2:
		_apply_lod(false, force)
		return
	var dist := 0.0
	var has_obs := false
	if is_instance_valid(_observer):
		dist = _footprint_distance(_observer.global_position)
		has_obs = true
	if is_instance_valid(_camera):
		var c_dist := _footprint_distance(_camera.global_position)
		dist = minf(dist, c_dist) if has_obs else c_dist
		has_obs = true
	if not has_obs:
		_apply_lod(false, force)
		return
	var enter_m: float = 20.0 if quality_mode == 0 else 30.0
	var exit_m: float = 16.5 if quality_mode == 0 else 25.0
	if lod_far_active and dist <= exit_m:
		_apply_lod(false, force)
	elif not lod_far_active and dist >= enter_m:
		_apply_lod(true, force)
	elif force:
		_apply_lod(lod_far_active, true)


func _footprint_distance(world_point: Vector3) -> float:
	var p := to_local(world_point)
	var right := BAY_X1 if enable_parking_bay else B_E
	var q := Vector3(clampf(p.x, A_W - 0.22, right), clampf(p.y, PLINTH_BOTTOM, 6.0), clampf(p.z, A_N - 0.08, 6.65))
	return p.distance_to(q)

var _lod_clock := 0.0
func _process(dt: float) -> void:
	_lod_clock += dt
	if _lod_clock >= 0.2:
		_lod_clock = 0.0
		_update_lod(false)
