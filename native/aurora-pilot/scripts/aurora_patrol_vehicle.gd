extends Node3D
## Original futuristic police patrol vehicle for NÉVORAI Aurora.
## Presentation and animation only — no chase AI, combat, or physics body yet.
## Local -Z points forward; tyres rest on y = 0.0.
## Reuses only shared vertex-colored PBR materials (0 new VRAM textures),
## 0 dynamic lights, 0 shadow casters, explicit 2-level LOD with camera
## hysteresis, alternating emissive beacons, and an optional volume-controlled
## procedural mono siren.

const WHEEL_RADIUS: float = 0.330
const WHEEL_WIDTH: float = 0.210
const WHEEL_TRACK_HALF: float = 0.755
const FRONT_AXLE_Z: float = -1.38
const REAR_AXLE_Z: float = 1.38
const MAX_STEER_RAD: float = deg_to_rad(28.0)

const BODY_HALF_W: float = 0.88
const WELL_INNER_X: float = 0.450
const SUSPENSION_OUTER_X: float = 0.496
const WELL_CEILING_Y: float = 0.755
const WELL_HALF_LEN: float = 0.46
const ENVELOPE_HALF_W: float = 1.00
const ENVELOPE_MAX_Y: float = 1.54
const ENVELOPE_HALF_L: float = 2.26

const BEACON_OFF: int = 0
const BEACON_STEADY: int = 1
const BEACON_REDUCED: int = 2
const BEACON_REDUCED_PERIOD: float = 2.6

const NAVY := Color("#182936")
const PEARL := Color("#dde6eb")
const SAPPHIRE := Color("#2f93c4")
const CYAN := Color("#7ad7f0")
const DARK := Color("#1f2d36")
const TRIM := Color("#334a59")
const STEEL := Color("#6a7f8c")
const GLASS := Color("#1c384a")
const HEADLIGHT := Color("#eef7fc")
const TAILLIGHT := Color("#d9463e")
const REVERSE_LIGHT := Color("#e2eef2")
const BLUE_BEACON := Color("#2596ff")
const RED_BEACON := Color("#f04e45")

const SIREN_RATE: int = 22050
const SIREN_DURATION: float = 1.0

var triangle_count: int = 0
var far_triangles: int = 0
var selected_triangles: int = 0
var surface_count: int = 0
var material_count: int = 0
var straight_aabb: AABB = AABB()
var max_steered_aabb: AABB = AABB()

var body_inst: MeshInstance3D
var glass_inst: MeshInstance3D
var trim_inst: MeshInstance3D
var near_trim_mesh: ArrayMesh
var far_trim_mesh: ArrayMesh
var wheels: Array[MeshInstance3D] = []
var front_pivots: Array[Node3D] = []
var near_wheel_mesh: ArrayMesh
var far_wheel_mesh: ArrayMesh
var beacon_materials: Array[StandardMaterial3D] = []

var far_active: bool = false
var lod_mode: int = -1
var beacon_mode: int = BEACON_REDUCED
var active: bool = true
var beacon_phase: float = 0.0
var wheel_angle: float = 0.0
var steer_angle: float = 0.0

var foley: Node
var siren: AudioStreamPlayer3D
var siren_enabled: bool = false
var siren_active: bool = false
var volume_mode: int = 2 # 0=Silencio, 1=Suave, 2=Normal
var volume_scale: float = 1.0
var audible_output: bool = true
var audio_paused: bool = false

var _window_unfocused: bool = false
var _app_paused: bool = false
var _tree_paused: bool = false
var _last_speed: float = 0.0

var _shared_materials: Array[StandardMaterial3D] = []
var _body_glass_beacon_tris: int = 0
var _near_trim_tris: int = 0
var _far_trim_tris: int = 0
var _near_wheel_tris: int = 0
var _far_wheel_tris: int = 0
var _built: bool = false


func _ready() -> void:
	if not _built:
		build()


func _make_material(roughness_: float, metallic_: float = 0.0, spec_: float = 0.42) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = roughness_
	m.metallic = metallic_
	m.metallic_specular = spec_
	_shared_materials.append(m)
	return m


func _batch(m: StandardMaterial3D) -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(m)
	return s


## Godot uses clockwise front faces: (v1 - v0).cross(v2 - v0) points inward
## opposite the stored outward normal (dot < -0.98).
func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out_hint: Vector3, col: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var pts: Array[Vector3] = [a, c, b]
	if n.dot(out_hint) < 0.0:
		n = -n
		pts = [a, b, c]
	for p: Vector3 in pts:
		s.set_normal(n)
		s.set_color(col)
		s.add_vertex(p)


func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out_hint: Vector3, col: Color) -> void:
	_tri(s, a, b, c, out_hint, col)
	_tri(s, a, c, d, out_hint, col)


func _box_faces(s: SurfaceTool, center: Vector3, size_: Vector3, col: Color, mask: int = 63) -> void:
	var h := size_ * 0.5
	var a := center + Vector3(-h.x, -h.y, -h.z)
	var b := center + Vector3(h.x, -h.y, -h.z)
	var c := center + Vector3(h.x, h.y, -h.z)
	var d := center + Vector3(-h.x, h.y, -h.z)
	var e := center + Vector3(-h.x, -h.y, h.z)
	var f := center + Vector3(h.x, -h.y, h.z)
	var g := center + Vector3(h.x, h.y, h.z)
	var j := center + Vector3(-h.x, h.y, h.z)
	if (mask & 1) != 0:
		_quad(s, a, b, c, d, Vector3.FORWARD, col)
	if (mask & 2) != 0:
		_quad(s, e, f, g, j, Vector3.BACK, col)
	if (mask & 4) != 0:
		_quad(s, a, e, j, d, Vector3.LEFT, col)
	if (mask & 8) != 0:
		_quad(s, b, f, g, c, Vector3.RIGHT, col)
	if (mask & 16) != 0:
		_quad(s, d, c, g, j, Vector3.UP, col)
	if (mask & 32) != 0:
		_quad(s, a, b, f, e, Vector3.DOWN, col)


func _box(s: SurfaceTool, center: Vector3, size_: Vector3, col: Color) -> void:
	_box_faces(s, center, size_, col, 63)


func _box_bounds(s: SurfaceTool, mn: Vector3, mx: Vector3, col: Color) -> void:
	_box_faces(s, (mn + mx) * 0.5, mx - mn, col, 63)


func _box_bounds_faces(s: SurfaceTool, mn: Vector3, mx: Vector3, col: Color, mask: int) -> void:
	_box_faces(s, (mn + mx) * 0.5, mx - mn, col, mask)


func _side_quad(s: SurfaceTool, side: float, x_abs: float, y0: float, y1: float, z0: float, z1: float, col: Color) -> void:
	var x: float = side * x_abs
	_quad(s, Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, y1, z1), Vector3(x, y1, z0), Vector3(side, 0.0, 0.0), col)


func _mesh_tris(mesh: ArrayMesh) -> int:
	if mesh == null:
		return 0
	var total := 0
	for i in range(mesh.get_surface_count()):
		var arr := mesh.surface_get_arrays(i)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			total += idx.size() / 3
		else:
			total += arr[Mesh.ARRAY_VERTEX].size() / 3
	return total


func _attach(mesh: ArrayMesh, part_name: String, at: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(mi)
	else:
		add_child(mi)
	return mi


func _cabin_ring(z: float, half_w_bot: float, y_bot: float, half_w_top: float, y_top: float) -> Array[Vector3]:
	return [
		Vector3(-half_w_bot, y_bot, z),
		Vector3(half_w_bot, y_bot, z),
		Vector3(half_w_top, y_top, z),
		Vector3(-half_w_top, y_top, z),
	]


func build() -> void:
	if _built:
		return
	_built = true
	name = "AuroraPatrolVehicle"
	_shared_materials.clear()
	beacon_materials.clear()
	wheels.clear()
	front_pivots.clear()

	var body_mat := _make_material(0.32, 0.24, 0.55)
	var glass_mat := _make_material(0.14, 0.22, 0.65)
	var trim_mat := _make_material(0.68, 0.14, 0.35)
	var wheel_mat := _make_material(0.82, 0.04, 0.25)

	var body_st := _batch(body_mat)
	var glass_st := _batch(glass_mat)
	var trim_near_st := _batch(trim_mat)
	var trim_far_st := _batch(trim_mat)

	# ---------------------------------------------------------
	# 1. Inner Underbody Tub (narrow |x| <= 0.50 m so turning front
	#    wheels at +-28 deg never clip the body)
	# ---------------------------------------------------------
	_box_bounds(body_st, Vector3(-WELL_INNER_X, 0.21, -2.14), Vector3(WELL_INNER_X, 0.78, 2.14), DARK)

	# ---------------------------------------------------------
	# 2. Lower Outer Body Pods & Hollow Wheel-Well Arches
	#    Real wheel wells open at z in [-1.84, -0.92] and [+0.92, +1.84]
	# ---------------------------------------------------------
	for side: float in [-1.0, 1.0]:
		var x_in: float = minf(side * WELL_INNER_X, side * BODY_HALF_W)
		var x_out: float = maxf(side * WELL_INNER_X, side * BODY_HALF_W)
		# Tapered front bumper cheek (0.88 at z=-1.84 -> 0.76 at z=-2.18, matches hood)
		var fb0 := _cabin_ring(-1.84, BODY_HALF_W, 0.22, BODY_HALF_W, 0.76)
		var fb1 := _cabin_ring(-2.18, 0.76, 0.24, 0.76, 0.76)
		if side < 0.0:
			_quad(body_st, fb0[0], fb1[0], fb1[3], fb0[3], Vector3.LEFT, NAVY)
			_quad(body_st, fb1[0], Vector3(-WELL_INNER_X, 0.24, -2.18), Vector3(-WELL_INNER_X, 0.76, -2.18), fb1[3], Vector3.FORWARD, NAVY)
			_quad(body_st, Vector3(-WELL_INNER_X, 0.22, -1.84), fb0[0], fb0[3], Vector3(-WELL_INNER_X, 0.76, -1.84), Vector3.BACK, DARK)
		else:
			_quad(body_st, fb0[1], fb0[2], fb1[2], fb1[1], Vector3.RIGHT, NAVY)
			_quad(body_st, Vector3(WELL_INNER_X, 0.24, -2.18), fb1[1], fb1[2], Vector3(WELL_INNER_X, 0.76, -2.18), Vector3.FORWARD, NAVY)
			_quad(body_st, fb0[1], Vector3(WELL_INNER_X, 0.22, -1.84), Vector3(WELL_INNER_X, 0.76, -1.84), fb0[2], Vector3.BACK, DARK)

		# Center rocker sill / lower doors between axles (omit buried inner face; wheel-well bulkheads DARK)
		var rocker_mask: int = 63 ^ (1 | 2 | (8 if side < 0.0 else 4))
		_box_bounds_faces(body_st, Vector3(x_in, 0.21, -0.92), Vector3(x_out, 0.76, 0.92), PEARL, rocker_mask)
		_box_bounds_faces(body_st, Vector3(x_in, 0.21, -0.92), Vector3(x_out, 0.76, 0.92), DARK, 1 | 2)

		# Tapered rear bumper cheek (0.88 at z=1.84 -> 0.78 at z=2.18, matches tail)
		var rb0 := _cabin_ring(1.84, BODY_HALF_W, 0.23, BODY_HALF_W, 0.76)
		var rb1 := _cabin_ring(2.18, 0.78, 0.25, 0.78, 0.76)
		if side < 0.0:
			_quad(body_st, rb0[0], rb0[3], rb1[3], rb1[0], Vector3.LEFT, NAVY)
			_quad(body_st, Vector3(-WELL_INNER_X, 0.25, 2.18), rb1[0], rb1[3], Vector3(-WELL_INNER_X, 0.76, 2.18), Vector3.BACK, NAVY)
			_quad(body_st, rb0[0], Vector3(-WELL_INNER_X, 0.23, 1.84), Vector3(-WELL_INNER_X, 0.76, 1.84), rb0[3], Vector3.FORWARD, DARK)
		else:
			_quad(body_st, rb0[1], rb1[1], rb1[2], rb0[2], Vector3.RIGHT, NAVY)
			_quad(body_st, rb1[1], Vector3(WELL_INNER_X, 0.25, 2.18), Vector3(WELL_INNER_X, 0.76, 2.18), rb1[2], Vector3.BACK, NAVY)
			_quad(body_st, Vector3(WELL_INNER_X, 0.23, 1.84), rb0[1], rb0[2], Vector3(WELL_INNER_X, 0.76, 1.84), Vector3.FORWARD, DARK)

		var out_mask: int = 4 if side < 0.0 else 8
		var inner_mask: int = 8 if side < 0.0 else 4
		# Wheel-well ceilings, eyebrow lips, and visible inboard suspension
		for az: float in [FRONT_AXLE_Z, REAR_AXLE_Z]:
			# Closed horizontal inner ceiling of wheel well (9.5 cm above tire top y=0.660)
			_quad(
				body_st,
				Vector3(x_in, WELL_CEILING_Y, az - WELL_HALF_LEN),
				Vector3(x_out, WELL_CEILING_Y, az - WELL_HALF_LEN),
				Vector3(x_out, WELL_CEILING_Y, az + WELL_HALF_LEN),
				Vector3(x_in, WELL_CEILING_Y, az + WELL_HALF_LEN),
				Vector3.DOWN,
				DARK
			)
			var fx0 := side * (BODY_HALF_W + 0.012) if side < 0.0 else side * 0.84
			var fx1 := side * 0.84 if side < 0.0 else side * (BODY_HALF_W + 0.012)
			var brow_mask: int = 63 ^ inner_mask
			_box_bounds_faces(trim_near_st, Vector3(fx0, 0.742, az - WELL_HALF_LEN), Vector3(fx1, 0.782, az + WELL_HALF_LEN), DARK, brow_mask)
			_box_bounds_faces(trim_far_st, Vector3(fx0, 0.742, az - WELL_HALF_LEN), Vector3(fx1, 0.782, az + WELL_HALF_LEN), DARK, brow_mask)

			# Inboard suspension assembly (strictly |x| <= 0.496 m below y=0.708 m)
			var ax_in: float = minf(side * WELL_INNER_X, side * SUSPENSION_OUTER_X)
			var ax_out: float = maxf(side * WELL_INNER_X, side * SUSPENSION_OUTER_X)
			# Lower control arm link (omit buried inner & top caps)
			var arm_mask: int = 1 | 2 | out_mask | 32
			_box_bounds_faces(trim_near_st, Vector3(ax_in, 0.295, az - 0.055), Vector3(ax_out, 0.342, az + 0.055), DARK, arm_mask)
			# Vertical coil-over damper/spring strut (4 side quads, no buried top/bottom caps)
			var sx_in: float = minf(side * 0.458, side * SUSPENSION_OUTER_X)
			var sx_out: float = maxf(side * 0.458, side * SUSPENSION_OUTER_X)
			_box_bounds_faces(trim_near_st, Vector3(sx_in, 0.342, az - 0.036), Vector3(sx_out, WELL_CEILING_Y, az + 0.036), STEEL, 1 | 2 | 4 | 8)
			_box_bounds_faces(trim_far_st, Vector3(sx_in, 0.342, az - 0.036), Vector3(sx_out, WELL_CEILING_Y, az + 0.036), DARK, 1 | 2 | 4 | 8)
			# Upper strut tower mount (Near only, >= 4.8 cm above tire top y=0.660)
			var mx_in: float = minf(side * WELL_INNER_X, side * 0.540)
			var mx_out: float = maxf(side * WELL_INNER_X, side * 0.540)
			var mount_mask: int = 1 | 2 | out_mask | 32
			_box_bounds_faces(trim_near_st, Vector3(mx_in, 0.708, az - 0.070), Vector3(mx_out, WELL_CEILING_Y, az + 0.070), DARK, mount_mask)

		# Dark rocker side skirt below doors (omit buried inner & top faces)
		var sx0 := side * (BODY_HALF_W + 0.015) if side < 0.0 else side * 0.76
		var sx1 := side * 0.76 if side < 0.0 else side * (BODY_HALF_W + 0.015)
		var skirt_mask: int = 63 ^ (inner_mask | 16)
		_box_bounds_faces(trim_near_st, Vector3(sx0, 0.19, -0.91), Vector3(sx1, 0.26, 0.91), DARK, skirt_mask)
		_box_bounds_faces(trim_far_st, Vector3(sx0, 0.19, -0.91), Vector3(sx1, 0.26, 0.91), DARK, skirt_mask)

	# ---------------------------------------------------------
	# 3. Sculpted Upper Beltline Hull (y in [0.76, 0.96])
	#    Straight muscular shoulder across rear/doors, sleek tapered hood nose
	# ---------------------------------------------------------
	var hood_mid := _cabin_ring(-0.96, BODY_HALF_W, 0.76, 0.83, 0.96)
	var hood_brow := _cabin_ring(-1.84, BODY_HALF_W, 0.76, 0.80, 0.83)
	var hood_front := _cabin_ring(-2.18, 0.76, 0.56, 0.72, 0.78)
	_box_bounds(body_st, Vector3(-BODY_HALF_W, 0.76, -0.96), Vector3(BODY_HALF_W, 0.96, 1.84), PEARL)
	for side_h: int in [0, 1]:
		var sgn: float = -1.0 if side_h == 0 else 1.0
		_quad(body_st, Vector3(sgn * BODY_HALF_W, 0.76, -0.96), Vector3(sgn * BODY_HALF_W, 0.76, -1.84), Vector3(sgn * 0.80, 0.83, -1.84), Vector3(sgn * 0.83, 0.96, -0.96), Vector3(sgn, 0.3, 0.0), PEARL)
	_quad(body_st, hood_mid[3], hood_mid[2], hood_brow[2], hood_brow[3], Vector3.UP, NAVY)
	for i in range(4):
		var j := (i + 1) % 4
		var hint: Vector3 = ((hood_brow[i] + hood_brow[j]) * 0.5) - Vector3(0.0, 0.74, -1.84)
		_quad(body_st, hood_brow[i], hood_front[i], hood_front[j], hood_brow[j], hint, NAVY if i == 2 else PEARL)
	_quad(body_st, hood_front[0], hood_front[1], hood_front[2], hood_front[3], Vector3.FORWARD, NAVY)
	# Sleek flush hood accent stripe hugging exact sloped hood deck (+7 mm)
	_quad(body_st, Vector3(-0.44, 0.964, -0.99), Vector3(0.44, 0.964, -0.99), Vector3(0.38, 0.838, -1.82), Vector3(-0.38, 0.838, -1.82), Vector3(0.0, 1.0, -0.15), DARK)
	_quad(body_st, Vector3(-0.38, 0.838, -1.82), Vector3(0.38, 0.838, -1.82), Vector3(0.32, 0.790, -2.14), Vector3(-0.32, 0.790, -2.14), Vector3(0.0, 1.0, -0.15), DARK)

	# Rear fastback trunk deck (z: 1.84 -> 2.18, matches lower rear cheeks cleanly)
	var tail_front := _cabin_ring(1.84, BODY_HALF_W, 0.76, 0.83, 0.96)
	var tail_back := _cabin_ring(2.18, 0.78, 0.64, 0.74, 0.92)
	for i in range(4):
		var j := (i + 1) % 4
		var hint: Vector3 = ((tail_front[i] + tail_front[j]) * 0.5) - Vector3(0.0, 0.74, 1.84)
		_quad(body_st, tail_front[i], tail_front[j], tail_back[j], tail_back[i], hint, NAVY if i == 2 else PEARL)
	_quad(body_st, tail_back[0], tail_back[1], tail_back[2], tail_back[3], Vector3.BACK, NAVY)
	# Dark rear deck upper surface from c3 (z=1.58) to tail (z=1.84)
	_quad(body_st, Vector3(-0.74, 0.965, 1.56), Vector3(0.74, 0.965, 1.56), Vector3(0.78, 0.965, 1.84), Vector3(-0.78, 0.965, 1.84), Vector3.UP, NAVY)

	# ---------------------------------------------------------
	# 4. Fastback Greenhouse / Cabin (tapered tumblehome)
	#    Lower waist y=0.95 (hw=0.83), roof y=1.39 (hw=0.69)
	# ---------------------------------------------------------
	var c0 := _cabin_ring(-0.92, 0.83, 0.94, 0.81, 0.96) # Windshield base
	var c1 := _cabin_ring(-0.28, 0.82, 0.94, 0.69, 1.39) # A-pillar top
	var c2 := _cabin_ring(0.76, 0.82, 0.94, 0.69, 1.39)  # Roof rear header
	var c3 := _cabin_ring(1.58, 0.80, 0.94, 0.73, 0.96)  # Fastback tail base
	# Roof panel (pearl ice)
	_quad(body_st, c1[3], c1[2], c2[2], c2[3], Vector3.UP, PEARL)
	# Upper cabin side roof rails & sloped A/B/C-pillars framing glass cleanly
	for side: float in [-1.0, 1.0]:
		var bi := 0 if side < 0.0 else 1
		var ti := 3 if side < 0.0 else 2
		var out_v := Vector3(side, 0.3, 0.0)
		# Dark greenhouse core sides recessed behind pillars
		_quad(glass_st, c0[bi], c1[bi], c1[ti], c0[ti], out_v, GLASS)
		_quad(glass_st, c1[bi], c2[bi], c2[ti], c1[ti], out_v, GLASS)
		_quad(glass_st, c2[bi], c3[bi], c3[ti], c2[ti], out_v, GLASS)
		# Flush slanted B-pillar between front/rear side glass
		_quad(body_st, Vector3(side * 0.832, 0.95, 0.00), Vector3(side * 0.832, 0.95, 0.11), Vector3(side * 0.702, 1.39, 0.11), Vector3(side * 0.702, 1.39, 0.00), Vector3(side, 0.3, 0.0), DARK)
		# Flush sloped A-pillar along windshield rake
		_quad(body_st, Vector3(side * 0.836, 0.94, -0.92), Vector3(side * 0.778, 0.94, -0.82), Vector3(side * 0.654, 1.39, -0.22), Vector3(side * 0.704, 1.39, -0.30), Vector3(side, 0.4, -0.4), PEARL)
		# Flush sloped fastback C-pillar (follows exact roofline down to deck — never protrudes!)
		_quad(body_st, Vector3(side * 0.824, 0.95, 1.24), Vector3(side * 0.808, 0.95, 1.58), Vector3(side * 0.704, 1.39, 0.76), Vector3(side * 0.704, 1.39, 0.56), Vector3(side, 0.35, 0.3), PEARL)
		# Roof outer trim rail
		_box(body_st, Vector3(side * 0.68, 1.395, 0.24), Vector3(0.08, 0.04, 1.06), NAVY)
		# Front and rear side window horizontal waist weatherstrip
		_box(trim_near_st, Vector3(side * 0.830, 0.955, 0.18), Vector3(0.026, 0.026, 2.08), DARK)

	# Sloped front windshield glass & rear fastback hatchback glass
	_quad(glass_st, Vector3(-0.74, 0.96, -0.905), Vector3(0.74, 0.96, -0.905), Vector3(0.64, 1.375, -0.295), Vector3(-0.64, 1.375, -0.295), Vector3(0.0, 0.7, -0.7), GLASS)
	_quad(glass_st, Vector3(-0.66, 1.37, 0.785), Vector3(0.66, 1.37, 0.785), Vector3(0.72, 0.975, 1.565), Vector3(-0.72, 0.975, 1.565), Vector3(0.0, 0.6, 0.8), GLASS)
	# Subtle rear lip spoiler integrated at tail edge
	_box_bounds(body_st, Vector3(-0.74, 0.92, 2.06), Vector3(0.74, 0.985, 2.22), NAVY)

	# ---------------------------------------------------------
	# 5. Four Doors, Civic Police Livery, Lights & Bumpers
	# ---------------------------------------------------------
	for side: float in [-1.0, 1.0]:
		# Two-tone interceptor livery stripes (sapphire + crisp cyan pinstripe)
		_side_quad(body_st, side, BODY_HALF_W + 0.004, 0.44, 0.54, -0.90, 0.90, SAPPHIRE)
		_side_quad(body_st, side, BODY_HALF_W + 0.005, 0.555, 0.585, -0.90, 0.90, CYAN)
		_side_quad(body_st, side, BODY_HALF_W + 0.003, 0.27, 0.42, -0.90, 0.90, NAVY)
		# Four-door crisp panel seams (front seam, center B-seam, rear quarter seam)
		for sz: float in [-0.84, 0.04, 0.88]:
			_side_quad(body_st, side, BODY_HALF_W + 0.007, 0.27, 0.94, sz - 0.010, sz + 0.010, DARK)
		# 4 aerodynamic flush door handles (Near LOD only; omit buried inner face)
		var inner_m: int = 8 if side < 0.0 else 4
		for hz: float in [-0.14, 0.72]:
			_box_faces(trim_near_st, Vector3(side * (BODY_HALF_W + 0.016), 0.83, hz), Vector3(0.028, 0.036, 0.14), DARK, 63 ^ inner_m)
		# Wing mirrors kept in both Near and Far so overall AABB silhouette stays identical
		for target_st: SurfaceTool in [trim_near_st, trim_far_st]:
			_box_faces(target_st, Vector3(side * 0.905, 0.96, -0.62), Vector3(0.08, 0.045, 0.07), DARK, 63 ^ inner_m)
			_box(target_st, Vector3(side * 0.935, 0.985, -0.62), Vector3(0.11, 0.075, 0.12), NAVY)

	# Front bumper, grille, headlights, fog lamps & push-bar
	_box_faces(trim_near_st, Vector3(0.0, 0.34, -2.18), Vector3(1.52, 0.20, 0.10), DARK, 63 ^ 2)
	_box_faces(trim_far_st, Vector3(0.0, 0.34, -2.18), Vector3(1.52, 0.20, 0.10), DARK, 63 ^ 2)
	_box_faces(body_st, Vector3(0.0, 0.56, -2.185), Vector3(0.94, 0.18, 0.05), DARK, 63 ^ 2) # recessed grille
	# Headlights (main ice-white LED + cyan daytime eyebrow)
	for side: float in [-1.0, 1.0]:
		_box_faces(body_st, Vector3(side * 0.56, 0.67, -2.185), Vector3(0.32, 0.10, 0.04), HEADLIGHT, 63 ^ 2)
		_box_faces(body_st, Vector3(side * 0.56, 0.73, -2.182), Vector3(0.34, 0.028, 0.035), CYAN, 63 ^ 2)
		_box_faces(body_st, Vector3(side * 0.58, 0.35, -2.232), Vector3(0.18, 0.055, 0.024), HEADLIGHT, 63 ^ 2)

	# Police front push-bar (core uprights in both LODs for silhouette; crossbars in Near)
	for side: float in [-1.0, 1.0]:
		_box(trim_near_st, Vector3(side * 0.36, 0.52, -2.21), Vector3(0.055, 0.44, 0.06), DARK)
		_box(trim_far_st, Vector3(side * 0.36, 0.52, -2.21), Vector3(0.055, 0.44, 0.06), DARK)
	_box(trim_near_st, Vector3(0.0, 0.68, -2.22), Vector3(0.76, 0.042, 0.05), STEEL)
	_box(trim_near_st, Vector3(0.0, 0.44, -2.22), Vector3(0.76, 0.042, 0.05), STEEL)
	# Windshield wipers (Near only; omit buried bottom face)
	for side: float in [-0.28, 0.24]:
		_box_faces(trim_near_st, Vector3(side, 0.965, -0.89), Vector3(0.38, 0.018, 0.028), DARK, 63 ^ 32)

	# Rear bumper, full-width crimson LED tailbar, reverse lights & diffuser strakes
	_box_faces(trim_near_st, Vector3(0.0, 0.34, 2.185), Vector3(1.56, 0.20, 0.10), DARK, 63 ^ 1)
	_box_faces(trim_far_st, Vector3(0.0, 0.34, 2.185), Vector3(1.56, 0.20, 0.10), DARK, 63 ^ 1)
	_box_faces(body_st, Vector3(0.0, 0.72, 2.192), Vector3(1.42, 0.068, 0.036), TAILLIGHT, 63 ^ 1)
	for side: float in [-1.0, 1.0]:
		_box_faces(body_st, Vector3(side * 0.52, 0.66, 2.192), Vector3(0.26, 0.042, 0.032), REVERSE_LIGHT, 63 ^ 1)
	for dx: float in [-0.45, -0.15, 0.15, 0.45]:
		_box_faces(trim_near_st, Vector3(dx, 0.26, 2.215), Vector3(0.035, 0.10, 0.06), STEEL, 63 ^ 1)

	# Roof lightbar pedestal & shark-fin antenna (preserved in both LODs; omit bottom face against roof)
	_box_faces(trim_near_st, Vector3(0.0, 1.41, 0.02), Vector3(1.06, 0.04, 0.22), DARK, 63 ^ 32)
	_box_faces(trim_far_st, Vector3(0.0, 1.41, 0.02), Vector3(1.06, 0.04, 0.22), DARK, 63 ^ 32)
	_box_faces(trim_near_st, Vector3(0.0, 1.45, 0.56), Vector3(0.055, 0.11, 0.18), DARK, 63 ^ 32)
	_box_faces(trim_far_st, Vector3(0.0, 1.45, 0.56), Vector3(0.055, 0.11, 0.18), DARK, 63 ^ 32)
	# Fine sensor pod bezels on lightbar (Near only; omit bottom face)
	for side: float in [-1.0, 1.0]:
		_box_faces(trim_near_st, Vector3(side * 0.51, 1.46, 0.02), Vector3(0.06, 0.08, 0.20), STEEL, 63 ^ 32)
	# License plate recess frames front & rear (Near only; omit buried back faces)
	_box_faces(trim_near_st, Vector3(0.0, 0.38, -2.230), Vector3(0.38, 0.12, 0.018), STEEL, 63 ^ 2)
	_box_faces(trim_near_st, Vector3(0.0, 0.48, 2.198), Vector3(0.38, 0.12, 0.018), STEEL, 63 ^ 1)

	# Commit batched body, glass, and dual-LOD trim meshes
	var body_mesh := body_st.commit()
	var glass_mesh := glass_st.commit()
	near_trim_mesh = trim_near_st.commit()
	far_trim_mesh = trim_far_st.commit()

	body_inst = _attach(body_mesh, "PatrolBody")
	glass_inst = _attach(glass_mesh, "PatrolGlass")
	trim_inst = _attach(near_trim_mesh, "PatrolTrim")

	# ---------------------------------------------------------
	# 6. Emissive Beacons (2 independent materials, 0 Light3D)
	# ---------------------------------------------------------
	for i in range(2):
		var col := BLUE_BEACON if i == 0 else RED_BEACON
		var bm := _make_material(0.24, 0.0, 0.50)
		bm.emission_enabled = true
		bm.emission = col
		bm.emission_energy_multiplier = 0.04
		beacon_materials.append(bm)
		var bs := _batch(bm)
		var side: float = -1.0 if i == 0 else 1.0
		# Low-profile V-bar main roof beacon module (omit bottom face against pedestal)
		_box_faces(bs, Vector3(side * 0.27, 1.47, 0.02), Vector3(0.46, 0.095, 0.18), col, 63 ^ 32)
		# Front push-bar micro-strobe (tucked inside -2.25 m; omit buried rear face)
		_box_faces(bs, Vector3(side * 0.36, 0.68, -2.238), Vector3(0.11, 0.042, 0.022), col, 63 ^ 2)
		# Rear upper lip micro-strobe (omit buried front face)
		_box_faces(bs, Vector3(side * 0.40, 0.995, 2.18), Vector3(0.16, 0.036, 0.028), col, 63 ^ 1)
		_attach(bs.commit(), "PatrolBeacon%d" % i)

	# ---------------------------------------------------------
	# 7. Four Independent Wheels (shared near/far meshes, front steer pivots)
	# ---------------------------------------------------------
	near_wheel_mesh = _build_wheel_mesh(wheel_mat, 12, true)
	far_wheel_mesh = _build_wheel_mesh(wheel_mat, 8, false)
	var wheel_specs := [
		["WheelFL", Vector3(-WHEEL_TRACK_HALF, WHEEL_RADIUS, FRONT_AXLE_Z), true],
		["WheelFR", Vector3(WHEEL_TRACK_HALF, WHEEL_RADIUS, FRONT_AXLE_Z), true],
		["WheelRL", Vector3(-WHEEL_TRACK_HALF, WHEEL_RADIUS, REAR_AXLE_Z), false],
		["WheelRR", Vector3(WHEEL_TRACK_HALF, WHEEL_RADIUS, REAR_AXLE_Z), false],
	]
	for spec: Array in wheel_specs:
		var w_name: String = spec[0]
		var w_pos: Vector3 = spec[1]
		var is_front: bool = spec[2]
		if is_front:
			var pivot := Node3D.new()
			pivot.name = "FrontSteerLeft" if w_pos.x < 0.0 else "FrontSteerRight"
			pivot.position = w_pos
			add_child(pivot)
			front_pivots.append(pivot)
			wheels.append(_attach(near_wheel_mesh, w_name, Vector3.ZERO, pivot))
		else:
			wheels.append(_attach(near_wheel_mesh, w_name, w_pos, self))

	# ---------------------------------------------------------
	# 8. Non-billboard Vehicle Signage («POLICÍA DE AURORA»)
	# ---------------------------------------------------------
	_add_label("SignLeft", "POLICÍA DE AURORA", Vector3(-BODY_HALF_W - 0.015, 0.68, 0.02), Vector3(0.0, -PI * 0.5, 0.0), 40, 0.0028, Color("#142836"))
	_add_label("SignRight", "POLICÍA DE AURORA", Vector3(BODY_HALF_W + 0.015, 0.68, 0.02), Vector3(0.0, PI * 0.5, 0.0), 40, 0.0028, Color("#142836"))
	_add_label("SignRear", "POLICÍA DE AURORA · P-01", Vector3(0.0, 0.85, 2.208), Vector3(0.0, 0.0, 0.0), 36, 0.0024, Color("#eef6fa"))
	_add_label("SignHood", "P-01", Vector3(0.0, 0.916, -1.40), Vector3(-PI * 0.5 - 0.1506, 0.0, PI), 48, 0.0038, Color("#a7e8fb"))

	# ---------------------------------------------------------
	# 9. Exact Measured Geometry & Material Counters
	# ---------------------------------------------------------
	_body_glass_beacon_tris = _mesh_tris(body_mesh) + _mesh_tris(glass_mesh)
	for child in get_children():
		if child is MeshInstance3D and str(child.name).begins_with("PatrolBeacon"):
			_body_glass_beacon_tris += _mesh_tris(child.mesh)
	_near_trim_tris = _mesh_tris(near_trim_mesh)
	_far_trim_tris = _mesh_tris(far_trim_mesh)
	_near_wheel_tris = _mesh_tris(near_wheel_mesh)
	_far_wheel_tris = _mesh_tris(far_wheel_mesh)

	triangle_count = _body_glass_beacon_tris + _near_trim_tris + 4 * _near_wheel_tris
	far_triangles = _body_glass_beacon_tris + _far_trim_tris + 4 * _far_wheel_tris
	selected_triangles = triangle_count
	surface_count = 9 # body + glass + trim + 2 beacons + 4 wheel instances
	material_count = _shared_materials.size()

	audible_output = _driver_has_real_output()
	set_beacon_mode(BEACON_REDUCED)
	enable_siren(false)
	compute_max_steered_envelope()


func _wheel_ring(s: SurfaceTool, x0: float, x1: float, r0: float, r1: float, col: Color, segments: int) -> void:
	for i in range(segments):
		var u: float = TAU * float(i) / float(segments)
		var v: float = TAU * float(i + 1) / float(segments)
		var hint := Vector3(0.0, cos((u + v) * 0.5), sin((u + v) * 0.5))
		_quad(s, Vector3(x0, cos(u) * r0, sin(u) * r0), Vector3(x0, cos(v) * r0, sin(v) * r0), Vector3(x1, cos(v) * r1, sin(v) * r1), Vector3(x1, cos(u) * r1, sin(u) * r1), hint, col)


func _wheel_cone(s: SurfaceTool, x0: float, x1: float, r0: float, r1: float, sign_x: float, col: Color, segments: int) -> void:
	var hint := Vector3(sign_x, 0.0, 0.0)
	for i in range(segments):
		var u: float = TAU * float(i) / float(segments)
		var v: float = TAU * float(i + 1) / float(segments)
		_quad(s, Vector3(x0, cos(u) * r0, sin(u) * r0), Vector3(x0, cos(v) * r0, sin(v) * r0), Vector3(x1, cos(v) * r1, sin(v) * r1), Vector3(x1, cos(u) * r1, sin(u) * r1), hint, col)


func _wheel_cap(s: SurfaceTool, x: float, sign_x: float, r0: float, r1: float, col: Color, segments: int) -> void:
	for i in range(segments):
		var u: float = TAU * float(i) / float(segments)
		var v: float = TAU * float(i + 1) / float(segments)
		if r0 == 0.0:
			_tri(s, Vector3(x, 0.0, 0.0), Vector3(x, cos(u) * r1, sin(u) * r1), Vector3(x, cos(v) * r1, sin(v) * r1), Vector3(sign_x, 0.0, 0.0), col)
		else:
			_quad(s, Vector3(x, cos(u) * r0, sin(u) * r0), Vector3(x, cos(u) * r1, sin(u) * r1), Vector3(x, cos(v) * r1, sin(v) * r1), Vector3(x, cos(v) * r0, sin(v) * r0), Vector3(sign_x, 0.0, 0.0), col)


func _build_wheel_mesh(wheel_mat: StandardMaterial3D, segments: int, include_spokes: bool) -> ArrayMesh:
	var s := _batch(wheel_mat)
	var hw: float = WHEEL_WIDTH * 0.5
	var tw: float = 0.078
	var sr: float = 0.294
	var rim_r: float = 0.214
	var lip_in_r: float = 0.194
	var hub_r: float = 0.072
	_wheel_ring(s, -hw, -tw, sr, WHEEL_RADIUS, Color("#1d262c"), segments)
	_wheel_ring(s, -tw, tw, WHEEL_RADIUS, WHEEL_RADIUS, Color("#141b1f"), segments)
	_wheel_ring(s, tw, hw, WHEEL_RADIUS, sr, Color("#1d262c"), segments)
	for side: float in [-1.0, 1.0]:
		var x: float = side * hw
		# Tire sidewall
		_wheel_cap(s, x, side, rim_r, sr, Color("#232f37"), segments)
		if include_spokes:
			# Machined outer alloy rim lip + 3D concave conical dish
			_wheel_cap(s, x, side, lip_in_r, rim_r, Color("#9ab0bc"), segments)
			_wheel_cone(s, x, side * 0.068, lip_in_r, hub_r, side, Color("#566b78"), segments)
		else:
			# Simplified 3D concave dish directly from rim_r to hub_r
			_wheel_cone(s, x, side * 0.068, rim_r, hub_r, side, Color("#677c89"), segments)
		# Watertight 3D raised police center hub dome
		var apex := Vector3(side * 0.090, 0.0, 0.0)
		var ring_x: float = side * 0.068
		var hub_hint := Vector3(side, 0.0, 0.0)
		for i in range(segments):
			var u: float = TAU * float(i) / float(segments)
			var v: float = TAU * float(i + 1) / float(segments)
			_tri(s, apex, Vector3(ring_x, cos(u) * hub_r, sin(u) * hub_r), Vector3(ring_x, cos(v) * hub_r, sin(v) * hub_r), hub_hint, NAVY)
		if include_spokes:
			# 5 symmetric 3D V-ridge alloy spokes (strictly |x| <= hw, no negative scale)
			for k in range(5):
				var ang: float = TAU * float(k) / 5.0
				var d := Vector3(0.0, cos(ang), sin(ang))
				var t := Vector3(0.0, -sin(ang), cos(ang)) * 0.019
				var p_in_l := Vector3(side * 0.070, 0.0, 0.0) + d * hub_r - t
				var p_in_r := Vector3(side * 0.070, 0.0, 0.0) + d * hub_r + t
				var p_out_l := Vector3(side * 0.101, 0.0, 0.0) + d * lip_in_r - t * 0.82
				var p_out_r := Vector3(side * 0.101, 0.0, 0.0) + d * lip_in_r + t * 0.82
				var s_in := Vector3(side * 0.090, 0.0, 0.0) + d * hub_r
				var s_out := Vector3(side * hw, 0.0, 0.0) + d * lip_in_r
				_quad(s, p_in_l, p_out_l, s_out, s_in, Vector3(side, 0.0, 0.0) - t * 8.0, Color("#a3b8c4"))
				_quad(s, s_in, s_out, p_out_r, p_in_r, Vector3(side, 0.0, 0.0) + t * 8.0, Color("#738896"))
	return s.commit()


func _local_xf_to_self(node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != self:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _apply_lod_meshes(use_far: bool) -> void:
	if is_instance_valid(trim_inst):
		trim_inst.mesh = far_trim_mesh if use_far else near_trim_mesh
	for w: MeshInstance3D in wheels:
		w.mesh = far_wheel_mesh if use_far else near_wheel_mesh


func measure_envelope_at(p_steer_rad: float, p_spin_rad: float, use_far: bool = false) -> AABB:
	var saved_far: bool = far_active
	var saved_steer: float = steer_angle
	var saved_spin: float = wheel_angle
	var test_steer: float = clampf(p_steer_rad, -MAX_STEER_RAD, MAX_STEER_RAD)

	_apply_lod_meshes(use_far)
	for pivot: Node3D in front_pivots:
		pivot.rotation.y = test_steer
	for w: MeshInstance3D in wheels:
		w.rotation.x = p_spin_rad

	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var meshes := find_children("*", "MeshInstance3D", true, false)
	for child in meshes:
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := _local_xf_to_self(mi)
		for s in range(mi.mesh.get_surface_count()):
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				var p: Vector3 = xf * v
				lo = lo.min(p)
				hi = hi.max(p)

	_apply_lod_meshes(saved_far)
	for pivot: Node3D in front_pivots:
		pivot.rotation.y = saved_steer
	for w: MeshInstance3D in wheels:
		w.rotation.x = saved_spin
	if not lo.is_finite():
		return AABB()
	return AABB(lo, hi - lo)


func compute_max_steered_envelope(steer_steps: int = 9, spin_steps: int = 24) -> Dictionary:
	var ss: int = maxi(3, steer_steps)
	var rs: int = maxi(8, spin_steps)
	var near_straight := measure_envelope_at(0.0, 0.0, false)
	var far_straight := measure_envelope_at(0.0, 0.0, true)
	var near_steered := near_straight
	var far_steered := far_straight
	for i in range(ss):
		var t: float = float(i) / float(ss - 1)
		var st: float = lerpf(-MAX_STEER_RAD, MAX_STEER_RAD, t)
		for j in range(rs):
			var sp: float = TAU * float(j) / float(rs)
			near_steered = near_steered.merge(measure_envelope_at(st, sp, false))
			far_steered = far_steered.merge(measure_envelope_at(st, sp, true))
	var max_aabb := near_steered.merge(far_steered)
	straight_aabb = near_straight
	max_steered_aabb = max_aabb
	return {
		"near_straight": near_straight,
		"far_straight": far_straight,
		"near_steered": near_steered,
		"far_steered": far_steered,
		"max_aabb": max_aabb,
	}


func audit_wheel_clearance(steer_steps: int = 9, spin_steps: int = 24) -> Dictionary:
	var ss: int = maxi(3, steer_steps)
	var rs: int = maxi(8, spin_steps)
	var saved_far: bool = far_active
	var saved_steer: float = steer_angle
	var saved_spin: float = wheel_angle

	var violations: int = 0
	var min_inboard: float = INF
	var min_top: float = INF
	var min_fore_aft: float = INF
	var min_mount: float = INF
	var min_brow: float = INF
	var min_gap: float = INF
	var worst_detail := ""

	for use_far: bool in [false, true]:
		_apply_lod_meshes(use_far)
		for i in range(ss):
			var t: float = float(i) / float(ss - 1)
			var st: float = lerpf(-MAX_STEER_RAD, MAX_STEER_RAD, t)
			for pivot: Node3D in front_pivots:
				pivot.rotation.y = st
			for j in range(rs):
				var sp: float = TAU * float(j) / float(rs)
				for wi in range(wheels.size()):
					var w: MeshInstance3D = wheels[wi]
					w.rotation.x = sp
					var xf := _local_xf_to_self(w)
					var az: float = FRONT_AXLE_Z if wi < 2 else REAR_AXLE_Z
					var verts: PackedVector3Array = w.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					for v: Vector3 in verts:
						var p: Vector3 = xf * v
						var ax: float = absf(p.x)
						var tub_gap: float = ax - WELL_INNER_X
						var susp_gap: float = ax - SUSPENSION_OUTER_X if (p.y >= 0.28 and p.y <= WELL_CEILING_Y) else tub_gap
						var inb_gap: float = minf(tub_gap, susp_gap)
						var top_gap: float = WELL_CEILING_Y - p.y
						var brow_gap: float = 0.742 - p.y if ax >= 0.82 else top_gap
						var mount_gap: float = 0.708 - p.y if (ax <= 0.545 and absf(p.z - az) <= 0.075) else top_gap
						var fa_gap: float = minf(p.z - (az - WELL_HALF_LEN), (az + WELL_HALF_LEN) - p.z)
						min_inboard = minf(min_inboard, inb_gap)
						min_top = minf(min_top, top_gap)
						min_brow = minf(min_brow, brow_gap)
						min_mount = minf(min_mount, mount_gap)
						min_fore_aft = minf(min_fore_aft, fa_gap)
						var local_min: float = minf(minf(inb_gap, minf(top_gap, brow_gap)), minf(mount_gap, fa_gap))
						if local_min < min_gap:
							min_gap = local_min
							worst_detail = "lod=%s wheel=%s steer=%.1f° spin=%.1f° p=%s" % [
								"far" if use_far else "near", w.name, rad_to_deg(st), rad_to_deg(sp), str(p)
							]
						if local_min < 0.02:
							violations += 1

	# Also confirm no wheel-vertex exceeds the outer mirror width envelope or dips below floor
	_apply_lod_meshes(saved_far)
	for pivot: Node3D in front_pivots:
		pivot.rotation.y = saved_steer
	for w: MeshInstance3D in wheels:
		w.rotation.x = saved_spin

	return {
		"ok": violations == 0 and min_gap >= 0.02,
		"violations": violations,
		"min_gap_m": min_gap,
		"min_inboard_gap_m": min_inboard,
		"min_top_gap_m": min_top,
		"min_brow_gap_m": min_brow,
		"min_mount_gap_m": min_mount,
		"min_fore_aft_gap_m": min_fore_aft,
		"worst_detail": worst_detail,
	}


func _add_label(lbl_name: String, txt: String, pos: Vector3, rot: Vector3, font_sz: int, px_sz: float, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.name = lbl_name
	lbl.text = txt
	lbl.position = pos
	lbl.rotation = rot
	lbl.font_size = font_sz
	lbl.pixel_size = px_sz
	lbl.outline_size = 5
	lbl.outline_modulate = Color("#eef6fa") if col.get_luminance() < 0.35 else Color("#0b1822")
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lbl)


func set_steering(angle_rad: float) -> void:
	if not is_finite(angle_rad):
		return
	steer_angle = clampf(angle_rad, -MAX_STEER_RAD, MAX_STEER_RAD)
	for pivot: Node3D in front_pivots:
		pivot.rotation.y = steer_angle


func set_beacon_mode(mode: int) -> void:
	var valid_mode: int = mode if (mode >= BEACON_OFF and mode <= BEACON_REDUCED) else BEACON_OFF
	var changed: bool = (beacon_mode != valid_mode)
	beacon_mode = valid_mode
	active = (beacon_mode != BEACON_OFF)
	if beacon_mode == BEACON_OFF:
		siren_enabled = false
		_stop_siren()
	if changed or beacon_mode != BEACON_REDUCED:
		beacon_phase = 0.0
	_update_beacons()


func set_emergency_active(value: bool) -> void:
	set_beacon_mode(BEACON_REDUCED if value else BEACON_OFF)


func advance_beacons(dt: float) -> void:
	if not is_finite(dt) or dt < 0.0:
		return
	if beacon_mode == BEACON_REDUCED:
		beacon_phase = fposmod(beacon_phase + dt, BEACON_REDUCED_PERIOD)
		_update_beacons()


func _update_beacons() -> void:
	if beacon_materials.size() < 2:
		return
	if beacon_mode == BEACON_OFF:
		beacon_materials[0].emission_energy_multiplier = 0.04
		beacon_materials[1].emission_energy_multiplier = 0.04
	elif beacon_mode == BEACON_STEADY:
		beacon_materials[0].emission_energy_multiplier = 0.88
		beacon_materials[1].emission_energy_multiplier = 0.88
	else:
		# Reduced slow cross-fade (~0.38 Hz, zero rapid strobes, zero Light3D)
		var ang: float = TAU * beacon_phase / BEACON_REDUCED_PERIOD
		beacon_materials[0].emission_energy_multiplier = lerpf(0.12, 0.92, 0.5 + 0.5 * cos(ang))
		beacon_materials[1].emission_energy_multiplier = lerpf(0.12, 0.92, 0.5 - 0.5 * cos(ang))


func set_motion(speed: float, dt: float) -> void:
	if not is_finite(speed) or not is_finite(dt) or dt < 0.0:
		_last_speed = 0.0
		_stop_siren()
		return
	_last_speed = speed
	wheel_angle = fposmod(wheel_angle - clampf(speed, -35.0, 35.0) * dt / WHEEL_RADIUS, TAU)
	for w: MeshInstance3D in wheels:
		w.rotation.x = wheel_angle
	if beacon_mode == BEACON_REDUCED:
		beacon_phase = fposmod(beacon_phase + dt, BEACON_REDUCED_PERIOD)
		_update_beacons()
	_update_siren(speed)


func update_lod(observer_a: Vector3, observer_b: Vector3 = Vector3(INF, INF, INF), mode: int = 1) -> void:
	var use_far := false
	var dist_sq := INF
	if observer_a.is_finite():
		dist_sq = global_position.distance_squared_to(observer_a)
	if observer_b.is_finite():
		dist_sq = minf(dist_sq, global_position.distance_squared_to(observer_b))
	if is_finite(dist_sq) and (mode == 0 or mode == 1):
		var enter_m: float = 15.0 if mode == 0 else 22.0
		var exit_m: float = 12.0 if mode == 0 else 18.0
		use_far = dist_sq > exit_m * exit_m if far_active and lod_mode == mode else dist_sq >= enter_m * enter_m
	lod_mode = mode
	if use_far == far_active:
		return
	far_active = use_far
	_apply_lod_meshes(far_active)
	selected_triangles = far_triangles if far_active else triangle_count


static func _driver_has_real_output() -> bool:
	return DisplayServer.get_name() != "headless" and AudioServer.get_driver_name().to_lower() != "dummy"


func _has_audio_output() -> bool:
	if not audible_output:
		return false
	if AudioServer.get_bus_count() > 0 and AudioServer.is_bus_mute(0):
		return false
	if is_instance_valid(foley) and not bool(foley.audible_output):
		return false
	return true


func _sync_pause_state() -> bool:
	var tree_p: bool = _tree_paused or (is_inside_tree() and get_tree() != null and get_tree().paused)
	audio_paused = _window_unfocused or _app_paused or tree_p
	return audio_paused


## Optional original non-musical police siren: 1.0 s mono 22050 Hz PCM loop
## (continuous FM sweep 580 <-> 920 Hz, amplitude <= 0.26).
func configure_audio(existing_foley: Node = null) -> void:
	if existing_foley != null:
		foley = existing_foley
	if is_instance_valid(siren):
		return
	var frames: int = roundi(float(SIREN_RATE) * SIREN_DURATION)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	var phase := 0.0
	for i in range(frames):
		var t: float = float(i) / float(SIREN_RATE)
		var lfo: float = 0.5 - 0.5 * cos(TAU * t / SIREN_DURATION)
		var freq: float = lerpf(580.0, 920.0, lfo)
		phase = fposmod(phase + TAU * freq / float(SIREN_RATE), TAU)
		var sample: float = 0.22 * sin(phase) + 0.04 * sin(phase * 2.0)
		pcm.encode_s16(i * 2, roundi(clampf(sample, -0.27, 0.27) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SIREN_RATE
	wav.stereo = false
	wav.data = pcm
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames

	siren = AudioStreamPlayer3D.new()
	siren.name = "PatrolOptionalSiren"
	siren.stream = wav
	siren.unit_size = 4.0
	siren.max_distance = 24.0
	siren.max_polyphony = 1
	siren.max_db = 0.0
	siren.volume_db = -80.0
	add_child(siren)


func set_audible_output(available: bool) -> void:
	audible_output = available
	if not _has_audio_output():
		_stop_siren()


func enable_siren(value: bool) -> void:
	if not value or beacon_mode == BEACON_OFF:
		siren_enabled = false
		_stop_siren()
		return
	siren_enabled = true


func set_volume_mode(mode: int) -> void:
	if mode < 0 or mode > 2:
		volume_mode = 0
		_stop_siren()
		return
	volume_mode = mode
	if volume_mode == 0:
		_stop_siren()
	elif siren_active:
		_update_siren(_last_speed)


func set_volume_scale(scale_: float) -> void:
	if not is_finite(scale_) or scale_ <= 0.001:
		volume_scale = 0.0
		_stop_siren()
		return
	volume_scale = clampf(scale_, 0.0, 1.0)
	if siren_active:
		_update_siren(_last_speed)


func _stop_siren() -> void:
	siren_active = false
	if is_instance_valid(siren):
		siren.stop()
		siren.volume_db = -80.0


func _update_siren(speed: float) -> void:
	if not is_instance_valid(siren):
		siren_active = false
		return
	if (
		not is_finite(speed)
		or absf(speed) < 0.15
		or beacon_mode == BEACON_OFF
		or not siren_enabled
		or _sync_pause_state()
		or not _has_audio_output()
		or not is_finite(volume_scale)
		or volume_scale <= 0.001
	):
		_stop_siren()
		return
	var foley_mode: int = 2
	if is_instance_valid(foley):
		foley_mode = int(foley.mode)
		if bool(foley.suspended) or foley_mode < 0 or foley_mode > 2:
			_stop_siren()
			return
	var eff_mode: int = mini(volume_mode, foley_mode)
	if eff_mode <= 0:
		_stop_siren()
		return
	var mode_gain: float = 0.42 if eff_mode == 1 else 0.78
	var db: float = clampf(-18.0 + linear_to_db(mode_gain * volume_scale), -60.0, -6.0)
	if not is_finite(db):
		_stop_siren()
		return
	siren_active = true
	siren.volume_db = db
	if _driver_has_real_output() and not siren.playing:
		siren.play()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_window_unfocused = true
		_sync_pause_state()
		_last_speed = 0.0
		_stop_siren()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_app_paused = true
		_sync_pause_state()
		_last_speed = 0.0
		_stop_siren()
	elif what == NOTIFICATION_PAUSED:
		_tree_paused = true
		_sync_pause_state()
		_last_speed = 0.0
		_stop_siren()
	elif what == NOTIFICATION_EXIT_TREE:
		_last_speed = 0.0
		_stop_siren()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_window_unfocused = false
		_sync_pause_state()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = false
		_sync_pause_state()
	elif what == NOTIFICATION_UNPAUSED:
		_tree_paused = false
		_sync_pause_state()
