extends Node3D
## Reusable, self-contained «Velo Gris» action encounter set in an Alba Relay Plaza.
## Zero edits to main.gd, saves, permissions, or existing institutions.
## Features:
##   - Alba civic stone palette (V50-V55 identity), 0 dynamic Light3D, 0 shadow casters.
##   - Two articulated Velo Gris villains (Kael & Vesper) with sabotage/alert/chase/retreat/defeated.
##   - Protected inhabitant Elian (Técnico de Alba) with reactive crouch/shielded/cheer animations.
##   - Three fictional energy powers (Pulso de energía, Escudo arcano, Esquiva) with pooled VFX.
##   - Clear mission flow: discovery -> alert -> combat -> victory / defeat (player_down | citizen_lost).

const VillainScript = preload("res://scripts/aurora_grey_veil_villain.gd")
const AudioScript = preload("res://scripts/aurora_grey_veil_audio.gd")
const GreyVeilRig = preload("res://scripts/aurora_grey_veil_rig.gd")
const PlazaArtScript = preload("res://scripts/aurora_grey_veil_plaza_art.gd")

# Alba / Lúmina palette (consistent with V50-V55)
const ALBA_STONE := Color("#969487")
const ALBA_SLAB := Color("#787c73")
const ALBA_DARK := Color("#354c4d")
const ALBA_METAL := Color("#5c7570")
const ALBA_COPPER := Color("#9d6f44")
const ALBA_TEAL := Color("#4f8084")
const PULSE_CYAN := Color("#29dff0")
const SHIELD_TEAL := Color("#3cdac8")

# Layout coordinates (local space of encounter root)
const ARENA_BOUNDS := Rect2(Vector2(-10.4, -11.4), Vector2(20.8, 23.6))
const PLAYER_SPAWN := Vector3(0.0, 0.08, 10.6)
const RELAY_POS := Vector3(0.0, 0.0, -1.6)
const CITIZEN_POS := Vector3(0.0, 0.0, 1.5)
const KAEL_SPAWN := Vector3(-2.35, 0.06, -3.2)
const VESPER_SPAWN := Vector3(2.35, 0.06, -3.2)
const COVER_PILLARS: Array[Vector3] = [
	Vector3(-5.2, 0.0, -3.5),
	Vector3(5.2, 0.0, -3.5),
	Vector3(-5.4, 0.0, 3.2),
	Vector3(5.4, 0.0, 3.2),
]

const INVITE_ENTER_RANGE: float = 9.0
const INVITE_EXIT_RANGE: float = 10.0
const DISENGAGE_RANGE: float = 10.8
const DISCOVERY_RANGE: float = INVITE_ENTER_RANGE
const ALERT_DURATION: float = 0.95

# Player combat & power tuning
const PLAYER_MAX_HP: float = 100.0
const PLAYER_MAX_ENERGY: float = 100.0
const ENERGY_REGEN_PER_SEC: float = 14.5
const CITIZEN_MAX_HP: float = 100.0

const PULSE_COST: float = 22.0
const PULSE_COOLDOWN: float = 0.85
const PULSE_SPEED: float = 13.5
const PULSE_RANGE: float = 13.8
const PULSE_DAMAGE: float = 28.0

const SHIELD_COST: float = 28.0
const SHIELD_COOLDOWN: float = 4.5
const SHIELD_DURATION: float = 2.4
const SHIELD_RADIUS: float = 2.25
const SHIELD_BLOCK_REFUND: float = 8.0

const DASH_COST: float = 18.0
const DASH_COOLDOWN: float = 2.1
const DASH_DURATION: float = 0.24
const DASH_EVADE_WINDOW: float = 0.34
const DASH_SPEED: float = 9.8

const PROJECTILE_POOL_SIZE: int = 10
const RING_POOL_SIZE: int = 6

signal phase_changed(new_phase: String)
signal mission_finished(outcome: String, reason: String)
signal encounter_cancelled(reason: String)

var phase: String = "discovery" # discovery | alert | combat | victory | defeat
var _last_relay_visual_phase: String = ""
var outcome: String = "" # "" | victory | defeat | cancelled
var defeat_reason: String = "" # "" | player_down | citizen_lost
var incident_discovered: bool = false
var invitation_available: bool = false
var invitation_dismissed: bool = false
var alert_timer: float = 0.0

var simulation_paused: bool = false
var _window_unfocused: bool = false
var _app_paused: bool = false
var _tree_paused: bool = false
var _manual_paused: bool = false

var player_hp: float = PLAYER_MAX_HP
var player_energy: float = PLAYER_MAX_ENERGY
var citizen_hp: float = CITIZEN_MAX_HP

var pulse_cd: float = 0.0
var shield_cd: float = 0.0
var shield_timer: float = 0.0
var dash_cd: float = 0.0
var dash_timer: float = 0.0
var evade_timer: float = 0.0
var dash_velocity: Vector3 = Vector3.ZERO

var pulses_fired: int = 0
var hits_landed: int = 0
var blocks_count: int = 0
var evades_count: int = 0
var dashes_used: int = 0
var shields_used: int = 0
var cancelled_count: int = 0
var obstacle_blocks_count: int = 0

var status_message: String = "Explora libremente. Acércate al Relé de Alba si deseas intervenir."
var triangle_count: int = 0
var surface_count: int = 0
var active_vfx_count: int = 0

var audio: Node3D
var plaza_art: Node3D
var kael: CharacterBody3D
var vesper: CharacterBody3D
var villains: Array[CharacterBody3D] = []

var relay_ring_mat: StandardMaterial3D
var relay_core_mat: StandardMaterial3D
var relay_ring: MeshInstance3D
var relay_ring_inner: MeshInstance3D

var citizen_root: Node3D
var citizen_visual: Node3D
var citizen_rig: Node3D
var citizen_aura: MeshInstance3D
var citizen_badge: Label3D
var citizen_under_fire_timer: float = 0.0

var shield_dome: MeshInstance3D
var player_ref: CharacterBody3D
var encounter_time: float = 0.0

var _projectiles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _built: bool = false
var _static_body: StaticBody3D


func _ready() -> void:
	name = "AuroraGreyVeilEncounter"
	if not _built:
		build()


func build() -> void:
	if _built:
		return
	_built = true
	triangle_count = 0
	surface_count = 0

	_build_audio()
	_build_plaza()
	_build_relay()
	_build_citizen()
	_build_villains()
	_build_shield_dome()
	_build_vfx_pools()

	# Sum exact triangles including batched PBR plaza & rigged LOD characters
	if is_instance_valid(plaza_art):
		triangle_count += plaza_art.get_active_triangles()
		surface_count += plaza_art.surface_count
	if is_instance_valid(citizen_rig):
		triangle_count += int(citizen_rig.selected_triangles)
		surface_count += int(citizen_rig.surface_count)
	for v: CharacterBody3D in villains:
		triangle_count += v.model_triangles
		surface_count += v.surface_count

	reset_encounter()


# Explicit full-scene geometry budget caps for Android Compatibility (V65 full audit)
const MAX_PLAZA_LOD0_TRIS: int = 3000
const MAX_ENC_LOD0_ACTIVE_TRIS: int = 21500
const MAX_ENC_LOD0_MAX_TRIS: int = 22500
const MAX_ENC_LOD2_ACTIVE_TRIS: int = 7000
const MAX_SCENE_LOD0_ACTIVE_TRIS: int = 32500 # encounter active + 10,698-tri player + active combat VFX
const MAX_SCENE_LOD0_MAX_TRIS: int = 33500    # theoretical max: player + ALL pooled orbs/rings/dome/aura/halos ON
const MAX_SCENE_LOD2_ACTIVE_TRIS: int = 18000 # far LOD encounter + player
const MAX_SCENE_LOD0_MAX_VERTS: int = 40000   # includes player + all VFX/halos (body LODs share vertex buffer)
const MAX_SCENE_ACTIVE_SURFACES: int = 72
const MAX_SCENE_MAX_SURFACES: int = 88


func _count_subtree_meshes(root_node: Node) -> Dictionary:
	var active_tris := 0
	var active_verts := 0
	var active_surfs := 0
	var max_tris := 0
	var max_verts := 0
	var max_surfs := 0
	if not is_instance_valid(root_node):
		return {
			"active_tris": 0, "active_verts": 0, "active_surfs": 0,
			"max_tris": 0, "max_verts": 0, "max_surfs": 0,
		}
	var nodes := root_node.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in nodes:
		if mi.mesh == null:
			continue
		var t := _mesh_tris(mi.mesh)
		var v := 0
		var s := mi.mesh.get_surface_count()
		for si in range(s):
			v += (mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		max_tris += t
		max_verts += v
		max_surfs += s
		if mi.is_visible_in_tree():
			active_tris += t
			active_verts += v
			active_surfs += s
	return {
		"active_tris": active_tris, "active_verts": active_verts, "active_surfs": active_surfs,
		"max_tris": max_tris, "max_verts": max_verts, "max_surfs": max_surfs,
	}


func _count_vfx_and_halos() -> Dictionary:
	var vfx_act_t := 0; var vfx_max_t := 0; var vfx_act_s := 0; var vfx_max_s := 0
	var halo_act_t := 0; var halo_max_t := 0; var halo_act_s := 0; var halo_max_s := 0
	var vfx_nodes: Array[MeshInstance3D] = []
	if is_instance_valid(shield_dome): vfx_nodes.append(shield_dome)
	if is_instance_valid(citizen_aura): vfx_nodes.append(citizen_aura)
	for p: Dictionary in _projectiles:
		if is_instance_valid(p.node): vfx_nodes.append(p.node)
	for r: Dictionary in _rings:
		if is_instance_valid(r.node): vfx_nodes.append(r.node)
	for mi: MeshInstance3D in vfx_nodes:
		var t := _mesh_tris(mi.mesh)
		var s := mi.mesh.get_surface_count()
		vfx_max_t += t; vfx_max_s += s
		if mi.is_visible_in_tree():
			vfx_act_t += t; vfx_act_s += s
	for v: CharacterBody3D in villains:
		if not is_instance_valid(v):
			continue
		for mi: MeshInstance3D in [v.telegraph_ring, v.containment_ring]:
			if not is_instance_valid(mi):
				continue
			var t := _mesh_tris(mi.mesh)
			var s := mi.mesh.get_surface_count()
			halo_max_t += t; halo_max_s += s
			if mi.is_visible_in_tree():
				halo_act_t += t; halo_act_s += s
	return {
		"vfx_active_tris": vfx_act_t, "vfx_max_tris": vfx_max_t,
		"vfx_active_surfs": vfx_act_s, "vfx_max_surfs": vfx_max_s,
		"halos_active_tris": halo_act_t, "halos_max_tris": halo_max_t,
		"halos_active_surfs": halo_act_s, "halos_max_surfs": halo_max_s,
	}


func get_art_budget_report(player_node: Node3D = null) -> Dictionary:
	var plaza_lods: Array[int] = plaza_art.get_lod_triangles() if is_instance_valid(plaza_art) else [0, 0]
	var plaza_verts: Array[int] = plaza_art.get_lod_vertices() if is_instance_valid(plaza_art) else [0, 0]
	var kael_lods: Array[int] = kael.lod_triangle_counts if is_instance_valid(kael) else [0, 0, 0]
	var vesper_lods: Array[int] = vesper.lod_triangle_counts if is_instance_valid(vesper) else [0, 0, 0]
	var elian_lods: Array[int] = citizen_rig.lod_triangle_counts if is_instance_valid(citizen_rig) else [0, 0, 0]
	var kael_verts: Array[int] = kael.lod_vertex_counts if is_instance_valid(kael) else [0, 0, 0]
	var vesper_verts: Array[int] = vesper.lod_vertex_counts if is_instance_valid(vesper) else [0, 0, 0]
	var elian_verts: Array[int] = citizen_rig.lod_vertex_counts if is_instance_valid(citizen_rig) else [0, 0, 0]
	var anim_usec_kael: float = float(kael.get_pose_metrics().get("avg_anim_usec", 0.0)) if is_instance_valid(kael) else 0.0
	var anim_usec_vesper: float = float(vesper.get_pose_metrics().get("avg_anim_usec", 0.0)) if is_instance_valid(vesper) else 0.0
	var anim_usec_elian: float = float(citizen_rig.get_pose_metrics().get("avg_anim_usec", 0.0)) if is_instance_valid(citizen_rig) else 0.0

	var p_node: Node3D = player_node if is_instance_valid(player_node) else player_ref
	var enc_counts: Dictionary = _count_subtree_meshes(self)
	var player_counts: Dictionary = _count_subtree_meshes(p_node)
	var fx_counts: Dictionary = _count_vfx_and_halos()

	return {
		"plaza_lod0_tris": plaza_lods[0],
		"plaza_lod1_tris": plaza_lods[1],
		"plaza_lod0_verts": plaza_verts[0],
		"plaza_lod1_verts": plaza_verts[1],
		"plaza_shared_materials": plaza_art.materials.size() if is_instance_valid(plaza_art) else 0,
		"rig_shared_materials": GreyVeilRig.get_shared_material_count(),
		"kael_lods": kael_lods,
		"vesper_lods": vesper_lods,
		"elian_lods": elian_lods,
		"kael_verts": kael_verts,
		"vesper_verts": vesper_verts,
		"elian_verts": elian_verts,
		"player_active_tris": int(player_counts.active_tris),
		"player_active_verts": int(player_counts.active_verts),
		"player_active_surfs": int(player_counts.active_surfs),
		"vfx_active_tris": int(fx_counts.vfx_active_tris),
		"vfx_max_tris": int(fx_counts.vfx_max_tris),
		"halos_active_tris": int(fx_counts.halos_active_tris),
		"halos_max_tris": int(fx_counts.halos_max_tris),
		"enc_active_tris": int(enc_counts.active_tris),
		"enc_active_verts": int(enc_counts.active_verts),
		"enc_active_surfs": int(enc_counts.active_surfs),
		"enc_max_tris": int(enc_counts.max_tris),
		"enc_max_verts": int(enc_counts.max_verts),
		"enc_max_surfs": int(enc_counts.max_surfs),
		"scene_active_tris": int(enc_counts.active_tris) + int(player_counts.active_tris),
		"scene_active_verts": int(enc_counts.active_verts) + int(player_counts.active_verts),
		"scene_active_surfs": int(enc_counts.active_surfs) + int(player_counts.active_surfs),
		"scene_max_tris": int(enc_counts.max_tris) + int(player_counts.max_tris),
		"scene_max_verts": int(enc_counts.max_verts) + int(player_counts.max_verts),
		"scene_max_surfs": int(enc_counts.max_surfs) + int(player_counts.max_surfs),
		"total_lod0_tris": plaza_lods[0] + kael_lods[0] + vesper_lods[0] + elian_lods[0],
		"total_lod1_tris": plaza_lods[0] + kael_lods[1] + vesper_lods[1] + elian_lods[1],
		"total_lod2_tris": plaza_lods[1] + kael_lods[2] + vesper_lods[2] + elian_lods[2],
		"total_lod0_verts": plaza_verts[0] + kael_verts[0] + vesper_verts[0] + elian_verts[0],
		"total_lod2_verts": plaza_verts[1] + kael_verts[2] + vesper_verts[2] + elian_verts[2],
		"body_lod_note": "index_only_shared_vertex_buffer",
		"surfaces": int(enc_counts.max_surfs),
		"avg_anim_usec_kael": anim_usec_kael,
		"avg_anim_usec_vesper": anim_usec_vesper,
		"avg_anim_usec_elian": anim_usec_elian,
		"avg_anim_usec_total": anim_usec_kael + anim_usec_vesper + anim_usec_elian,
		"cap_plaza_lod0_tris": MAX_PLAZA_LOD0_TRIS,
		"cap_enc_lod0_active_tris": MAX_ENC_LOD0_ACTIVE_TRIS,
		"cap_enc_lod0_max_tris": MAX_ENC_LOD0_MAX_TRIS,
		"cap_enc_lod2_active_tris": MAX_ENC_LOD2_ACTIVE_TRIS,
		"cap_scene_lod0_active_tris": MAX_SCENE_LOD0_ACTIVE_TRIS,
		"cap_scene_lod0_max_tris": MAX_SCENE_LOD0_MAX_TRIS,
		"cap_scene_lod2_active_tris": MAX_SCENE_LOD2_ACTIVE_TRIS,
		"cap_scene_lod0_max_verts": MAX_SCENE_LOD0_MAX_VERTS,
		"cap_scene_active_surfaces": MAX_SCENE_ACTIVE_SURFACES,
		"cap_scene_max_surfaces": MAX_SCENE_MAX_SURFACES,
	}


func update_art_lod(cam_pos: Vector3) -> void:
	if is_instance_valid(plaza_art):
		plaza_art.update_lod_for_camera(cam_pos, to_global(RELAY_POS))
	if is_instance_valid(citizen_rig):
		citizen_rig.update_lod_for_camera(cam_pos)
	for v: CharacterBody3D in villains:
		if is_instance_valid(v):
			v.update_lod_for_camera(cam_pos)


func _make_mat(col: Color, rough: float = 0.78, metal: float = 0.08, emissive: float = 0.0, alpha: float = 1.0, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	elif emissive > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emissive
	return m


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


func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, count_budget: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if count_budget:
		triangle_count += _mesh_tris(mesh)
		surface_count += mesh.get_surface_count()
	return mi


func _add_box_collider(sz: Vector3, pos: Vector3, col_name: String) -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	_static_body.add_child(cs)


func _build_audio() -> void:
	audio = AudioScript.new()
	add_child(audio)
	audio.setup()


func _build_plaza() -> void:
	_static_body = StaticBody3D.new()
	_static_body.name = "PlazaCollisions"
	_static_body.collision_layer = 1
	_static_body.collision_mask = 6
	add_child(_static_body)

	# Keep exact physical colliders identical (floor, 2.4 m perimeter walls, 4 cover pillars, north arch)
	_add_box_collider(Vector3(24.0, 0.40, 26.0), Vector3(0.0, -0.20, 0.4), "FloorCol")
	var wall_specs := [
		["WallNorth", Vector3(24.0, 2.4, 0.70), Vector3(0.0, 1.2, -12.25)],
		["WallSouth", Vector3(24.0, 2.4, 0.70), Vector3(0.0, 1.2, 13.05)],
		["WallWest", Vector3(0.70, 2.4, 26.0), Vector3(-11.45, 1.2, 0.4)],
		["WallEast", Vector3(0.70, 2.4, 26.0), Vector3(11.45, 1.2, 0.4)],
	]
	for ws: Array in wall_specs:
		_add_box_collider(ws[1], ws[2], str(ws[0]) + "Col")

	for i in range(COVER_PILLARS.size()):
		var cp: Vector3 = COVER_PILLARS[i]
		_add_box_collider(Vector3(1.45, 2.35, 1.45), cp + Vector3(0.0, 1.175, 0.0), "PillarCol%d" % i)

	for side: float in [-1.0, 1.0]:
		var sfx := "L" if side < 0.0 else "R"
		_add_box_collider(Vector3(0.95, 4.6, 0.95), Vector3(side * 4.2, 2.3, -10.8), "NorthArchCol" + sfx + "Col")

	# Batched PBR architectural presentation with shared CC0 textures & distance LOD
	plaza_art = PlazaArtScript.new()
	add_child(plaza_art)
	plaza_art.build_plaza(COVER_PILLARS, RELAY_POS, CITIZEN_POS)


func _build_relay() -> void:
	if is_instance_valid(plaza_art):
		relay_core_mat = plaza_art.relay_core_mat
		relay_ring_mat = plaza_art.relay_ring_mat
		relay_ring = plaza_art.relay_ring_outer
		relay_ring_inner = plaza_art.relay_ring_inner
	_add_box_collider(Vector3(1.5, 2.8, 1.5), RELAY_POS + Vector3(0.0, 1.4, 0.0), "RelayCol")


func _build_citizen() -> void:
	citizen_root = Node3D.new()
	citizen_root.name = "CitizenElian"
	citizen_root.position = CITIZEN_POS
	add_child(citizen_root)

	# Keep exact solid colliders for DiagnosticPedestal & Elian
	_add_box_collider(Vector3(0.58, 1.25, 0.46), CITIZEN_POS + Vector3(-1.35, 0.625, 0.0), "DiagnosticPedestalCol")
	_add_box_collider(Vector3(0.56, 1.75, 0.56), CITIZEN_POS + Vector3(0.0, 0.875, 0.0), "ElianCol")

	citizen_visual = Node3D.new()
	citizen_visual.name = "ElianVisual"
	citizen_visual.rotation.y = PI # face south toward approaching player
	citizen_root.add_child(citizen_visual)

	citizen_rig = GreyVeilRig.new()
	citizen_visual.add_child(citizen_rig)
	citizen_rig.setup("elian", PULSE_CYAN)
	if is_instance_valid(plaza_art):
		citizen_rig.set_floor_sampler(Callable(plaza_art, "raycast_visible_floor_y"))

	var aura_m := CylinderMesh.new()
	aura_m.top_radius = 0.65
	aura_m.bottom_radius = 0.65
	aura_m.height = 0.04
	aura_m.radial_segments = 10
	aura_m.rings = 1
	var citizen_vis_floor: float = (plaza_art.raycast_visible_floor_y(to_global(CITIZEN_POS)) - global_position.y) if is_instance_valid(plaza_art) else 0.0
	citizen_aura = _add_mesh(citizen_root, "ElianShieldAura", aura_m, _make_mat(SHIELD_TEAL, 0.3, 0.0, 0.0, 0.48, true), Vector3(0.0, citizen_vis_floor + 0.025, 0.0))
	citizen_aura.visible = false

	citizen_badge = Label3D.new()
	citizen_badge.name = "ElianBadge"
	citizen_badge.position = Vector3(0.0, 2.02, 0.0)
	citizen_badge.pixel_size = 0.0034
	citizen_badge.font_size = 26
	citizen_badge.outline_size = 5
	citizen_badge.outline_modulate = Color("#102026")
	citizen_badge.modulate = Color("#f2e3b6")
	citizen_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	citizen_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	citizen_root.add_child(citizen_badge)


func _build_villains() -> void:
	kael = VillainScript.new()
	kael.setup("kael")
	add_child(kael)

	vesper = VillainScript.new()
	vesper.setup("vesper")
	add_child(vesper)

	villains = [kael, vesper]
	if is_instance_valid(plaza_art):
		var floor_cb := Callable(plaza_art, "raycast_visible_floor_y")
		kael.set_floor_sampler(floor_cb)
		vesper.set_floor_sampler(floor_cb)


func _build_shield_dome() -> void:
	var sm := SphereMesh.new()
	sm.radius = SHIELD_RADIUS
	sm.height = SHIELD_RADIUS * 1.5
	sm.radial_segments = 10
	sm.rings = 5
	var mat := _make_mat(SHIELD_TEAL, 0.25, 0.0, 0.0, 0.17, true)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_dome = _add_mesh(self, "ArcaneShieldDome", sm, mat, Vector3(0.0, 1.0, 0.0))
	shield_dome.visible = false


func _build_vfx_pools() -> void:
	var p_mesh := SphereMesh.new()
	p_mesh.radius = 0.22
	p_mesh.height = 0.44
	p_mesh.radial_segments = 6
	p_mesh.rings = 3
	for i in range(PROJECTILE_POOL_SIZE):
		var p_mat := _make_mat(PULSE_CYAN, 0.15, 0.0, 0.0, 0.95, true)
		var mi := _add_mesh(self, "PooledOrb%d" % i, p_mesh, p_mat, Vector3.ZERO)
		mi.visible = false
		_projectiles.append({
			"node": mi,
			"mat": p_mat,
			"active": false,
			"friendly": true,
			"vel": Vector3.ZERO,
			"life": 0.0,
			"damage": 0.0,
			"target": "player",
		})

	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.55
	r_mesh.bottom_radius = 0.55
	r_mesh.height = 0.05
	r_mesh.radial_segments = 10
	r_mesh.rings = 1
	for i in range(RING_POOL_SIZE):
		var r_mat := _make_mat(PULSE_CYAN, 0.2, 0.0, 0.0, 0.72, true)
		var mi := _add_mesh(self, "PooledRing%d" % i, r_mesh, r_mat, Vector3.ZERO)
		mi.visible = false
		_rings.append({
			"node": mi,
			"mat": r_mat,
			"active": false,
			"timer": 0.0,
			"duration": 0.3,
			"max_scale": 2.4,
			"base_color": PULSE_CYAN,
		})


func _spawn_projectile(origin: Vector3, dir: Vector3, speed: float, damage: float, friendly: bool, col: Color, target_kind: String = "player") -> bool:
	for p: Dictionary in _projectiles:
		if not bool(p.active):
			p.active = true
			p.friendly = friendly
			p.vel = dir.normalized() * speed
			p.life = PULSE_RANGE / maxf(speed, 1.0) if friendly else 2.6
			p.damage = damage
			p.target = target_kind
			var mi: MeshInstance3D = p.node
			mi.global_position = origin
			mi.scale = Vector3(1.15, 0.78, 1.55) if friendly else Vector3.ONE
			if dir.length_squared() > 0.001:
				mi.rotation.y = atan2(-dir.x, -dir.z)
			mi.visible = true
			var m: StandardMaterial3D = p.mat
			m.albedo_color = Color(col.r, col.g, col.b, 0.96)
			return true
	return false


func _spawn_ring(pos: Vector3, col: Color, max_scale: float = 2.4, duration: float = 0.32) -> void:
	for r: Dictionary in _rings:
		if not bool(r.active):
			r.active = true
			r.timer = 0.0
			r.duration = maxf(0.1, duration)
			r.max_scale = max_scale
			r.base_color = col
			var mi: MeshInstance3D = r.node
			mi.global_position = Vector3(pos.x, global_position.y + 0.08, pos.z)
			mi.scale = Vector3(0.35, 1.0, 0.35)
			mi.visible = true
			var m: StandardMaterial3D = r.mat
			m.albedo_color = Color(col.r, col.g, col.b, 0.75)
			return


func _clear_pools() -> void:
	for p: Dictionary in _projectiles:
		p.active = false
		(p.node as MeshInstance3D).visible = false
	for r: Dictionary in _rings:
		r.active = false
		(r.node as MeshInstance3D).visible = false
	active_vfx_count = 0


func _nearest_cover_away_from(actor_pos: Vector3, threat_pos: Vector3) -> Vector3:
	var best := COVER_PILLARS[0]
	var best_score := -INF
	for cp: Vector3 in COVER_PILLARS:
		var world_cp: Vector3 = to_global(cp)
		var d_threat: float = world_cp.distance_to(threat_pos)
		var d_actor: float = world_cp.distance_to(actor_pos)
		var score: float = d_threat - d_actor * 0.45
		if score > best_score:
			best_score = score
			best = world_cp
	return best + Vector3(0.0, 0.0, -1.0 if best.z < threat_pos.z else 1.0)


func _world_bounds() -> Rect2:
	return Rect2(Vector2(global_position.x + ARENA_BOUNDS.position.x, global_position.z + ARENA_BOUNDS.position.y), ARENA_BOUNDS.size)


func _set_phase(new_phase: String) -> void:
	phase = new_phase
	_update_relay_visuals()
	_update_citizen_badge()
	phase_changed.emit(phase)


func _sync_pause_state() -> bool:
	var tree_p: bool = _tree_paused or (is_inside_tree() and get_tree() != null and get_tree().paused)
	simulation_paused = _window_unfocused or _app_paused or tree_p or _manual_paused
	if simulation_paused:
		for v: CharacterBody3D in villains:
			if is_instance_valid(v):
				v.velocity = Vector3.ZERO
		if is_instance_valid(audio):
			audio.stop_all()
	return simulation_paused


func is_simulation_paused() -> bool:
	return _sync_pause_state()


func set_simulation_paused(p: bool) -> void:
	_manual_paused = p
	_sync_pause_state()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_window_unfocused = true
		_sync_pause_state()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_app_paused = true
		_sync_pause_state()
	elif what == NOTIFICATION_PAUSED:
		_tree_paused = true
		_sync_pause_state()
	elif what == NOTIFICATION_EXIT_TREE:
		if is_instance_valid(audio):
			audio.stop_all()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_window_unfocused = false
		_sync_pause_state()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = false
		_sync_pause_state()
	elif what == NOTIFICATION_UNPAUSED:
		_tree_paused = false
		_sync_pause_state()


func _segment_intersects_box_xz(a: Vector2, b: Vector2, center: Vector2, half: Vector2) -> bool:
	var mn := center - half
	var mx := center + half
	var d := b - a
	var tmin: float = 0.0
	var tmax: float = 1.0
	for axis in range(2):
		var p0: float = a.x if axis == 0 else a.y
		var dp: float = d.x if axis == 0 else d.y
		var lo: float = mn.x if axis == 0 else mn.y
		var hi: float = mx.x if axis == 0 else mx.y
		if absf(dp) < 1e-6:
			if p0 < lo or p0 > hi:
				return false
		else:
			var inv: float = 1.0 / dp
			var t1: float = (lo - p0) * inv
			var t2: float = (hi - p0) * inv
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return false
	return true


func _segment_hits_obstacle(world_a: Vector3, world_b: Vector3) -> bool:
	var la := to_local(world_a)
	var lb := to_local(world_b)
	var a2 := Vector2(la.x, la.z)
	var b2 := Vector2(lb.x, lb.z)
	for cp: Vector3 in COVER_PILLARS:
		if _segment_intersects_box_xz(a2, b2, Vector2(cp.x, cp.z), Vector2(0.76, 0.76)):
			return true
	if _segment_intersects_box_xz(a2, b2, Vector2(RELAY_POS.x, RELAY_POS.z), Vector2(0.78, 0.78)):
		return true
	for side: float in [-1.0, 1.0]:
		if _segment_intersects_box_xz(a2, b2, Vector2(side * 4.2, -10.8), Vector2(0.50, 0.50)):
			return true
	return false


func reset_encounter_state() -> void:
	## Resets ONLY encounter-local actors, timers, VFX, and combat meters.
	## Never teleports or overrides the position/velocity of an external main avatar.
	outcome = ""
	defeat_reason = ""
	incident_discovered = false
	invitation_available = false
	invitation_dismissed = false
	alert_timer = 0.0
	player_hp = PLAYER_MAX_HP
	player_energy = PLAYER_MAX_ENERGY
	citizen_hp = CITIZEN_MAX_HP
	pulse_cd = 0.0
	shield_cd = 0.0
	shield_timer = 0.0
	dash_cd = 0.0
	dash_timer = 0.0
	evade_timer = 0.0
	dash_velocity = Vector3.ZERO
	pulses_fired = 0
	hits_landed = 0
	blocks_count = 0
	evades_count = 0
	dashes_used = 0
	shields_used = 0
	obstacle_blocks_count = 0
	citizen_under_fire_timer = 0.0
	status_message = "Explora libremente. Acércate al Relé de Alba si deseas intervenir."
	_clear_pools()
	if is_instance_valid(audio):
		audio.stop_all()
	if is_instance_valid(shield_dome):
		shield_dome.visible = false
	if is_instance_valid(kael):
		kael.reset_villain(to_global(KAEL_SPAWN), PI)
	if is_instance_valid(vesper):
		vesper.reset_villain(to_global(VESPER_SPAWN), PI)
	if is_instance_valid(citizen_visual):
		citizen_visual.position = Vector3.ZERO
		citizen_visual.rotation = Vector3(0.0, PI, 0.0)
	if is_instance_valid(citizen_rig):
		citizen_rig.reset_pose()
	_last_relay_visual_phase = ""
	_set_phase("discovery")


func reset_encounter() -> void:
	## Backward-compatible alias; strictly leaves player_ref position untouched.
	reset_encounter_state()


func _begin_voluntary_alert() -> void:
	incident_discovered = true
	invitation_available = false
	invitation_dismissed = false
	outcome = ""
	defeat_reason = ""
	alert_timer = ALERT_DURATION
	status_message = "¡Velo Gris sabotea el relé! Protege a Elian y neutralízalos."
	for v: CharacterBody3D in villains:
		v.trigger_alert(ALERT_DURATION)
	if is_instance_valid(audio):
		audio.play_cue("alert", to_global(RELAY_POS))
	_set_phase("alert")


func accept_invitation() -> bool:
	## Voluntary player confirmation from the in-world invitation prompt.
	if is_simulation_paused():
		return false
	if phase != "discovery" or not invitation_available:
		return false
	_begin_voluntary_alert()
	return true


func activate_external(player_body: CharacterBody3D = null) -> bool:
	## Clean entry point for external host integration (e.g. Aurora main.gd).
	## Starts the voluntary encounter without moving or teleporting player_body.
	if is_simulation_paused():
		return false
	if is_instance_valid(player_body):
		player_ref = player_body
	reset_encounter_state()
	_begin_voluntary_alert()
	return true


func cancel_encounter(reason: String = "player_cancelled") -> bool:
	## Cancels the invitation or exits an active/finished encounter cleanly back
	## to free play without teleporting player_ref and without triggering defeat.
	if is_simulation_paused():
		return false
	if phase == "discovery" and not invitation_available:
		return false
	cancelled_count += 1
	reset_encounter_state()
	outcome = "cancelled"
	invitation_dismissed = true
	if reason == "player_left":
		status_message = "Te alejaste del encuentro. Vuelves al juego libre."
	elif reason == "invitation_declined":
		status_message = "Encuentro pospuesto. Puedes seguir explorando libremente."
	else:
		status_message = "Encuentro cancelado. Vuelves al juego libre."
	_update_relay_visuals()
	_update_citizen_badge()
	encounter_cancelled.emit(reason)
	phase_changed.emit(phase)
	return true


func return_to_free_play() -> bool:
	## Returns to free play after victory/defeat or mid-encounter without teleporting avatar.
	return cancel_encounter("returned_free_play")


func discover_incident() -> void:
	## Marks anomaly discovered and opens the voluntary invitation without forcing combat.
	if phase != "discovery":
		return
	incident_discovered = true
	if not invitation_dismissed:
		invitation_available = true
		status_message = "Anomalía de Velo Gris en el relé. ¿Deseas intervenir?"


func cast_energy_pulse(aim_forward: Vector3) -> bool:
	if is_simulation_paused() or not (phase in ["alert", "combat"]) or not is_instance_valid(player_ref):
		return false
	if pulse_cd > 0.0 or player_energy < PULSE_COST:
		return false
	player_energy = maxf(0.0, player_energy - PULSE_COST)
	pulse_cd = PULSE_COOLDOWN
	pulses_fired += 1

	var origin: Vector3 = player_ref.global_position + Vector3(0.0, 1.15, 0.0)
	var flat_aim := Vector3(aim_forward.x, 0.0, aim_forward.z)
	if flat_aim.length_squared() < 0.0001:
		flat_aim = Vector3.FORWARD
	flat_aim = flat_aim.normalized()

	# Soft aim assist cone (58 deg, 13.8 m) so mobile touch aiming feels responsive
	var best_dir := flat_aim
	var best_dist := PULSE_RANGE
	for v: CharacterBody3D in villains:
		if v.state == "defeated":
			continue
		var to_v := Vector3(v.global_position.x - origin.x, 0.0, v.global_position.z - origin.z)
		var d: float = to_v.length()
		if d > 0.1 and d <= best_dist:
			var nd: Vector3 = to_v / d
			if flat_aim.dot(nd) >= cos(deg_to_rad(58.0)):
				best_dist = d
				best_dir = nd

	_spawn_projectile(origin + best_dir * 0.55, best_dir, PULSE_SPEED, PULSE_DAMAGE, true, PULSE_CYAN)
	if is_instance_valid(audio):
		audio.play_cue("pulse", origin)
	status_message = "Pulso de energía lanzado."
	return true


func cast_arcane_shield() -> bool:
	if is_simulation_paused() or not (phase in ["alert", "combat"]) or not is_instance_valid(player_ref):
		return false
	if shield_cd > 0.0 or player_energy < SHIELD_COST:
		return false
	player_energy = maxf(0.0, player_energy - SHIELD_COST)
	shield_cd = SHIELD_COOLDOWN
	shield_timer = SHIELD_DURATION
	shields_used += 1
	if is_instance_valid(shield_dome):
		shield_dome.visible = true
		shield_dome.global_position = player_ref.global_position + Vector3(0.0, 1.0, 0.0)
	_spawn_ring(player_ref.global_position, SHIELD_TEAL, 3.6, 0.36)

	# Repel nearby villains on activation & interrupt their wind-up
	for v: CharacterBody3D in villains:
		if v.state == "defeated":
			continue
		var delta := Vector3(v.global_position.x - player_ref.global_position.x, 0.0, v.global_position.z - player_ref.global_position.z)
		if delta.length() <= 2.9:
			var push: Vector3 = delta.normalized() if delta.length_squared() > 0.001 else Vector3.FORWARD
			v.knockback_vel += push * 6.5
			if v.telegraph_active:
				v.windup_timer = 0.0
				v.telegraph_active = false
				v.times_interrupted += 1
			v.force_retreat(_nearest_cover_away_from(v.global_position, player_ref.global_position), 1.9)

	if is_instance_valid(audio):
		audio.play_cue("shield", player_ref.global_position)
	status_message = "Escudo arcano activo: bloquea ataques y protege a Elian."
	return true


func cast_dash(move_dir: Vector3, facing_forward: Vector3) -> bool:
	if is_simulation_paused() or not (phase in ["alert", "combat"]) or not is_instance_valid(player_ref):
		return false
	if dash_cd > 0.0 or player_energy < DASH_COST:
		return false
	player_energy = maxf(0.0, player_energy - DASH_COST)
	dash_cd = DASH_COOLDOWN
	dash_timer = DASH_DURATION
	evade_timer = DASH_EVADE_WINDOW
	dashes_used += 1
	var dir := Vector3(move_dir.x, 0.0, move_dir.z)
	if dir.length_squared() < 0.01:
		dir = Vector3(facing_forward.x, 0.0, facing_forward.z)
	if dir.length_squared() < 0.01:
		dir = Vector3.FORWARD
	dash_velocity = dir.normalized() * DASH_SPEED
	_spawn_ring(player_ref.global_position, PULSE_CYAN, 2.0, 0.26)
	if is_instance_valid(audio):
		audio.play_cue("dash", player_ref.global_position)
	status_message = "Esquiva activa."
	return true


func apply_player_damage(amount: float) -> void:
	if is_simulation_paused() or not (phase in ["alert", "combat"]) or not is_finite(amount) or amount <= 0.0:
		return
	if evade_timer > 0.0:
		evades_count += 1
		return
	if shield_timer > 0.0:
		blocks_count += 1
		player_energy = minf(PLAYER_MAX_ENERGY, player_energy + SHIELD_BLOCK_REFUND)
		return
	player_hp = maxf(0.0, player_hp - amount)
	if player_hp <= 0.0:
		_finish_encounter("defeat", "player_down")


func apply_citizen_damage(amount: float) -> void:
	if is_simulation_paused() or not (phase in ["alert", "combat"]) or not is_finite(amount) or amount <= 0.0:
		return
	# Arcane shield also shields Elian if the player stands near him
	if shield_timer > 0.0 and is_instance_valid(player_ref):
		if player_ref.global_position.distance_to(to_global(CITIZEN_POS)) <= SHIELD_RADIUS + 0.55:
			blocks_count += 1
			player_energy = minf(PLAYER_MAX_ENERGY, player_energy + SHIELD_BLOCK_REFUND)
			return
	citizen_hp = maxf(0.0, citizen_hp - amount)
	citizen_under_fire_timer = 1.1
	_update_citizen_badge()
	if citizen_hp <= 0.0:
		_finish_encounter("defeat", "citizen_lost")


func _finish_encounter(result: String, reason: String) -> void:
	if phase in ["victory", "defeat"]:
		return
	outcome = result
	defeat_reason = reason
	invitation_available = false
	shield_timer = 0.0
	dash_timer = 0.0
	evade_timer = 0.0
	dash_velocity = Vector3.ZERO
	if is_instance_valid(shield_dome):
		shield_dome.visible = false
	_clear_pools()
	if result == "victory":
		status_message = "¡Victoria! Relé de Alba estabilizado y Elian a salvo."
		if is_instance_valid(audio):
			audio.play_cue("victory", to_global(RELAY_POS))
	elif reason == "citizen_lost":
		status_message = "Fracaso: Elian quedó sin resguardo."
		if is_instance_valid(audio):
			audio.play_cue("defeat", to_global(CITIZEN_POS))
	else:
		status_message = "Fracaso: Fuera de combate. Reintenta el encuentro."
		if is_instance_valid(audio):
			audio.play_cue("defeat", player_ref.global_position if is_instance_valid(player_ref) else global_position)
	_set_phase(result)
	mission_finished.emit(outcome, defeat_reason)


func _update_relay_visuals() -> void:
	if not is_instance_valid(relay_core_mat) or not is_instance_valid(relay_ring_mat):
		return
	if phase == "victory":
		relay_core_mat.albedo_color = PULSE_CYAN
		relay_core_mat.emission = PULSE_CYAN
		relay_core_mat.emission_energy_multiplier = 1.35
		relay_ring_mat.albedo_color = Color("#f0cf7b")
		relay_ring_mat.emission = Color("#f0cf7b")
		relay_ring_mat.emission_energy_multiplier = 1.15
	elif phase == "defeat":
		relay_core_mat.albedo_color = Color("#d94a44")
		relay_core_mat.emission = Color("#d94a44")
		relay_core_mat.emission_energy_multiplier = 0.42
		relay_ring_mat.albedo_color = Color("#5d3840")
		relay_ring_mat.emission = Color("#5d3840")
		relay_ring_mat.emission_energy_multiplier = 0.25
	else:
		var pulse_e: float = 1.15 + 0.45 * sin(encounter_time * 4.5)
		relay_core_mat.albedo_color = Color("#f08c3a")
		relay_core_mat.emission = Color("#f08c3a")
		relay_core_mat.emission_energy_multiplier = pulse_e
		relay_ring_mat.albedo_color = Color("#b56cff")
		relay_ring_mat.emission = Color("#b56cff")
		relay_ring_mat.emission_energy_multiplier = 1.45
	_last_relay_visual_phase = phase


func _update_citizen_badge() -> void:
	if not is_instance_valid(citizen_badge):
		return
	var st := "A salvo" if phase == "victory" else ("Sin resguardo" if citizen_hp <= 0.0 else ("¡En peligro!" if citizen_under_fire_timer > 0.0 else ("Proteger" if phase in ["alert", "combat"] else "Técnico de Alba")))
	citizen_badge.text = "Elian · %d/%d\n%s" % [ceili(maxf(0.0, citizen_hp)), roundi(CITIZEN_MAX_HP), st]


func _check_victory() -> void:
	if phase in ["victory", "defeat", "discovery"]:
		return
	var alive := 0
	for v: CharacterBody3D in villains:
		if v.state != "defeated":
			alive += 1
	if alive == 0 and player_hp > 0.0 and citizen_hp > 0.0:
		_finish_encounter("victory", "all_neutralized")


func step_encounter(dt: float, player_body: CharacterBody3D) -> void:
	if is_simulation_paused():
		return
	if not is_finite(dt) or dt <= 0.0 or dt > 0.25:
		return
	player_ref = player_body
	encounter_time += dt

	# Tick cooldowns & energy regen (only active encounter timers advance)
	if pulse_cd > 0.0:
		pulse_cd = maxf(0.0, pulse_cd - dt)
	if shield_cd > 0.0:
		shield_cd = maxf(0.0, shield_cd - dt)
	if dash_cd > 0.0:
		dash_cd = maxf(0.0, dash_cd - dt)
	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - dt)
		if dash_timer <= 0.0:
			dash_velocity = Vector3.ZERO
	if evade_timer > 0.0:
		evade_timer = maxf(0.0, evade_timer - dt)
	if shield_timer > 0.0:
		shield_timer = maxf(0.0, shield_timer - dt)
		if is_instance_valid(shield_dome) and is_instance_valid(player_ref):
			shield_dome.visible = true
			shield_dome.global_position = player_ref.global_position + Vector3(0.0, 1.0, 0.0)
			shield_dome.rotation.y += dt * 1.15
		if shield_timer <= 0.0 and is_instance_valid(shield_dome):
			shield_dome.visible = false
	if phase in ["alert", "combat"]:
		player_energy = minf(PLAYER_MAX_ENERGY, player_energy + ENERGY_REGEN_PER_SEC * dt)
	if citizen_under_fire_timer > 0.0:
		citizen_under_fire_timer = maxf(0.0, citizen_under_fire_timer - dt)
		if citizen_under_fire_timer <= 0.0:
			_update_citizen_badge()

	var p_pos: Vector3 = player_ref.global_position if is_instance_valid(player_ref) else to_global(PLAYER_SPAWN)
	var c_pos: Vector3 = to_global(CITIZEN_POS)
	var r_pos: Vector3 = to_global(RELAY_POS)
	var dist_to_relay: float = Vector2(p_pos.x - r_pos.x, p_pos.z - r_pos.z).length()

	# Voluntary discovery invitation & graceful disengage on leaving the area
	if phase == "discovery" and is_instance_valid(player_ref):
		if dist_to_relay <= INVITE_ENTER_RANGE:
			incident_discovered = true
			if not invitation_dismissed and not invitation_available:
				invitation_available = true
				status_message = "Anomalía de Velo Gris en el relé. ¿Deseas intervenir?"
				phase_changed.emit(phase)
		elif dist_to_relay > INVITE_EXIT_RANGE:
			invitation_dismissed = false
			if invitation_available:
				invitation_available = false
				status_message = "Explora libremente. Acércate al Relé de Alba si deseas intervenir."
				phase_changed.emit(phase)
	elif phase in ["alert", "combat"] and is_instance_valid(player_ref):
		if dist_to_relay > DISENGAGE_RANGE:
			cancel_encounter("player_left")
			return
		if phase == "alert":
			alert_timer -= dt
			if alert_timer <= 0.0:
				status_message = "¡Detén a Kael y Vesper! Mantén a salvo a Elian."
				_set_phase("combat")

	# Step villain AI & handle firing
	var bounds := _world_bounds()
	var is_combat: bool = (phase == "combat")
	for v: CharacterBody3D in villains:
		var cov: Vector3 = _nearest_cover_away_from(v.global_position, p_pos)
		var ev: Dictionary = v.step_ai(dt, p_pos, c_pos, r_pos, cov, is_combat, bounds)
		if not ev.is_empty() and is_combat:
			_spawn_projectile(ev.origin, ev.dir, float(ev.speed), float(ev.damage), false, ev.color, str(ev.target))
			if str(ev.target) == "citizen":
				citizen_under_fire_timer = 0.8
				_update_citizen_badge()

	# Step pooled projectiles with solid obstacle checks
	var live_count := 0
	for p: Dictionary in _projectiles:
		if not bool(p.active):
			continue
		var mi: MeshInstance3D = p.node
		var prev_pos: Vector3 = mi.global_position
		var next_pos: Vector3 = prev_pos + (p.vel as Vector3) * dt
		mi.global_position = next_pos
		p.life = float(p.life) - dt
		var pos: Vector3 = next_pos
		var hit_done := false

		if _segment_hits_obstacle(prev_pos, next_pos):
			obstacle_blocks_count += 1
			_spawn_ring(prev_pos, ALBA_COPPER, 1.25, 0.22)
			hit_done = true

		if not hit_done and bool(p.friendly):
			for v: CharacterBody3D in villains:
				if v.state == "defeated":
					continue
				if Vector2(pos.x - v.global_position.x, pos.z - v.global_position.z).length() <= 0.82:
					var push_dir: Vector3 = (p.vel as Vector3).normalized()
					var cov_p: Vector3 = _nearest_cover_away_from(v.global_position, p_pos)
					var prev_state: String = v.state
					if v.apply_energy_hit(float(p.damage), push_dir, cov_p, true):
						hits_landed += 1
						_spawn_ring(v.global_position, PULSE_CYAN, 2.2, 0.28)
						if prev_state != "defeated" and v.state == "defeated":
							for other: CharacterBody3D in villains:
								if other != v and other.state != "defeated":
									other.on_partner_defeated(_nearest_cover_away_from(other.global_position, p_pos))
					hit_done = true
					break
		elif not hit_done:
			# Check shield interception (protects player and nearby Elian)
			if shield_timer > 0.0 and is_instance_valid(player_ref):
				if Vector2(pos.x - p_pos.x, pos.z - p_pos.z).length() <= SHIELD_RADIUS + 0.15:
					blocks_count += 1
					player_energy = minf(PLAYER_MAX_ENERGY, player_energy + SHIELD_BLOCK_REFUND)
					_spawn_ring(pos, SHIELD_TEAL, 1.5, 0.22)
					status_message = "¡Escudo arcano absorbió el ataque! (+8 energía)"
					hit_done = true
			if not hit_done and is_instance_valid(player_ref):
				if Vector2(pos.x - p_pos.x, pos.z - p_pos.z).length() <= 0.62:
					if evade_timer > 0.0:
						evades_count += 1
						status_message = "¡Esquiva perfecta!"
					else:
						apply_player_damage(float(p.damage))
						_spawn_ring(p_pos, Color("#f08c3a"), 1.6, 0.24)
					hit_done = true
			if not hit_done and Vector2(pos.x - c_pos.x, pos.z - c_pos.z).length() <= 0.68:
				apply_citizen_damage(float(p.damage))
				_spawn_ring(c_pos, Color("#e05c5c"), 1.8, 0.26)
				hit_done = true

		# Arena bounds / timeout cleanup
		if not hit_done and (float(p.life) <= 0.0 or not bounds.grow(1.5).has_point(Vector2(pos.x, pos.z))):
			hit_done = true

		if hit_done:
			p.active = false
			mi.visible = false
		else:
			live_count += 1

	# Step pooled ring bursts
	for r: Dictionary in _rings:
		if not bool(r.active):
			continue
		r.timer = float(r.timer) + dt
		var u: float = clampf(float(r.timer) / float(r.duration), 0.0, 1.0)
		var mi: MeshInstance3D = r.node
		if u >= 1.0:
			r.active = false
			mi.visible = false
		else:
			var sc: float = lerpf(0.35, float(r.max_scale), u)
			mi.scale = Vector3(sc, 1.0, sc)
			var bc: Color = r.base_color
			(r.mat as StandardMaterial3D).albedo_color = Color(bc.r, bc.g, bc.b, (1.0 - u) * 0.72)
			live_count += 1
	active_vfx_count = live_count

	# Animate relay dual rings, distance LOD, & protected inhabitant Elian
	var ring_spd: float = 2.6 if phase == "combat" else (1.8 if phase == "alert" else 0.75)
	if is_instance_valid(relay_ring):
		relay_ring.rotation.y += dt * ring_spd
	if is_instance_valid(relay_ring_inner):
		relay_ring_inner.rotation.y -= dt * (ring_spd * 1.45)
	var cam := get_viewport().get_camera_3d()
	if is_instance_valid(cam):
		update_art_lod(cam.global_position)
	if (phase != "victory" and phase != "defeat") or _last_relay_visual_phase != phase:
		_update_relay_visuals()
	_animate_citizen(dt, p_pos, c_pos)
	_check_victory()


func _animate_citizen(dt: float, p_pos: Vector3, c_pos: Vector3) -> void:
	if not is_instance_valid(citizen_visual):
		return
	var shielded_near: bool = (shield_timer > 0.0 and p_pos.distance_to(c_pos) <= SHIELD_RADIUS + 0.55)
	if is_instance_valid(citizen_aura):
		citizen_aura.visible = shielded_near
		if shielded_near:
			citizen_aura.rotation.y += dt * 1.8
	if is_instance_valid(citizen_rig):
		var pose := "cheer" if phase == "victory" else ("crouch" if (phase == "combat" or citizen_under_fire_timer > 0.0) else "idle")
		citizen_rig.step_animation(dt, pose, 0.0, false)


func get_hud_snapshot() -> Dictionary:
	return {
		"phase": phase,
		"outcome": outcome,
		"defeat_reason": defeat_reason,
		"invitation_available": invitation_available,
		"simulation_paused": simulation_paused,
		"status_message": status_message,
		"player_hp": player_hp,
		"player_max_hp": PLAYER_MAX_HP,
		"player_energy": player_energy,
		"player_max_energy": PLAYER_MAX_ENERGY,
		"citizen_hp": citizen_hp,
		"citizen_max_hp": CITIZEN_MAX_HP,
		"pulse_cd": pulse_cd,
		"pulse_cd_max": PULSE_COOLDOWN,
		"pulse_cost": PULSE_COST,
		"shield_cd": shield_cd,
		"shield_cd_max": SHIELD_COOLDOWN,
		"shield_active": shield_timer > 0.0,
		"shield_cost": SHIELD_COST,
		"dash_cd": dash_cd,
		"dash_cd_max": DASH_COOLDOWN,
		"dash_active": evade_timer > 0.0,
		"dash_cost": DASH_COST,
		"kael_hp": kael.hp if is_instance_valid(kael) else 0.0,
		"kael_max_hp": kael.max_hp if is_instance_valid(kael) else 110.0,
		"kael_state": str(VillainScript.STATE_LABELS.get(kael.state, kael.state)) if is_instance_valid(kael) else "",
		"vesper_hp": vesper.hp if is_instance_valid(vesper) else 0.0,
		"vesper_max_hp": vesper.max_hp if is_instance_valid(vesper) else 95.0,
		"vesper_state": str(VillainScript.STATE_LABELS.get(vesper.state, vesper.state)) if is_instance_valid(vesper) else "",
		"sound_label": audio.mode_label() if is_instance_valid(audio) else "Sonido: Off",
	}
