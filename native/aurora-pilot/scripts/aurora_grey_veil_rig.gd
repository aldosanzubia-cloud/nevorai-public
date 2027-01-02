extends Node3D
## High-craft rigged PBR humanoid presentation for Kael, Vesper, and Elian.
## Reuses the credited CC0 MPFB + Quaternius UAL explorer rig (res://assets/explorer-lod.glb)
## and shared CC0 PBR normal/roughness maps (rover_paint & concrete_wall_009) without ever
## mutating shared imported resources.
##
## Features:
##   - Natural anatomical proportions with role-specific tailoring (broad vanguard Kael,
##     sleek tactical Vesper, civic technician Elian with open human face & hair).
##   - Bone-attached sculpted armor & accessories via BoneAttachment3D (0 raw box limbs).
##   - 3-tier distance LOD with hysteresis (LOD0 near -> LOD1 mid -> LOD2 far, >70% drop).
##   - Fluid manual-ticked Idle / Walk / Jog_Fwd crossfading + additive bone gestures
##     (100% deterministic freeze when simulation is paused).
##   - Shared 36-triangle contact shadow disc; 0 Light3D, 0 shadow casters.

const SOURCE_RIG = preload("res://assets/explorer-lod.glb")
const TEX_METAL_NORMAL = preload("res://assets/rover/rover_paint_normal.png")
const TEX_METAL_ROUGH = preload("res://assets/rover/rover_paint_rough.png")
const TEX_FABRIC_NORMAL = preload("res://assets/scans/concrete_wall_009-normal.png")

const BODY_NAME := "Mesh_0"
const HEAD_NAME := "Original_V138_head"
const PACK_NAME := "Original_V138_pack"

const LOD1_ENTER := 7.0
const LOD1_EXIT := 5.8
const LOD2_ENTER := 13.5
const LOD2_EXIT := 11.8

const EPS := 0.0005

static var _shared_mats: Dictionary = {}
static var _shared_shadow_mesh: ArrayMesh = null

var role: String = "kael" # kael | vesper | elian
var rig: Node3D
var skeleton: Skeleton3D
var animation: AnimationPlayer

var rig_meshes: Array[MeshInstance3D] = []
var mesh_levels: Array = [] # Array[Array[ArrayMesh]] of size 3 (LOD0, LOD1, LOD2)
var base_lod_tris: Array[int] = [0, 0, 0]
var armor_lod_tris: Array[int] = [0, 0, 0]
var lod_triangle_counts: Array[int] = [0, 0, 0]
var base_vertex_count: int = 0 # shared vertex buffer across body/head index LODs (index-only LOD)
var armor_lod_verts: Array[int] = [0, 0, 0]
var lod_vertex_counts: Array[int] = [0, 0, 0]
var selected_level: int = -1
var selected_triangles: int = 0
var selected_vertices: int = 0
var surface_count: int = 0

var armor_all: Array[MeshInstance3D] = []
var armor_detail: Array[MeshInstance3D] = [] # hidden at LOD1/LOD2
var armor_mid: Array[MeshInstance3D] = []    # hidden at LOD2
var visor_mat: StandardMaterial3D
var body_mat: StandardMaterial3D
var focus_prism: MeshInstance3D
var contact_shadow: MeshInstance3D

var _bone_ids: Dictionary = {}
var _bone_rest_inv: Dictionary = {}
var _bone_local_right: Dictionary = {}
var _gesture_blend: Dictionary = {}
var _current_clip: String = ""
var _anim_time: float = 0.0
var _hit_flash_active: bool = false
var last_pose_mode: String = "idle"
var last_anim_usec: int = 0
var total_anim_usec: int = 0
var total_anim_clip_usec: int = 0
var total_ground_skin_usec: int = 0
var total_ground_ray_usec: int = 0
var anim_sample_count: int = 0
var ground_cache_hits: int = 0
var ground_cache_misses: int = 0

var floor_sampler: Callable = Callable()
var _body_mesh_idx: int = -1
var _skin_bind_skel_idx: PackedInt32Array = PackedInt32Array()
var _skin_bind_poses: Array[Transform3D] = []
var _support_bind_ids: PackedInt32Array = PackedInt32Array()
var _contact_bone_ids: PackedInt32Array = PackedInt32Array()
var _lod_pos: Array = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _lod_b0: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _lod_b1: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _lod_b2: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _lod_b3: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _lod_w0: Array = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var _lod_w1: Array = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var _lod_w2: Array = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var _lod_w3: Array = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var _last_min_vertex_world_y: float = 0.0
var _last_visible_floor_y: float = 0.0

var _gcache_valid: bool = false
var _gcache_floor_key: int = -1
var _gcache_floor_transform: Transform3D = Transform3D.IDENTITY
var _gcache_uniform_floor: bool = false
var _gcache_lod: int = -1
var _gcache_pos: Vector3 = Vector3.ZERO
var _gcache_yaw: float = 0.0
var _gcache_basis: Basis = Basis.IDENTITY
var _gcache_extra_lift: float = 0.0
var _gcache_bone_origins: PackedVector3Array = PackedVector3Array()
var _gcache_bone_up: PackedVector3Array = PackedVector3Array()
var _gcache_support_poses: Array[Transform3D] = []
var _deformed_pw_cache: PackedVector3Array = PackedVector3Array()


static func _get_shared_materials() -> Dictionary:
	if not _shared_mats.is_empty():
		return _shared_mats

	var armor_dark := StandardMaterial3D.new()
	armor_dark.albedo_color = Color("#2d3845")
	armor_dark.metallic = 0.45
	armor_dark.roughness = 0.42
	armor_dark.normal_enabled = true
	armor_dark.normal_texture = TEX_METAL_NORMAL
	armor_dark.normal_scale = 0.36
	armor_dark.roughness_texture = TEX_METAL_ROUGH
	armor_dark.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	armor_dark.uv1_scale = Vector3(2.5, 2.5, 2.5)
	armor_dark.cull_mode = BaseMaterial3D.CULL_DISABLED

	var armor_slate := StandardMaterial3D.new()
	armor_slate.albedo_color = Color("#636a86")
	armor_slate.metallic = 0.36
	armor_slate.roughness = 0.44
	armor_slate.normal_enabled = true
	armor_slate.normal_texture = TEX_METAL_NORMAL
	armor_slate.normal_scale = 0.32
	armor_slate.roughness_texture = TEX_METAL_ROUGH
	armor_slate.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	armor_slate.uv1_scale = Vector3(2.5, 2.5, 2.5)
	armor_slate.cull_mode = BaseMaterial3D.CULL_DISABLED

	var armor_trim := StandardMaterial3D.new()
	armor_trim.albedo_color = Color("#9aa7b8")
	armor_trim.metallic = 0.56
	armor_trim.roughness = 0.32
	armor_trim.normal_enabled = true
	armor_trim.normal_texture = TEX_METAL_NORMAL
	armor_trim.normal_scale = 0.25
	armor_trim.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cloak_kael := StandardMaterial3D.new()
	cloak_kael.albedo_color = Color("#28313d")
	cloak_kael.roughness = 0.84
	cloak_kael.metallic = 0.06
	cloak_kael.normal_enabled = true
	cloak_kael.normal_texture = TEX_FABRIC_NORMAL
	cloak_kael.normal_scale = 0.18
	cloak_kael.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cloak_vesper := StandardMaterial3D.new()
	cloak_vesper.albedo_color = Color("#565a76")
	cloak_vesper.roughness = 0.78
	cloak_vesper.metallic = 0.10
	cloak_vesper.normal_enabled = true
	cloak_vesper.normal_texture = TEX_FABRIC_NORMAL
	cloak_vesper.normal_scale = 0.18
	cloak_vesper.cull_mode = BaseMaterial3D.CULL_DISABLED

	var alba_copper := StandardMaterial3D.new()
	alba_copper.albedo_color = Color("#b57e4c")
	alba_copper.metallic = 0.56
	alba_copper.roughness = 0.36
	alba_copper.normal_enabled = true
	alba_copper.normal_texture = TEX_METAL_NORMAL
	alba_copper.normal_scale = 0.24
	alba_copper.cull_mode = BaseMaterial3D.CULL_DISABLED

	var alba_teal := StandardMaterial3D.new()
	alba_teal.albedo_color = Color("#3e8289")
	alba_teal.metallic = 0.16
	alba_teal.roughness = 0.54
	alba_teal.normal_enabled = true
	alba_teal.normal_texture = TEX_METAL_NORMAL
	alba_teal.normal_scale = 0.20
	alba_teal.cull_mode = BaseMaterial3D.CULL_DISABLED

	var alba_cyan := StandardMaterial3D.new()
	alba_cyan.albedo_color = Color("#3ce8f5")
	alba_cyan.roughness = 0.20
	alba_cyan.emission_enabled = true
	alba_cyan.emission = Color("#3ce8f5")
	alba_cyan.emission_energy_multiplier = 1.25
	alba_cyan.cull_mode = BaseMaterial3D.CULL_DISABLED

	var head_mat := StandardMaterial3D.new()
	head_mat.vertex_color_use_as_albedo = true
	head_mat.vertex_color_is_srgb = true
	head_mat.roughness = 0.72
	head_mat.metallic = 0.04

	_shared_mats = {
		"armor_dark": armor_dark,
		"armor_slate": armor_slate,
		"armor_trim": armor_trim,
		"cloak_kael": cloak_kael,
		"cloak_vesper": cloak_vesper,
		"alba_copper": alba_copper,
		"alba_teal": alba_teal,
		"alba_cyan": alba_cyan,
		"head_mat": head_mat,
	}
	return _shared_mats


static func get_shared_material_count() -> int:
	return _get_shared_materials().size()


static func _get_shadow_mesh() -> ArrayMesh:
	if _shared_shadow_mesh != null:
		return _shared_shadow_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var sides := 12
	for i in range(sides):
		var u := Vector2.from_angle(TAU * float(i) / float(sides))
		var v := Vector2.from_angle(TAU * float(i + 1) / float(sides))
		var pts := [
			[Vector2.ZERO, 0.30], [u * 0.52, 0.20], [v * 0.52, 0.20],
			[u * 0.52, 0.20], [u, 0.0], [v, 0.0],
			[u * 0.52, 0.20], [v, 0.0], [v * 0.52, 0.20],
		]
		for d: Array in pts:
			var p: Vector2 = d[0]
			st.set_color(Color(0.04, 0.06, 0.07, float(d[1])))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, 0.014, p.y))
	_shared_shadow_mesh = st.commit()
	return _shared_shadow_mesh


func setup(role_name: String, accent_color: Color) -> bool:
	role = role_name
	name = "GreyVeilRig_" + role.capitalize()

	rig = SOURCE_RIG.instantiate() as Node3D
	if rig == null:
		return false
	add_child(rig)

	# Natural differentiated proportions per character
	if role == "kael":
		rig.scale = Vector3(1.04, 1.01, 1.03)
	elif role == "vesper":
		rig.scale = Vector3(0.93, 1.04, 0.94)
	else:
		rig.scale = Vector3(0.96, 0.98, 0.96)

	animation = _find_node(rig, "AnimationPlayer") as AnimationPlayer
	skeleton = _find_node(rig, "Skeleton3D") as Skeleton3D
	if animation == null or skeleton == null:
		return false
	if not animation.has_animation("Idle") or not animation.has_animation("Walk") or not animation.has_animation("Jog_Fwd"):
		return false

	# Instance-specific body PBR material (allows hit flash without affecting other characters)
	body_mat = StandardMaterial3D.new()
	body_mat.vertex_color_use_as_albedo = true
	body_mat.vertex_color_is_srgb = true
	body_mat.roughness = 0.58 if role != "elian" else 0.74
	body_mat.metallic = 0.24 if role == "kael" else (0.18 if role == "vesper" else 0.06)
	body_mat.normal_enabled = true
	body_mat.normal_texture = TEX_METAL_NORMAL if role != "elian" else TEX_FABRIC_NORMAL
	body_mat.normal_scale = 0.26 if role != "elian" else 0.14
	if role != "elian":
		body_mat.roughness_texture = TEX_METAL_ROUGH
		body_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	body_mat.uv1_scale = Vector3(3.0, 3.0, 3.0)

	visor_mat = StandardMaterial3D.new()
	visor_mat.albedo_color = accent_color
	visor_mat.roughness = 0.18
	visor_mat.metallic = 0.15
	visor_mat.emission_enabled = true
	visor_mat.emission = accent_color
	visor_mat.emission_energy_multiplier = 1.25

	var src_meshes := rig.find_children("*", "MeshInstance3D", true, false)
	for m: MeshInstance3D in src_meshes:
		if m.name == PACK_NAME:
			m.get_parent().remove_child(m)
			m.free()
			continue
		if m.name in [BODY_NAME, HEAD_NAME] and m.mesh is ArrayMesh:
			if not _prepare_skinned_mesh(m):
				return false

	if rig_meshes.size() != 2:
		return false

	if not _ensure_local_loops():
		return false

	# Cache frequently animated bone indices, inverse rest bases & canonical local +X axes once
	for bname: String in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]:
		var bidx := skeleton.find_bone(bname)
		_bone_ids[bname] = bidx
		if bidx >= 0:
			var r_inv := skeleton.get_bone_global_rest(bidx).basis.inverse()
			_bone_rest_inv[bname] = r_inv
			_bone_local_right[bname] = (r_inv * Vector3.RIGHT).normalized()

	var cb_list: Array[int] = []
	for cname: String in ["foot_l", "foot_r", "ball_l", "ball_r", "calf_l", "calf_r"]:
		var ci: int = int(_bone_ids.get(cname, -1))
		if ci >= 0:
			cb_list.append(ci)
	_contact_bone_ids = PackedInt32Array(cb_list)
	_gcache_bone_origins.resize(_contact_bone_ids.size())
	_gcache_bone_up.resize(_contact_bone_ids.size())

	_build_role_armor()
	_build_contact_shadow()
	_build_skin_support_cache()

	# Finalize LOD triangle & vertex totals (note: body/head LODs share the same vertex buffer and change indices only)
	for lv in range(3):
		lod_triangle_counts[lv] = base_lod_tris[lv] + armor_lod_tris[lv] + 36 # +36 contact shadow
		lod_vertex_counts[lv] = base_vertex_count + armor_lod_verts[lv] + 108 # +108 contact shadow verts

	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation.play("Idle")
	animation.advance(0.0)
	_current_clip = "Idle"
	selected_level = -1
	select_lod(0)
	return true


func _find_node(node: Node, cls_name: String) -> Node:
	if node.is_class(cls_name):
		return node
	for child in node.get_children():
		var found := _find_node(child, cls_name)
		if found != null:
			return found
	return null


func _ensure_local_loops() -> bool:
	var src := animation.get_animation_library("")
	if src == null:
		return false
	var needs_copy := false
	for clip: String in ["Idle", "Walk", "Jog_Fwd"]:
		if animation.get_animation(clip).loop_mode != Animation.LOOP_LINEAR:
			needs_copy = true
	if not needs_copy:
		return true
	var local := AnimationLibrary.new()
	for clip: String in src.get_animation_list():
		var a := src.get_animation(clip)
		if clip in ["Idle", "Walk", "Jog_Fwd"] and a.loop_mode != Animation.LOOP_LINEAR:
			a = a.duplicate() as Animation
			a.loop_mode = Animation.LOOP_LINEAR
		if local.add_animation(clip, a) != OK:
			return false
	animation.remove_animation_library("")
	return animation.add_animation_library("", local) == OK


func _tailor_deform(p: Vector3, is_head: bool) -> Vector3:
	var q := p
	if is_head:
		var blend := smoothstep(1.466, 1.557, p.y)
		var upper := smoothstep(1.555, 1.64, p.y)
		var width := lerpf(0.98, 0.88, upper)
		var depth := lerpf(0.99, 0.91, upper)
		var id_scale := Vector3(1.03, 1.0, 1.02) if role == "kael" else (Vector3(0.93, 1.02, 0.95) if role == "vesper" else Vector3(0.98, 1.0, 0.99))
		q.x = p.x * lerpf(1.0, width * id_scale.x, blend)
		q.z = p.z * lerpf(1.0, depth * id_scale.z, blend)
		q.y = p.y - (p.y - 1.466) * 0.12 * blend
		return q

	# Refine boot silhouette while keeping sole Y strictly invariant
	var foot := 1.0 - smoothstep(0.105, 0.195, p.y)
	if foot > 0.0:
		var cx := 0.232 * signf(p.x)
		q.x = lerpf(p.x, cx + (p.x - cx) * 0.84, foot)
		q.z = lerpf(p.z, 0.035 + (p.z - 0.035) * 0.85, foot)
		return q

	# Role-tailored shoulder & chest sculpt
	var shoulder := smoothstep(1.16, 1.28, p.y) * (1.0 - smoothstep(1.385, 1.45, p.y))
	shoulder *= smoothstep(0.08, 0.18, absf(p.x)) * (1.0 - smoothstep(0.29, 0.41, absf(p.x)))
	if role == "kael":
		q.x = p.x * (1.0 + 0.14 * shoulder)
		q.z = p.z * (1.0 + 0.05 * shoulder)
	elif role == "vesper":
		var waist := smoothstep(0.92, 1.04, p.y) * (1.0 - smoothstep(1.12, 1.22, p.y))
		q.x = p.x * (1.0 - 0.08 * waist + 0.04 * shoulder)
		q.z = p.z * (1.0 - 0.05 * waist)
	else:
		q.x = p.x * (1.0 + 0.07 * shoulder)
	return q


func _tailor_normal(p: Vector3, n: Vector3, is_head: bool) -> Vector3:
	var dx := (_tailor_deform(p + Vector3.RIGHT * EPS, is_head) - _tailor_deform(p - Vector3.RIGHT * EPS, is_head)) / (2.0 * EPS)
	var dy := (_tailor_deform(p + Vector3.UP * EPS, is_head) - _tailor_deform(p - Vector3.UP * EPS, is_head)) / (2.0 * EPS)
	var dz := (_tailor_deform(p + Vector3.BACK * EPS, is_head) - _tailor_deform(p - Vector3.BACK * EPS, is_head)) / (2.0 * EPS)
	var jac := Basis(dx, dy, dz)
	if jac.determinant() <= 0.25:
		return n.normalized()
	return (jac.inverse().transposed() * n).normalized()


func _body_vertex_color(c: Color, p: Vector3) -> Color:
	var coat := p.y > 0.89 and c.r > 0.22 and c.r < 0.65 and c.r > c.g * 1.12 and c.g > c.b * 1.11
	var pants := p.y < 0.95 and c.g > c.r * 1.12 and c.g > c.b * 1.07
	var tone := clampf(maxf(c.r, maxf(c.g, c.b)) / 0.52, 0.58, 1.22)

	if role == "kael":
		if coat:
			var fab := Color("#232b36") # dark vanguard slate
			if p.y > 1.25 and absf(p.x) > 0.16:
				fab = Color("#181f28") # armored shoulder yoke
			elif p.y > 1.14 and p.y < 1.28 and absf(p.x) < 0.14 and p.z < -0.05:
				fab = Color("#46505e") # steel chest panel
			elif p.y > 0.95 and p.y < 1.03:
				fab = Color("#8f592c") # copper tactical belt
			return Color(fab.r * tone, fab.g * tone, fab.b * tone, c.a)
		if pants:
			var pt := clampf(maxf(c.r, maxf(c.g, c.b)) / 0.287, 0.78, 1.22)
			return Color(0.11 * pt, 0.13 * pt, 0.17 * pt, c.a)
		if p.y < 0.16:
			return Color(0.10 * tone, 0.11 * tone, 0.13 * tone, c.a)
		# Dark gauntlets for Kael
		if absf(p.x) > 0.30 and p.y > 0.90:
			return Color(0.18 * tone, 0.20 * tone, 0.24 * tone, c.a)
		return c.lerp(Color("#1f2630"), 0.55)

	if role == "vesper":
		if coat:
			var fab := Color("#393e52") # tactical indigo-slate
			if p.y > 1.24 and absf(p.x) < 0.15:
				fab = Color("#242736") # high dark yoke
			elif p.y > 1.05 and p.y < 1.14 and p.z < -0.04:
				fab = Color("#6a568a") # woven violet-mist sash trim
			elif absf(p.x) > 0.22 and p.y > 1.16 and p.y < 1.32:
				fab = Color("#51576c") # silver-slate sleeves
			return Color(fab.r * tone, fab.g * tone, fab.b * tone, c.a)
		if pants:
			var pt := clampf(maxf(c.r, maxf(c.g, c.b)) / 0.287, 0.78, 1.22)
			return Color(0.14 * pt, 0.14 * pt, 0.21 * pt, c.a)
		if p.y < 0.16:
			return Color(0.13 * tone, 0.12 * tone, 0.18 * tone, c.a)
		if absf(p.x) > 0.30 and p.y > 0.90:
			return Color(0.24 * tone, 0.22 * tone, 0.34 * tone, c.a)
		return c.lerp(Color("#2a2c3d"), 0.50)

	# Elian — Técnico de Alba (warm civic ivory tunic + teal vest + copper belt + Alba badge)
	if coat:
		var fab := Color("#e2ddd0") # cream sleeves & under-tunic
		if absf(p.x) < 0.21 and p.y > 0.99 and p.y < 1.36:
			fab = Color("#347177") # Alba civic technician vest
		if p.y > 0.94 and p.y < 1.01:
			fab = Color("#9f6c3f") # copper tool belt
		if p.y > 1.27 and absf(p.x) < 0.11 and p.z < -0.06:
			fab = Color("#ebe7dc") # crisp collar
		if p.y > 1.17 and p.y < 1.25 and p.x > 0.055 and p.x < 0.13 and p.z < -0.07:
			fab = Color("#d7a34b") # Alba copper-gold emblem
		return Color(fab.r * tone, fab.g * tone, fab.b * tone, c.a)
	if pants:
		var pt := clampf(maxf(c.r, maxf(c.g, c.b)) / 0.287, 0.78, 1.22)
		return Color(0.16 * pt, 0.23 * pt, 0.25 * pt, c.a)
	if p.y < 0.16:
		return Color(0.14 * tone, 0.13 * tone, 0.12 * tone, c.a)
	return c


func _head_vertex_color(c: Color, p: Vector3) -> Color:
	if role == "kael":
		# Tactical matte-graphite under-helm covering head cleanly
		var shade := clampf((c.r + c.g + c.b) / 1.4, 0.55, 1.15)
		return Color(0.13 * shade, 0.16 * shade, 0.21 * shade, c.a)
	if role == "vesper":
		# Dark obsidian hood/cowl mask with subtle violet-slate tone
		var shade := clampf((c.r + c.g + c.b) / 1.4, 0.55, 1.15)
		return Color(0.17 * shade, 0.18 * shade, 0.26 * shade, c.a)
	# Elian: natural warm skin + dark espresso hair
	var hair := p.y > 1.59 and c.r < 0.42 and c.g < 0.35 and c.b < 0.30 and c.r > c.g * 1.07
	if hair:
		var ht := clampf((c.r + c.g + c.b) / 0.57, 0.6, 1.4)
		return Color(0.16 * ht, 0.10 * ht, 0.07 * ht, c.a)
	if c.r > 0.60 and c.r > c.g * 1.10 and c.g > c.b * 1.07:
		return Color(c.r * 0.90, c.g * 0.80, c.b * 0.71, c.a)
	return c


func _prepare_skinned_mesh(mesh_node: MeshInstance3D) -> bool:
	var source := mesh_node.mesh as ArrayMesh
	var arrays: Array = source.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if positions.is_empty() or colors.size() != positions.size() or normals.size() != positions.size() or indices.is_empty():
		return false

	var is_head := (mesh_node.name == HEAD_NAME)
	# Generate planar UVs if missing so PBR normal/roughness maps shade cleanly across clothing
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	if uvs.size() != positions.size():
		uvs = PackedVector2Array()
		uvs.resize(positions.size())
		for i in range(positions.size()):
			var p := positions[i]
			uvs[i] = Vector2(p.x * 1.4 + p.z * 0.6, p.y * 1.4)
		arrays[Mesh.ARRAY_TEX_UV] = uvs

	for i in range(positions.size()):
		var p := positions[i]
		var c := colors[i]
		colors[i] = _head_vertex_color(c, p) if is_head else _body_vertex_color(c, p)
		var q := _tailor_deform(p, is_head)
		if q != p:
			positions[i] = q
			normals[i] = _tailor_normal(p, normals[i], is_head)

	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals

	var stored = source.get("_surfaces")
	if not (stored is Array) or stored.size() != 1:
		return false
	var lods = stored[0].get("lods", [])
	if not (lods is Array) or lods.size() < 3:
		return false

	# 3-tier LOD index slots (in Godot _surfaces[0].lods, odd indices hold PackedByteArray index lists):
	#   Body: lods[1]=4882, lods[3]=2440, lods[5]=1220 tris
	#   Head: Elian open face keeps full/394/196; Kael & Vesper helmet-covered heads use 394/196/196
	var slots: Array = ([1, 3, 3] if role != "elian" else [-1, 1, 3]) if is_head else [1, 3, 5]
	var variants: Array[ArrayMesh] = []
	var mats := _get_shared_materials()
	var mat_use: Material = mats["head_mat"] if is_head else body_mat

	for lv in range(3):
		var use_idx := indices
		if slots[lv] >= 0 and slots[lv] < lods.size():
			var raw = lods[slots[lv]]
			if raw is PackedByteArray and not raw.is_empty() and raw.size() % 6 == 0:
				use_idx = PackedInt32Array()
				use_idx.resize(raw.size() / 2)
				for j in range(use_idx.size()):
					use_idx[j] = raw.decode_u16(j * 2)
		arrays[Mesh.ARRAY_INDEX] = use_idx
		var variant := ArrayMesh.new()
		var flags: int = source.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		variant.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		variant.surface_set_material(0, mat_use)
		variant.custom_aabb = source.get_aabb().grow(0.12)
		variants.append(variant)
		base_lod_tris[lv] += use_idx.size() / 3

	base_vertex_count += positions.size()
	if not is_head:
		_body_mesh_idx = rig_meshes.size()
	mesh_levels.append(variants)
	rig_meshes.append(mesh_node)
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface_count += 1
	return true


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


func _make_attachment(bone_name: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.name = "Attach_" + bone_name
	ba.bone_name = bone_name
	skeleton.add_child(ba)
	var align := Node3D.new()
	align.name = "Aligned_" + bone_name
	var idx := skeleton.find_bone(bone_name)
	if idx >= 0:
		# Cancel the bone's rest rotation so local axes match character space (+X right, +Y up, -Z forward)
		align.basis = skeleton.get_bone_global_rest(idx).basis.inverse()
	ba.add_child(align)
	return align


func _add_armor_part(parent: Node3D, part_name: String, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, tier: int = 0) -> MeshInstance3D:
	## tier: 0 = always visible (LOD0..2), 1 = LOD0..1 only, 2 = LOD0 detail only
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	armor_all.append(mi)
	if tier >= 2:
		armor_detail.append(mi)
	elif tier == 1:
		armor_mid.append(mi)
	var tris := _mesh_tris(mesh)
	var verts := _mesh_verts(mesh)
	armor_lod_tris[0] += tris
	armor_lod_verts[0] += verts
	if tier <= 1:
		armor_lod_tris[1] += tris
		armor_lod_verts[1] += verts
	if tier == 0:
		armor_lod_tris[2] += tris
		armor_lod_verts[2] += verts
	surface_count += 1
	return mi


func _make_beveled_plate(w: float, h: float, d: float, bevel: float = 0.025) -> ArrayMesh:
	## Sculpted chamfered hexagonal armor plate (smooth edges, not raw boxes).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hh := h * 0.5
	var hd := d * 0.5
	var b := minf(bevel, minf(hw, hh) * 0.45)
	var front := [
		Vector3(-hw + b, -hh, -hd), Vector3(hw - b, -hh, -hd),
		Vector3(hw, -hh + b, -hd), Vector3(hw, hh - b, -hd),
		Vector3(hw - b, hh, -hd), Vector3(-hw + b, hh, -hd),
		Vector3(-hw, hh - b, -hd), Vector3(-hw, -hh + b, -hd),
	]
	var back: Array[Vector3] = []
	for pt: Vector3 in front:
		back.append(Vector3(pt.x * 1.06, pt.y * 1.04, hd))
	var fc := Vector3(0.0, 0.0, -hd - b * 0.35)
	var bc := Vector3(0.0, 0.0, hd)
	for i in range(8):
		var j := (i + 1) % 8
		# Front faceted face
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(fc)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(front[j])
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(front[i])
		# Back face
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(bc)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(back[i])
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(back[j])
		# Bevel side rim
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(front[i])
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(front[j])
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(back[j])
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(front[i])
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(back[j])
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(back[i])
	st.generate_normals()
	return st.commit()


func _make_tapered_cloak(top_w: float, bot_w: float, length: float, curve_z: float) -> ArrayMesh:
	## Flowing segmented drape panel (3 vertical bends, double-sided fabric).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 4
	var ring_pts: Array = []
	for r in range(rows):
		var u := float(r) / float(rows - 1)
		var hw := lerpf(top_w * 0.5, bot_w * 0.5, u)
		var y := -u * length
		var z := 0.04 + sin(u * PI * 0.7) * curve_z + u * 0.10
		ring_pts.append([
			Vector3(-hw, y, z - 0.03),
			Vector3(0.0, y, z + 0.025),
			Vector3(hw, y, z - 0.03),
		])
	for r in range(rows - 1):
		var u0 := float(r) / float(rows - 1)
		var u1 := float(r + 1) / float(rows - 1)
		for c in range(2):
			var a: Vector3 = ring_pts[r][c]
			var b: Vector3 = ring_pts[r][c + 1]
			var d: Vector3 = ring_pts[r + 1][c]
			var e: Vector3 = ring_pts[r + 1][c + 1]
			st.set_uv(Vector2(float(c) * 0.5, u0)); st.add_vertex(a)
			st.set_uv(Vector2(float(c + 1) * 0.5, u0)); st.add_vertex(b)
			st.set_uv(Vector2(float(c + 1) * 0.5, u1)); st.add_vertex(e)
			st.set_uv(Vector2(float(c) * 0.5, u0)); st.add_vertex(a)
			st.set_uv(Vector2(float(c + 1) * 0.5, u1)); st.add_vertex(e)
			st.set_uv(Vector2(float(c) * 0.5, u1)); st.add_vertex(d)
	st.generate_normals()
	return st.commit()


func _build_role_armor() -> void:
	var mats := _get_shared_materials()
	var att_head := _make_attachment("head")
	var att_chest := _make_attachment("spine_03")
	var att_ul := _make_attachment("upperarm_l")
	var att_ur := _make_attachment("upperarm_r")
	var att_fl := _make_attachment("lowerarm_l")
	var att_fr := _make_attachment("lowerarm_r")

	if role == "kael":
		visor_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Sculpted Vanguard helm shell + angular amber visor + crest (local -Z = front)
		var helm_shell := SphereMesh.new()
		helm_shell.radius = 0.145
		helm_shell.height = 0.27
		helm_shell.radial_segments = 10
		helm_shell.rings = 5
		_add_armor_part(att_head, "KaelHelmShell", helm_shell, mats["armor_dark"], Vector3(0.0, 0.06, 0.00), Vector3.ZERO, 0)

		var crest := _make_beveled_plate(0.058, 0.11, 0.22, 0.014)
		_add_armor_part(att_head, "KaelHelmCrest", crest, mats["armor_trim"], Vector3(0.0, 0.18, 0.01), Vector3(-0.10, 0.0, 0.0), 0)

		var visor := _make_beveled_plate(0.21, 0.052, 0.042, 0.012)
		_add_armor_part(att_head, "KaelVisorAmber", visor, visor_mat, Vector3(0.0, 0.072, -0.125), Vector3.ZERO, 0)

		# Layered chest cuirass + amber power core (front -Z) + back armor & cape (+Z)
		var cuirass := _make_beveled_plate(0.35, 0.29, 0.072, 0.042)
		_add_armor_part(att_chest, "KaelCuirass", cuirass, mats["armor_dark"], Vector3(0.0, 0.12, -0.115), Vector3(0.06, 0.0, 0.0), 0)
		var core := _make_beveled_plate(0.095, 0.095, 0.032, 0.022)
		_add_armor_part(att_chest, "KaelCoreAmber", core, visor_mat, Vector3(0.0, 0.135, -0.155), Vector3(0.06, 0.0, 0.0), 0)
		var back_plate := _make_beveled_plate(0.29, 0.26, 0.06, 0.035)
		_add_armor_part(att_chest, "KaelBackPlate", back_plate, mats["armor_trim"], Vector3(0.0, 0.14, 0.125), Vector3(-0.06, 0.0, 0.0), 1)
		var cloak := _make_tapered_cloak(0.34, 0.46, 0.72, 0.05)
		_add_armor_part(att_chest, "KaelCape", cloak, mats["cloak_kael"], Vector3(0.0, 0.24, 0.135), Vector3.ZERO, 1)

		# Layered angular vanguard pauldrons on real shoulder bones (tier 0 preserves wide silhouette at all LODs)
		var pauldron := _make_beveled_plate(0.22, 0.15, 0.20, 0.032)
		var p_strip := _make_beveled_plate(0.14, 0.032, 0.18, 0.008)
		_add_armor_part(att_ul, "KaelPauldronL", pauldron, mats["armor_dark"], Vector3(-0.05, 0.03, 0.0), Vector3(0.0, 0.0, 0.28), 0)
		_add_armor_part(att_ul, "KaelPauldronTrimL", p_strip, visor_mat, Vector3(-0.06, 0.088, 0.0), Vector3(0.0, 0.0, 0.28), 2)
		_add_armor_part(att_ur, "KaelPauldronR", pauldron, mats["armor_dark"], Vector3(0.05, 0.03, 0.0), Vector3(0.0, 0.0, -0.28), 0)
		_add_armor_part(att_ur, "KaelPauldronTrimR", p_strip, visor_mat, Vector3(0.06, 0.088, 0.0), Vector3(0.0, 0.0, -0.28), 2)

		# Forearm energy gauntlets
		var cuff := SphereMesh.new()
		cuff.radius = 0.066
		cuff.height = 0.15
		cuff.radial_segments = 8
		cuff.rings = 3
		_add_armor_part(att_fl, "KaelGauntletL", cuff, visor_mat, Vector3(-0.06, -0.05, -0.08), Vector3.ZERO, 2)
		_add_armor_part(att_fr, "KaelGauntletR", cuff, visor_mat, Vector3(0.06, -0.05, -0.08), Vector3.ZERO, 2)

	elif role == "vesper":
		visor_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Sleek tactical mask/cowl + vertical violet visor + tall crest diadem (tier 0 keeps silhouette distinct at all LODs)
		var cowl := SphereMesh.new()
		cowl.radius = 0.138
		cowl.height = 0.27
		cowl.radial_segments = 10
		cowl.rings = 5
		_add_armor_part(att_head, "VesperCowl", cowl, mats["armor_slate"], Vector3(0.0, 0.062, 0.00), Vector3.ZERO, 0)

		var fin := _make_beveled_plate(0.042, 0.18, 0.23, 0.012)
		_add_armor_part(att_head, "VesperDiadem", fin, mats["armor_trim"], Vector3(0.0, 0.18, 0.02), Vector3(-0.22, 0.0, 0.0), 0)

		var visor := _make_beveled_plate(0.062, 0.145, 0.040, 0.014)
		_add_armor_part(att_head, "VesperVisorViolet", visor, visor_mat, Vector3(0.0, 0.068, -0.124), Vector3.ZERO, 0)

		# Sculptural Velo Gris collar mantle + tapered chest weave (front -Z) + long cloak (+Z)
		var collar := CylinderMesh.new()
		collar.top_radius = 0.20
		collar.bottom_radius = 0.26
		collar.height = 0.13
		collar.radial_segments = 10
		collar.rings = 1
		_add_armor_part(att_chest, "VesperCollarMantle", collar, mats["armor_slate"], Vector3(0.0, 0.23, 0.01), Vector3(-0.08, 0.0, 0.0), 0)

		var chest_weave := _make_beveled_plate(0.28, 0.29, 0.055, 0.042)
		_add_armor_part(att_chest, "VesperChestWeave", chest_weave, mats["armor_dark"], Vector3(0.0, 0.10, -0.105), Vector3(0.05, 0.0, 0.0), 1)
		var sigil := _make_beveled_plate(0.072, 0.13, 0.028, 0.02)
		_add_armor_part(att_chest, "VesperCoreViolet", sigil, visor_mat, Vector3(0.0, 0.12, -0.138), Vector3(0.05, 0.0, 0.0), 0)
		var cloak := _make_tapered_cloak(0.36, 0.56, 0.90, 0.07)
		_add_armor_part(att_chest, "VesperCloak", cloak, mats["cloak_vesper"], Vector3(0.0, 0.24, 0.13), Vector3.ZERO, 1)

		# Sleek swept shoulder fins
		var fin_sh := _make_beveled_plate(0.18, 0.095, 0.16, 0.022)
		_add_armor_part(att_ul, "VesperShoulderL", fin_sh, mats["armor_slate"], Vector3(-0.04, 0.04, 0.0), Vector3(0.0, 0.0, 0.36), 1)
		_add_armor_part(att_ur, "VesperShoulderR", fin_sh, mats["armor_slate"], Vector3(0.04, 0.04, 0.0), Vector3(0.0, 0.0, -0.36), 1)

		# Arcane focus prism orbiting right hand
		var att_hr := _make_attachment("hand_r")
		var prism := CylinderMesh.new()
		prism.top_radius = 0.0
		prism.bottom_radius = 0.078
		prism.height = 0.22
		prism.radial_segments = 6
		prism.rings = 1
		focus_prism = _add_armor_part(att_hr, "VesperArcanePrism", prism, visor_mat, Vector3(0.06, -0.02, -0.14), Vector3(0.35, 0.0, 0.0), 0)

		var cuff := SphereMesh.new()
		cuff.radius = 0.056
		cuff.height = 0.13
		cuff.radial_segments = 8
		cuff.rings = 3
		_add_armor_part(att_fl, "VesperCuffL", cuff, visor_mat, Vector3(-0.06, -0.05, -0.08), Vector3.ZERO, 2)
		_add_armor_part(att_fr, "VesperCuffR", cuff, visor_mat, Vector3(0.06, -0.05, -0.08), Vector3.ZERO, 2)

	else:
		# Elian: open human face & hair preserved! Compact Alba field kit on BACK (+Z) + wrist holo-reader
		var kit := _make_beveled_plate(0.24, 0.28, 0.10, 0.032)
		_add_armor_part(att_chest, "ElianFieldPack", kit, mats["alba_teal"], Vector3(0.0, 0.12, 0.145), Vector3(-0.04, 0.0, 0.0), 0)
		var trim := _make_beveled_plate(0.20, 0.055, 0.035, 0.012)
		_add_armor_part(att_chest, "ElianPackCopper", trim, mats["alba_copper"], Vector3(0.0, 0.21, 0.20), Vector3(-0.04, 0.0, 0.0), 1)
		var cell := _make_beveled_plate(0.072, 0.11, 0.028, 0.014)
		_add_armor_part(att_chest, "ElianPackCell", cell, mats["alba_cyan"], Vector3(0.0, 0.09, 0.20), Vector3(-0.04, 0.0, 0.0), 2)
		var badge_chest := _make_beveled_plate(0.065, 0.065, 0.02, 0.015)
		_add_armor_part(att_chest, "ElianAlbaBadge", badge_chest, mats["alba_copper"], Vector3(0.095, 0.14, -0.115), Vector3(0.05, 0.0, 0.0), 1)
		var reader := _make_beveled_plate(0.065, 0.085, 0.03, 0.01)
		_add_armor_part(att_fl, "ElianWristReader", reader, mats["alba_cyan"], Vector3(-0.06, -0.04, -0.09), Vector3.ZERO, 2)


func _build_contact_shadow() -> void:
	contact_shadow = MeshInstance3D.new()
	contact_shadow.name = "ContactShadow"
	contact_shadow.mesh = _get_shadow_mesh()
	contact_shadow.scale = Vector3(0.46 if role == "kael" else 0.42, 1.0, 0.46 if role == "kael" else 0.42)
	contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact_shadow)


func select_lod(level: int) -> void:
	var lv := clampi(level, 0, 2)
	if lv == selected_level:
		return
	selected_level = lv
	for i in range(rig_meshes.size()):
		rig_meshes[i].mesh = mesh_levels[i][lv]
	for m: MeshInstance3D in armor_detail:
		if is_instance_valid(m):
			m.visible = (lv == 0)
	for m: MeshInstance3D in armor_mid:
		if is_instance_valid(m):
			m.visible = (lv <= 1)
	selected_triangles = lod_triangle_counts[lv]
	selected_vertices = lod_vertex_counts[lv]
	_gcache_valid = false
	if is_inside_tree() and is_instance_valid(skeleton):
		_ground_rig_to_floor(last_pose_mode, 0.0)


func update_lod_for_camera(cam_pos: Vector3) -> void:
	var dist := global_position.distance_to(cam_pos)
	var next_lv := selected_level
	if selected_level <= 0:
		if dist >= LOD2_ENTER:
			next_lv = 2
		elif dist >= LOD1_ENTER:
			next_lv = 1
		else:
			next_lv = 0
	elif selected_level == 1:
		if dist >= LOD2_ENTER:
			next_lv = 2
		elif dist <= LOD1_EXIT:
			next_lv = 0
	else:
		if dist <= LOD1_EXIT:
			next_lv = 0
		elif dist <= LOD2_EXIT:
			next_lv = 1
	select_lod(next_lv)


func set_hit_flash(flashing: bool, visor_energy: float) -> void:
	if is_instance_valid(visor_mat):
		if flashing:
			visor_mat.emission = Color.WHITE
			visor_mat.emission_energy_multiplier = 2.3
		else:
			visor_mat.emission = visor_mat.albedo_color
			visor_mat.emission_energy_multiplier = visor_energy
	if is_instance_valid(body_mat) and flashing != _hit_flash_active:
		_hit_flash_active = flashing
		body_mat.emission_enabled = flashing
		if flashing:
			body_mat.emission = Color(0.55, 0.72, 0.80)
			body_mat.emission_energy_multiplier = 0.55


func _apply_bone_additive(bone_key: String, target_euler: Vector3, dt: float) -> void:
	var cur: Vector3 = _gesture_blend.get(bone_key, Vector3.ZERO)
	if cur.length_squared() < 1e-7 and target_euler.length_squared() < 1e-7:
		return
	var idx: int = int(_bone_ids.get(bone_key, -1))
	if idx < 0 or not is_instance_valid(skeleton):
		return
	cur = cur.lerp(target_euler, minf(1.0, dt * 10.0))
	if cur.length_squared() < 1e-7 and target_euler.length_squared() < 1e-7:
		cur = Vector3.ZERO
	_gesture_blend[bone_key] = cur
	if cur.length_squared() > 0.00001:
		var base_q: Quaternion = skeleton.get_bone_pose_rotation(idx)
		skeleton.set_bone_pose_rotation(idx, base_q * Quaternion.from_euler(cur))


func _apply_bone_world_pitch(bone_key: String, target_angle: float, dt: float) -> void:
	## Rotates a bone cleanly around the character's cached canonical right axis (+X),
	## skipping zero-op updates when both current and target angles are zero.
	var blend_key := "wp_" + bone_key
	var cur: float = float(_gesture_blend.get(blend_key, 0.0))
	if absf(cur) < 0.0004 and absf(target_angle) < 0.0004:
		return
	var idx: int = int(_bone_ids.get(bone_key, -1))
	if idx < 0 or not is_instance_valid(skeleton) or not _bone_local_right.has(bone_key):
		return
	cur = lerpf(cur, target_angle, minf(1.0, dt * 10.0))
	if absf(cur) < 0.0004 and absf(target_angle) < 0.0004:
		cur = 0.0
	_gesture_blend[blend_key] = cur
	if absf(cur) > 0.0005:
		var local_axis: Vector3 = _bone_local_right[bone_key]
		var base_q: Quaternion = skeleton.get_bone_pose_rotation(idx)
		skeleton.set_bone_pose_rotation(idx, base_q * Quaternion(local_axis, cur))


var _floor_node: Node = null


func set_floor_sampler(cb: Callable) -> void:
	floor_sampler = cb
	var obj := cb.get_object()
	_floor_node = (obj as Node) if (obj is Node and obj.has_method("raycast_visible_floor_y")) else null
	_gcache_valid = false
	if is_inside_tree() and is_instance_valid(skeleton):
		_ground_rig_to_floor(last_pose_mode, 0.0)


func _get_floor_state_key() -> int:
	if _floor_node != null and is_instance_valid(_floor_node):
		if _floor_node.has_method("get_floor_state_key"):
			return int(_floor_node.get_floor_state_key())
		return -1
	if floor_sampler.is_valid():
		return -1
	return 0


func _sample_visible_floor_y(world_pos: Vector3) -> float:
	if _floor_node != null and is_instance_valid(_floor_node):
		return _floor_node.raycast_visible_floor_y(world_pos)
	if floor_sampler.is_valid():
		return float(floor_sampler.call(world_pos))
	return global_position.y


func _sample_visible_floor_y_exact(world_pos: Vector3) -> float:
	if _floor_node != null and is_instance_valid(_floor_node):
		if _floor_node.has_method("raycast_visible_floor_y_exact"):
			return _floor_node.raycast_visible_floor_y_exact(world_pos)
		return _floor_node.raycast_visible_floor_y(world_pos)
	if floor_sampler.is_valid():
		return float(floor_sampler.call(world_pos))
	return global_position.y


func _build_skin_support_cache() -> void:
	## Precomputes compact, deduplicated per-LOD lower-body support vertices (complete boot/sole
	## coverage <= 0.14 m plus directional hull extrema for shins/knees <= 0.56 m) stored in flat
	## typed Packed*Arrays for zero-alloc LBS grounding that catches narrow 10 cm curbs cleanly.
	_skin_bind_skel_idx = PackedInt32Array()
	_skin_bind_poses.clear()
	_support_bind_ids = PackedInt32Array()
	for lv in range(3):
		_lod_pos[lv] = PackedVector3Array()
		_lod_b0[lv] = PackedInt32Array()
		_lod_b1[lv] = PackedInt32Array()
		_lod_b2[lv] = PackedInt32Array()
		_lod_b3[lv] = PackedInt32Array()
		_lod_w0[lv] = PackedFloat32Array()
		_lod_w1[lv] = PackedFloat32Array()
		_lod_w2[lv] = PackedFloat32Array()
		_lod_w3[lv] = PackedFloat32Array()
	if _body_mesh_idx < 0 or _body_mesh_idx >= rig_meshes.size() or not is_instance_valid(skeleton):
		return
	var body_mi: MeshInstance3D = rig_meshes[_body_mesh_idx]
	var skin: Skin = body_mi.skin
	if skin == null or skin.get_bind_count() == 0:
		return

	var bind_n: int = skin.get_bind_count()
	_skin_bind_skel_idx.resize(bind_n)
	for bi in range(bind_n):
		var bname := skin.get_bind_name(bi)
		var si: int = skeleton.find_bone(bname) if not bname.is_empty() else skin.get_bind_bone(bi)
		_skin_bind_skel_idx[bi] = si
		_skin_bind_poses.append(skin.get_bind_pose(bi))

	# 10 downward-focused directional probes per lower-body bone capture every ankle & kneecap hull vertex
	var dirs: Array[Vector3] = [
		Vector3(0, -1, 0),
		Vector3(0, -0.75, -0.66), Vector3(0, -0.75, 0.66),
		Vector3(0.66, -0.75, 0), Vector3(-0.66, -0.75, 0),
		Vector3(0.55, -0.65, -0.55), Vector3(-0.55, -0.65, -0.55),
		Vector3(0.55, -0.65, 0.55), Vector3(-0.55, -0.65, 0.55),
		Vector3(0, 0.35, -0.94),
	]
	var used_binds_set: Dictionary = {}
	var max_support_cnt: int = 0
	for lv in range(3):
		var m: ArrayMesh = mesh_levels[_body_mesh_idx][lv]
		var arr: Array = m.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones = arr[Mesh.ARRAY_BONES]
		var weights = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if verts.is_empty() or bones == null or weights == null or idx.is_empty():
			continue
		var inf_n: int = bones.size() / verts.size()
		var unique_vi: Dictionary = {}
		for k in idx:
			unique_vi[k] = true

		# Group lower-body vertices (rest y <= 0.56 m) by primary bone AND collect all boot-sole vertices (y <= 0.075 m)
		var by_bone: Dictionary = {}
		var sole_vi: Array[int] = []
		for vi_key in unique_vi.keys():
			var vi: int = int(vi_key)
			var p: Vector3 = verts[vi]
			if p.y > 0.56:
				continue
			if p.y <= 0.075:
				sole_vi.append(vi)
			var primary_b: int = int(bones[vi * inf_n])
			var primary_w: float = float(weights[vi * inf_n])
			for j in range(1, inf_n):
				var wj: float = float(weights[vi * inf_n + j])
				if wj > primary_w:
					primary_w = wj
					primary_b = int(bones[vi * inf_n + j])
			if not by_bone.has(primary_b):
				by_bone[primary_b] = []
			by_bone[primary_b].append(vi)

		# Sort sole vertices bottom-up so the lowest sole points are always retained first when deduplicating (<= 1.4 cm)
		sole_vi.sort_custom(func(a: int, b: int) -> bool: return verts[a].y < verts[b].y)
		var chosen_vi: Array[int] = []
		var chosen_pts: Array[Vector3] = []
		for vi: int in sole_vi:
			var pt: Vector3 = verts[vi]
			var dup := false
			for prev: Vector3 in chosen_pts:
				if prev.distance_squared_to(pt) < 0.000196:
					dup = true
					break
			if not dup:
				chosen_vi.append(vi)
				chosen_pts.append(pt)

		# Add directional hull extrema for shins, knees, and ankles (deduplicated <= 1.0 cm)
		for pb in by_bone.keys():
			var list: Array = by_bone[pb]
			var bone_hull: Dictionary = {}
			for d: Vector3 in dirs:
				var best_vi: int = -1
				var best_dot: float = -INF
				for vi_val in list:
					var vi: int = int(vi_val)
					var dp: float = verts[vi].dot(d)
					if dp > best_dot:
						best_dot = dp
						best_vi = vi
				if best_vi >= 0:
					bone_hull[best_vi] = true
			for vi_key in bone_hull.keys():
				var vi: int = int(vi_key)
				var pt: Vector3 = verts[vi]
				var dup := false
				for prev: Vector3 in chosen_pts:
					if prev.distance_squared_to(pt) < 0.0001:
						dup = true
						break
				if not dup:
					chosen_vi.append(vi)
					chosen_pts.append(pt)

		var cnt := chosen_vi.size()
		max_support_cnt = maxi(max_support_cnt, cnt)
		var p_arr := PackedVector3Array(); p_arr.resize(cnt)
		var b0_arr := PackedInt32Array(); b0_arr.resize(cnt)
		var b1_arr := PackedInt32Array(); b1_arr.resize(cnt)
		var b2_arr := PackedInt32Array(); b2_arr.resize(cnt)
		var b3_arr := PackedInt32Array(); b3_arr.resize(cnt)
		var w0_arr := PackedFloat32Array(); w0_arr.resize(cnt)
		var w1_arr := PackedFloat32Array(); w1_arr.resize(cnt)
		var w2_arr := PackedFloat32Array(); w2_arr.resize(cnt)
		var w3_arr := PackedFloat32Array(); w3_arr.resize(cnt)
		for i in range(cnt):
			var vi: int = chosen_vi[i]
			var base: int = vi * inf_n
			var b0: int = int(bones[base])
			var w0: float = float(weights[base])
			var b1: int = int(bones[base + 1]) if inf_n > 1 else 0
			var w1: float = float(weights[base + 1]) if inf_n > 1 else 0.0
			var b2: int = int(bones[base + 2]) if inf_n > 2 else 0
			var w2: float = float(weights[base + 2]) if inf_n > 2 else 0.0
			var b3: int = int(bones[base + 3]) if inf_n > 3 else 0
			var w3: float = float(weights[base + 3]) if inf_n > 3 else 0.0
			if w0 > 0.0001: used_binds_set[b0] = true
			if w1 > 0.0001: used_binds_set[b1] = true
			if w2 > 0.0001: used_binds_set[b2] = true
			if w3 > 0.0001: used_binds_set[b3] = true
			p_arr[i] = verts[vi]
			b0_arr[i] = b0; w0_arr[i] = w0
			b1_arr[i] = b1; w1_arr[i] = w1
			b2_arr[i] = b2; w2_arr[i] = w2
			b3_arr[i] = b3; w3_arr[i] = w3
		_lod_pos[lv] = p_arr
		_lod_b0[lv] = b0_arr; _lod_w0[lv] = w0_arr
		_lod_b1[lv] = b1_arr; _lod_w1[lv] = w1_arr
		_lod_b2[lv] = b2_arr; _lod_w2[lv] = w2_arr
		_lod_b3[lv] = b3_arr; _lod_w3[lv] = w3_arr

	var bind_keys := used_binds_set.keys()
	bind_keys.sort()
	_support_bind_ids.resize(bind_keys.size())
	for i in range(bind_keys.size()):
		_support_bind_ids[i] = int(bind_keys[i])
	_bind_xform_cache.resize(bind_n)
	for i in range(bind_n):
		_bind_xform_cache[i] = Transform3D.IDENTITY
	_gcache_support_poses.resize(_support_bind_ids.size())
	for i in range(_support_bind_ids.size()):
		_gcache_support_poses[i] = Transform3D.IDENTITY
	_deformed_pw_cache.resize(max_support_cnt)


var _bind_xform_cache: Array[Transform3D] = []


func _ground_rig_to_floor(_pose_mode: String, extra_lift: float = 0.0) -> void:
	## Grounds the active LOD's real deformed (LBS-skinned) lower-body vertices cleanly onto
	## the visible pavement/medallion/curb surface via XZ spatial vertical rays.
	## Cache policy:
	##   - Strictly inside a proven uniform horizontal region with >= 25 mm XZ safety margin
	##     (_gcache_uniform_floor == true): tiny sub-millimeter tolerances are mathematically
	##     unable to cross any step/curb discontinuity.
	##   - Near ANY non-uniform cell, curb, medallion edge, mixed floor, or uncertain transform
	##     (_gcache_uniform_floor == false): NEVER reuse an approximate cache; require exact
	##     zero-delta equality on actor transform, lift, and all lower-body support bone poses.
	if not is_inside_tree() or not is_instance_valid(rig) or not is_instance_valid(skeleton):
		return
	var lv: int = clampi(selected_level, 0, 2)
	var p_arr: PackedVector3Array = _lod_pos[lv]
	var vert_n: int = p_arr.size()
	if vert_n == 0 or _skin_bind_skel_idx.is_empty():
		return

	var t_skin0 := Time.get_ticks_usec()
	var cur_gpos: Vector3 = global_position
	var cur_yaw: float = global_rotation.y
	var cur_basis: Basis = global_transform.basis
	var cur_floor_key: int = _get_floor_state_key()
	# Integrator guard: a floor can be repositioned between valid poses. Check
	# the live complete transform BEFORE any cache hit, not only after a miss.
	var floor_transform_valid: bool = is_instance_valid(_floor_node) and _floor_node is Node3D
	var cur_floor_transform: Transform3D = _floor_node.global_transform if floor_transform_valid else Transform3D.IDENTITY
	var floor_horizontal: bool = floor_transform_valid and cur_floor_transform.basis == Basis.IDENTITY
	var cb_n: int = _contact_bone_ids.size()
	var sb_n: int = _support_bind_ids.size()

	if _gcache_valid and floor_horizontal and _gcache_floor_transform == cur_floor_transform and cur_floor_key >= 0 and _gcache_floor_key == cur_floor_key and _gcache_lod == lv:
		if _gcache_uniform_floor:
			if absf(extra_lift - _gcache_extra_lift) < 0.0002 and absf(cur_gpos.y - _gcache_pos.y) < 0.0002 and cur_gpos.distance_squared_to(_gcache_pos) < 1e-6 and absf(cur_yaw - _gcache_yaw) < 0.004 and cur_basis.y.distance_squared_to(_gcache_basis.y) < 1e-6:
				var bones_unchanged := true
				for i in range(cb_n):
					var gp: Transform3D = skeleton.get_bone_global_pose(_contact_bone_ids[i])
					var co: Vector3 = _gcache_bone_origins[i]
					if absf(gp.origin.y - co.y) > 0.0006 or absf(gp.origin.x - co.x) > 0.005 or absf(gp.origin.z - co.z) > 0.005 or gp.basis.y.distance_squared_to(_gcache_bone_up[i]) > 0.000064:
						bones_unchanged = false
						break
				if bones_unchanged:
					ground_cache_hits += 1
					total_ground_skin_usec += Time.get_ticks_usec() - t_skin0
					return
		else:
			if extra_lift == _gcache_extra_lift and cur_gpos == _gcache_pos and cur_yaw == _gcache_yaw and cur_basis == _gcache_basis and _gcache_support_poses.size() == sb_n:
				var exact_bones := true
				for i in range(sb_n):
					var si: int = _skin_bind_skel_idx[_support_bind_ids[i]]
					if si >= 0 and skeleton.get_bone_global_pose(si) != _gcache_support_poses[i]:
						exact_bones = false
						break
				if exact_bones:
					ground_cache_hits += 1
					total_ground_skin_usec += Time.get_ticks_usec() - t_skin0
					return

	ground_cache_misses += 1
	# Compute unlifted skeleton world transform WITHOUT dirtying rig.position.y mid-frame
	var prev_rig_y: float = rig.position.y
	var skel_xf: Transform3D = skeleton.global_transform
	skel_xf.origin.y -= prev_rig_y

	# Update only the ~10 lower-body skinning transforms in preallocated array
	for bi: int in _support_bind_ids:
		var si: int = _skin_bind_skel_idx[bi]
		if si >= 0:
			_bind_xform_cache[bi] = skeleton.get_bone_global_pose(si) * _skin_bind_poses[bi]

	var b0_arr: PackedInt32Array = _lod_b0[lv]
	var b1_arr: PackedInt32Array = _lod_b1[lv]
	var b2_arr: PackedInt32Array = _lod_b2[lv]
	var b3_arr: PackedInt32Array = _lod_b3[lv]
	var w0_arr: PackedFloat32Array = _lod_w0[lv]
	var w1_arr: PackedFloat32Array = _lod_w1[lv]
	var w2_arr: PackedFloat32Array = _lod_w2[lv]
	var w3_arr: PackedFloat32Array = _lod_w3[lv]

	if _deformed_pw_cache.size() < vert_n:
		_deformed_pw_cache.resize(vert_n)

	var low_all := Vector3(0.0, INF, 0.0)
	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF
	for i in range(vert_n):
		var p: Vector3 = p_arr[i]
		var q: Vector3 = (_bind_xform_cache[b0_arr[i]] * p) * w0_arr[i]
		var w1: float = w1_arr[i]
		if w1 > 0.0001:
			q += (_bind_xform_cache[b1_arr[i]] * p) * w1
			var w2: float = w2_arr[i]
			if w2 > 0.0001:
				q += (_bind_xform_cache[b2_arr[i]] * p) * w2
				var w3: float = w3_arr[i]
				if w3 > 0.0001:
					q += (_bind_xform_cache[b3_arr[i]] * p) * w3
		var pw: Vector3 = skel_xf * q
		_deformed_pw_cache[i] = pw
		if pw.y < low_all.y:
			low_all = pw
		if pw.x < min_x: min_x = pw.x
		if pw.x > max_x: max_x = pw.x
		if pw.z < min_z: min_z = pw.z
		if pw.z > max_z: max_z = pw.z

	var t_ray0 := Time.get_ticks_usec()
	total_ground_skin_usec += t_ray0 - t_skin0
	if not is_finite(low_all.y):
		return

	# Exact O(1) uniform-footprint fast path when all 1x1 m cells under the actor share one proven flat height;
	# otherwise cast exact vertical rays beneath every near-floor support vertex (with exact max_y cell pruning
	# ONLY under the horizontal fixed-plaza precondition; non-identity transforms disable pruning completely).
	var max_req_lift: float
	var floor_under_min: float
	var shadow_vis_y: float = -999.0
	var has_floor_grid: bool = (_floor_node != null and is_instance_valid(_floor_node) and _floor_node.has_method("get_uniform_floor_y_for_aabb"))
	var plaza_horizontal: bool = has_floor_grid and floor_horizontal
	var aabb_min_x: float = minf(min_x, cur_gpos.x)
	var aabb_max_x: float = maxf(max_x, cur_gpos.x)
	var aabb_min_z: float = minf(min_z, cur_gpos.z)
	var aabb_max_z: float = maxf(max_z, cur_gpos.z)
	var uni_y: float = _floor_node.get_uniform_floor_y_for_aabb(aabb_min_x, aabb_max_x, aabb_min_z, aabb_max_z) if plaza_horizontal else -999.0
	var cache_uniform_safe: bool = false
	if uni_y > -500.0:
		max_req_lift = uni_y - low_all.y
		floor_under_min = uni_y
		shadow_vis_y = uni_y
		# Only allow sub-millimeter tolerant caching if a ±25 mm expanded footprint is ALSO proven uniform at uni_y
		var uni_pad_y: float = _floor_node.get_uniform_floor_y_for_aabb(aabb_min_x - 0.025, aabb_max_x + 0.025, aabb_min_z - 0.025, aabb_max_z + 0.025)
		cache_uniform_safe = (uni_pad_y > -500.0 and absf(uni_pad_y - uni_y) <= 1e-5)
	else:
		var vis_all: float = _sample_visible_floor_y(low_all)
		max_req_lift = vis_all - low_all.y
		floor_under_min = vis_all
		var near_floor_cap: float = (low_all.y + 0.055) if plaza_horizontal else INF
		for i in range(vert_n):
			var pw: Vector3 = _deformed_pw_cache[i]
			if pw.y > near_floor_cap:
				continue
			if plaza_horizontal and (_floor_node.get_cell_max_floor_y(pw) - pw.y) <= max_req_lift:
				continue
			var vis_i: float = _sample_visible_floor_y(pw)
			var req_i: float = vis_i - pw.y
			if req_i > max_req_lift:
				max_req_lift = req_i
				floor_under_min = vis_i

	var target_rig_y: float = clampf(max_req_lift + 0.001 + extra_lift, -0.78, 0.35)
	if absf(target_rig_y - prev_rig_y) > 0.0002:
		rig.position.y = target_rig_y
	_last_min_vertex_world_y = low_all.y + rig.position.y
	_last_visible_floor_y = floor_under_min

	if is_instance_valid(contact_shadow):
		var center_vis_y: float = shadow_vis_y if shadow_vis_y > -500.0 else _sample_visible_floor_y(cur_gpos)
		var shadow_y: float = center_vis_y - cur_gpos.y
		if absf(shadow_y - contact_shadow.position.y) > 0.0002:
			contact_shadow.position.y = shadow_y

	# Save grounding cache snapshot (tolerant only inside ±25 mm proven uniform flat region; exact zero-delta near edges; never cached on non-horizontal plaza)
	_gcache_valid = (cur_floor_key >= 0 and plaza_horizontal)
	_gcache_floor_key = cur_floor_key
	_gcache_floor_transform = cur_floor_transform
	_gcache_uniform_floor = cache_uniform_safe
	_gcache_lod = lv
	_gcache_pos = cur_gpos
	_gcache_yaw = cur_yaw
	_gcache_basis = cur_basis
	_gcache_extra_lift = extra_lift
	if cache_uniform_safe:
		for i in range(cb_n):
			var gp: Transform3D = skeleton.get_bone_global_pose(_contact_bone_ids[i])
			_gcache_bone_origins[i] = gp.origin
			_gcache_bone_up[i] = gp.basis.y
	else:
		if _gcache_support_poses.size() != sb_n:
			_gcache_support_poses.resize(sb_n)
		for i in range(sb_n):
			var si: int = _skin_bind_skel_idx[_support_bind_ids[i]]
			_gcache_support_poses[i] = skeleton.get_bone_global_pose(si) if si >= 0 else Transform3D.IDENTITY

	total_ground_ray_usec += Time.get_ticks_usec() - t_ray0


func reset_perf_counters() -> void:
	total_anim_usec = 0
	total_anim_clip_usec = 0
	total_ground_skin_usec = 0
	total_ground_ray_usec = 0
	anim_sample_count = 0
	ground_cache_hits = 0
	ground_cache_misses = 0


func get_perf_breakdown() -> Dictionary:
	var n := float(maxi(1, anim_sample_count))
	return {
		"samples": anim_sample_count,
		"total_usec": float(total_anim_usec) / n,
		"anim_clip_usec": float(total_anim_clip_usec) / n,
		"ground_skin_usec": float(total_ground_skin_usec) / n,
		"ground_ray_usec": float(total_ground_ray_usec) / n,
		"ground_cache_hits": ground_cache_hits,
		"ground_cache_misses": ground_cache_misses,
		"hull_verts_lod0": (_lod_pos[0] as PackedVector3Array).size(),
		"hull_verts_lod1": (_lod_pos[1] as PackedVector3Array).size(),
		"hull_verts_lod2": (_lod_pos[2] as PackedVector3Array).size(),
	}


func compute_exact_skinned_ground_audit() -> Dictionary:
	## Full-mesh verification: skins 100% of every vertex referenced by the active LOD's
	## index buffers and casts exact unaccelerated vertical rays beneath every near-floor deformed vertex.
	if not is_inside_tree() or not is_instance_valid(skeleton) or _skin_bind_skel_idx.is_empty():
		return {}
	var bind_n: int = _skin_bind_skel_idx.size()
	var bind_mats: Array[Transform3D] = []
	bind_mats.resize(bind_n)
	for bi in range(bind_n):
		var si: int = _skin_bind_skel_idx[bi]
		bind_mats[bi] = (skeleton.get_bone_global_pose(si) * _skin_bind_poses[bi]) if si >= 0 else Transform3D.IDENTITY

	var skel_xf: Transform3D = skeleton.global_transform
	var lv: int = clampi(selected_level, 0, 2)
	var center_floor_y: float = _sample_visible_floor_y_exact(global_position)
	var min_world_y: float = INF
	var min_world_pos: Vector3 = Vector3.ZERO
	var floor_under_min: float = center_floor_y
	var max_penetration: float = 0.0
	var min_clearance: float = INF
	var checked_verts: int = 0

	for m_idx in range(rig_meshes.size()):
		var m: ArrayMesh = mesh_levels[m_idx][lv]
		var arr: Array = m.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones = arr[Mesh.ARRAY_BONES]
		var weights = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if verts.is_empty() or bones == null or weights == null or idx.is_empty():
			continue
		var inf_n: int = bones.size() / verts.size()
		var seen: Dictionary = {}
		for k in idx:
			if seen.has(k):
				continue
			seen[k] = true
			checked_verts += 1
			var p: Vector3 = verts[k]
			var q := Vector3.ZERO
			var base: int = k * inf_n
			for j in range(inf_n):
				var w: float = float(weights[base + j])
				if w > 0.0001:
					q += (bind_mats[int(bones[base + j])] * p) * w
			var pw: Vector3 = skel_xf * q
			if pw.y < min_world_y:
				min_world_y = pw.y
				min_world_pos = pw
			if pw.y <= center_floor_y + 0.18:
				var fy: float = _sample_visible_floor_y_exact(pw)
				var pen: float = fy - pw.y
				if pen > max_penetration:
					max_penetration = pen
				var clr: float = pw.y - fy
				if clr < min_clearance:
					min_clearance = clr
					floor_under_min = fy

	return {
		"lod": lv,
		"pose_mode": last_pose_mode,
		"checked_vertices": checked_verts,
		"min_vertex_world_y": min_world_y,
		"min_vertex_world_pos": min_world_pos,
		"visible_floor_y": floor_under_min,
		"max_penetration_m": max_penetration,
		"min_clearance_m": min_clearance,
	}


func get_pose_metrics() -> Dictionary:
	## Returns live skeletal heights above visible floor, hip/knee/ankle flexion, and deformed-vertex clearance.
	if not is_instance_valid(skeleton) or not is_instance_valid(rig):
		return {}
	var sy: float = rig.scale.y
	var ry: float = rig.position.y
	var floor_rel: float = _last_visible_floor_y - global_position.y
	var head_idx: int = int(_bone_ids.get("head", -1))
	var pelv_idx: int = int(_bone_ids.get("pelvis", -1))
	var head_y: float = (skeleton.get_bone_global_pose(head_idx).origin.y * sy + ry - floor_rel) if head_idx >= 0 else 0.0
	var pelvis_y: float = (skeleton.get_bone_global_pose(pelv_idx).origin.y * sy + ry - floor_rel) if pelv_idx >= 0 else 0.0
	return {
		"pose_mode": last_pose_mode,
		"head_y": head_y,
		"pelvis_y": pelvis_y,
		"min_support_y": _last_min_vertex_world_y - _last_visible_floor_y,
		"min_vertex_world_y": _last_min_vertex_world_y,
		"visible_floor_y": _last_visible_floor_y,
		"hip_bend_l": float(_gesture_blend.get("wp_thigh_l", 0.0)),
		"hip_bend_r": float(_gesture_blend.get("wp_thigh_r", 0.0)),
		"knee_bend_l": float(_gesture_blend.get("wp_calf_l", 0.0)),
		"knee_bend_r": float(_gesture_blend.get("wp_calf_r", 0.0)),
		"ankle_bend_l": float(_gesture_blend.get("wp_foot_l", 0.0)),
		"ankle_bend_r": float(_gesture_blend.get("wp_foot_r", 0.0)),
		"avg_anim_usec": float(total_anim_usec) / float(maxi(1, anim_sample_count)),
	}


func reset_pose() -> void:
	_gesture_blend.clear()
	_current_clip = ""
	last_pose_mode = "idle"
	_gcache_valid = false
	if is_instance_valid(animation) and animation.has_animation("Idle"):
		animation.play("Idle")
		animation.advance(0.0)
	_ground_rig_to_floor("idle", 0.0)


func step_animation(dt: float, pose_mode: String, planar_speed: float, telegraph_active: bool = false) -> void:
	if not is_instance_valid(animation) or not is_instance_valid(skeleton):
		return
	var t0 := Time.get_ticks_usec()
	last_pose_mode = pose_mode
	_anim_time += dt
	if is_instance_valid(focus_prism):
		focus_prism.rotation.y += dt * (4.2 if telegraph_active else 1.9)

	# Choose fluid locomotion clip
	var desired_clip := "Idle"
	if pose_mode in ["chase", "retreat"]:
		if planar_speed > 2.0:
			desired_clip = "Jog_Fwd"
		elif planar_speed > 0.16:
			desired_clip = "Walk"
	if desired_clip != _current_clip:
		_current_clip = desired_clip
		animation.play(desired_clip, 0.16)

	var rate := 1.0
	if desired_clip == "Walk":
		rate = clampf(planar_speed / 1.65, 0.60, 1.35)
	elif desired_clip == "Jog_Fwd":
		rate = clampf(planar_speed / 2.85, 0.72, 1.30)
	animation.speed_scale = rate
	animation.advance(dt)

	# Canonical world-axis pitch targets (hips, knees, ankles, torso, head, arms)
	var hip_l := 0.0
	var hip_r := 0.0
	var knee_l := 0.0
	var knee_r := 0.0
	var ankle_l := 0.0
	var ankle_r := 0.0
	var head_p := 0.0
	var arm_l_p := 0.0
	var arm_r_p := 0.0
	var fore_l_p := 0.0
	var fore_r_p := 0.0
	var extra_lift := 0.0

	if pose_mode == "sabotage":
		_apply_bone_world_pitch("spine_02", -0.10, dt)
		_apply_bone_additive("head", Vector3(0.0, sin(_anim_time * 1.6) * 0.16, 0.0), dt)
		arm_l_p = 0.62 + sin(_anim_time * 3.4) * 0.10
		arm_r_p = 0.68 - sin(_anim_time * 3.4) * 0.10
		fore_l_p = 0.40
		fore_r_p = 0.40
	elif pose_mode == "alert":
		_apply_bone_world_pitch("spine_02", 0.06, dt)
		_apply_bone_additive("head", Vector3(0.0, sin(_anim_time * 5.2) * 0.24, 0.0), dt)
		arm_l_p = 0.35
		arm_r_p = 0.95
		fore_l_p = 0.25
		fore_r_p = 0.35
	elif pose_mode == "chase":
		if telegraph_active:
			# Pronounced high-contrast attack telegraph silhouette (readable in grayscale & muted)
			_apply_bone_world_pitch("spine_02", -0.14, dt)
			head_p = 0.08
			arm_l_p = 1.48
			arm_r_p = 1.56
			fore_l_p = 0.35
			fore_r_p = 0.35
		else:
			_apply_bone_world_pitch("spine_02", -0.10, dt)
			arm_l_p = 0.24
			arm_r_p = 0.32
			fore_l_p = 0.20
			fore_r_p = 0.25
	elif pose_mode == "retreat":
		_apply_bone_world_pitch("spine_02", 0.08, dt)
		_apply_bone_additive("head", Vector3(0.0, 0.14, 0.0), dt)
		arm_l_p = 0.80
		arm_r_p = 0.55
		fore_l_p = 0.45
		fore_r_p = 0.30
	elif pose_mode == "defeated":
		# Anatomical one-knee containment kneel: right foot flat (+1.28 -1.46 +0.18 = 0), left knee resting on floor, zero sinking
		hip_r = 1.28
		knee_r = -1.46
		ankle_r = 0.18
		hip_l = 0.04
		knee_l = -1.52
		ankle_l = 0.55
		_apply_bone_world_pitch("spine_02", -0.34, dt)
		head_p = -0.34
		arm_l_p = 0.40
		arm_r_p = 0.46
		fore_l_p = 0.42
		fore_r_p = 0.42
	elif pose_mode == "crouch":
		# Anatomical protective crouch for Elian: bent hips/knees, flat planted feet (+0.72 -1.30 +0.58 = 0), arms guarding forward
		hip_l = 0.72
		hip_r = 0.72
		knee_l = -1.30
		knee_r = -1.30
		ankle_l = 0.58
		ankle_r = 0.58
		_apply_bone_world_pitch("spine_02", -0.30, dt)
		head_p = -0.18
		arm_l_p = 0.92
		arm_r_p = 0.92
		fore_l_p = 0.95
		fore_r_p = 0.95
	elif pose_mode == "cheer":
		extra_lift = absf(sin(_anim_time * 5.0)) * 0.08
		_apply_bone_world_pitch("spine_02", 0.05, dt)
		_apply_bone_additive("head", Vector3(0.0, sin(_anim_time * 2.4) * 0.12, 0.0), dt)
		arm_l_p = 2.45
		arm_r_p = 2.45
		fore_l_p = 0.18
		fore_r_p = 0.18
	else:
		_apply_bone_world_pitch("spine_02", 0.0, dt)
		_apply_bone_additive("head", Vector3(0.0, sin(_anim_time * 1.4) * 0.10, 0.0), dt)

	_apply_bone_world_pitch("head", head_p, dt)
	_apply_bone_world_pitch("upperarm_l", arm_l_p, dt)
	_apply_bone_world_pitch("upperarm_r", arm_r_p, dt)
	_apply_bone_world_pitch("lowerarm_l", fore_l_p, dt)
	_apply_bone_world_pitch("lowerarm_r", fore_r_p, dt)

	_apply_bone_world_pitch("thigh_l", hip_l, dt)
	_apply_bone_world_pitch("thigh_r", hip_r, dt)
	_apply_bone_world_pitch("calf_l", knee_l, dt)
	_apply_bone_world_pitch("calf_r", knee_r, dt)
	_apply_bone_world_pitch("foot_l", ankle_l, dt)
	_apply_bone_world_pitch("foot_r", ankle_r, dt)

	var t_anim1 := Time.get_ticks_usec()
	total_anim_clip_usec += t_anim1 - t0

	_ground_rig_to_floor(pose_mode, extra_lift)

	last_anim_usec = Time.get_ticks_usec() - t0
	total_anim_usec += last_anim_usec
	anim_sample_count += 1
