extends CharacterBody3D
## Futuristic Clinic Ambulance for NÉVORAI Aurora.
## Coordinates with Paramedic Nara (aurora_emergency.gd) and the existing phone
## and health systems without duplicating rewards, credits, or permissions.
## Features sculpted Compatibility geometry, explicit near/far LOD meshes,
## rotating/steering wheels, alternating emissive beacons, and an original
## procedural two-tone spatial siren.

const HOME := Vector2(5.15, 39.3)
const LANE_ENTRY := Vector2(-1.55, 39.3)
const CLINIC_STOP := Vector2(-1.55, 33.4)
const SOUTH_STOP := Vector2(-1.55, 43.2)
const HOME_YAW := PI * 0.5
const CRUISE_SPEED := 3.8
const CROSSWALK_SLOW_SPEED := 2.3
const ACCEL := 5.8
const BRAKE := 8.5
const WHEEL_RADIUS := 0.31
const YIELD_DISTANCE := 2.15

var player: CharacterBody3D
var ground: Node3D
var medic: Node3D
var audio_controller: Node
var quality_controller: Node

var phase := "idle"
var site := -1
var route: Array[Vector2] = []
var route_index := 0
var dispatch_count := 0
var cancel_count := 0
var arrivals := 0
var traveled := 0.0
var blocked_time := 0.0
var wheel_spin := 0.0
var steer_angle := 0.0

var visual: Node3D
var body_collider: CollisionShape3D
var body_instance: MeshInstance3D
var glass_instance: MeshInstance3D
var beacon_left: MeshInstance3D
var beacon_right: MeshInstance3D
var beacon_left_mat: StandardMaterial3D
var beacon_right_mat: StandardMaterial3D
var wheel_pivots: Array[Node3D] = []
var wheel_meshes: Array[MeshInstance3D] = []
var front_wheel_holders: Array[Node3D] = []
var status_label: Label3D
var side_signs: Array[Label3D] = []

var near_body_mesh: ArrayMesh
var far_body_mesh: ArrayMesh
var near_glass_mesh: ArrayMesh
var far_glass_mesh: ArrayMesh
var near_wheel_mesh: ArrayMesh
var far_wheel_mesh: ArrayMesh

var near_triangles := 0
var far_triangles := 0
var selected_triangles := 0
var model_surfaces := 0
var far_lod_active := false
var last_quality_mode := 2

var beacon_timer := 0.0
var beacon_flashes := 0
var _last_beacon_phase := -1

var siren_player: AudioStreamPlayer3D
var siren_stream: AudioStreamWAV
var siren_active := false
var siren_activations := 0
var suspended := false
var audible_output: bool = DisplayServer.get_name() != "headless"

func setup(avatar: CharacterBody3D, expansion: Node3D, responder: Node3D, spatial_audio: Node = null, quality: Node = null) -> void:
 player = avatar
 ground = expansion
 medic = responder
 audio_controller = spatial_audio
 quality_controller = quality
 name = "AuroraAmbulance"
 var gy: float = ground.ground_height(HOME.x, HOME.y) if is_instance_valid(ground) else 0.08
 position = Vector3(HOME.x, gy + 0.03, HOME.y)

func _ready() -> void:
 collision_layer = 4
 collision_mask = 1
 floor_snap_length = 0.34
 floor_max_angle = deg_to_rad(46)

 body_collider = CollisionShape3D.new()
 var box := BoxShape3D.new()
 box.size = Vector3(1.56, 1.72, 3.36)
 body_collider.shape = box
 body_collider.position = Vector3(0.0, 0.90, 0.0)
 body_collider.rotation.y = HOME_YAW
 add_child(body_collider)

 visual = Node3D.new()
 visual.name = "AmbulanceVisual"
 visual.rotation.y = HOME_YAW
 add_child(visual)

 _build_geometry()
 _build_signs()
 _build_siren()
 _apply_lod(false, true)
 _update_beacons(0.0)
 _update_status_label()

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> int:
 var n: Vector3 = (c - a).cross(b - a)
 if n.length_squared() < 1e-10:
  n = Vector3.UP
 else:
  n = n.normalized()
 for v in [a, b, c, a, c, d]:
  st.set_normal(n)
  st.set_color(tint)
  st.add_vertex(v)
 return 2

func _add_taper_box(st: SurfaceTool, bot_c: Vector3, bot_s: Vector2, top_c: Vector3, top_s: Vector2, tint: Color) -> int:
 var bh := bot_s * 0.5
 var th := top_s * 0.5
 var b0 := Vector3(bot_c.x - bh.x, bot_c.y, bot_c.z - bh.y)
 var b1 := Vector3(bot_c.x + bh.x, bot_c.y, bot_c.z - bh.y)
 var b2 := Vector3(bot_c.x + bh.x, bot_c.y, bot_c.z + bh.y)
 var b3 := Vector3(bot_c.x - bh.x, bot_c.y, bot_c.z + bh.y)
 var t0 := Vector3(top_c.x - th.x, top_c.y, top_c.z - th.y)
 var t1 := Vector3(top_c.x + th.x, top_c.y, top_c.z - th.y)
 var t2 := Vector3(top_c.x + th.x, top_c.y, top_c.z + th.y)
 var t3 := Vector3(top_c.x - th.x, top_c.y, top_c.z + th.y)
 var tris := 0
 tris += _add_quad(st, b0, b1, t1, t0, tint.darkened(0.05)) # Front (-Z)
 tris += _add_quad(st, b2, b3, t3, t2, tint.darkened(0.07)) # Rear (+Z)
 tris += _add_quad(st, b3, b0, t0, t3, tint.darkened(0.04)) # Left (-X)
 tris += _add_quad(st, b1, b2, t2, t1, tint.darkened(0.04)) # Right (+X)
 tris += _add_quad(st, t0, t1, t2, t3, tint.lightened(0.07)) # Top (+Y)
 tris += _add_quad(st, b3, b2, b1, b0, tint.darkened(0.16)) # Bottom (-Y)
 return tris

func _add_box(st: SurfaceTool, center: Vector3, size_: Vector3, tint: Color) -> int:
 var half_y := size_.y * 0.5
 return _add_taper_box(
  st,
  Vector3(center.x, center.y - half_y, center.z),
  Vector2(size_.x, size_.z),
  Vector3(center.x, center.y + half_y, center.z),
  Vector2(size_.x, size_.z),
  tint
 )

func _build_wheel_mesh(segments: int, mat: StandardMaterial3D) -> Dictionary:
 var st := SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_material(mat)
 var r := WHEEL_RADIUS
 var r_hub := r * 0.56
 var hw := 0.12
 var tire_col := Color("#1c2329")
 var wall_col := Color("#2a343d")
 var hub_col := Color("#aebfc5")
 var tris := 0
 var center_r := Vector3(hw + 0.012, 0.0, 0.0)
 var center_l := Vector3(-hw - 0.012, 0.0, 0.0)
 for i in range(segments):
  var a0 := TAU * float(i) / float(segments)
  var a1 := TAU * float(i + 1) / float(segments)
  var c0 := cos(a0); var s0 := sin(a0)
  var c1 := cos(a1); var s1 := sin(a1)
  var l0 := Vector3(-hw, c0 * r, s0 * r)
  var l1 := Vector3(-hw, c1 * r, s1 * r)
  var r0 := Vector3(hw, c0 * r, s0 * r)
  var r1 := Vector3(hw, c1 * r, s1 * r)
  # Outward-facing tread quad (clockwise from outside)
  tris += _add_quad(st, l0, l1, r1, r0, tire_col)
  var hl0 := Vector3(-hw - 0.008, c0 * r_hub, s0 * r_hub)
  var hl1 := Vector3(-hw - 0.008, c1 * r_hub, s1 * r_hub)
  var hr0 := Vector3(hw + 0.008, c0 * r_hub, s0 * r_hub)
  var hr1 := Vector3(hw + 0.008, c1 * r_hub, s1 * r_hub)
  # Outer (+X) hubcap fan + tire sidewall ring (outward normal +X)
  for v in [center_r, hr1, hr0]:
   st.set_normal(Vector3.RIGHT)
   st.set_color(hub_col)
   st.add_vertex(v)
  tris += 1
  tris += _add_quad(st, hr0, hr1, r1, r0, wall_col)
  # Inner (-X) hubcap fan + tire sidewall ring (outward normal -X)
  for v in [center_l, hl0, hl1]:
   st.set_normal(Vector3.LEFT)
   st.set_color(hub_col)
   st.add_vertex(v)
  tris += 1
  tris += _add_quad(st, l0, l1, hl1, hl0, wall_col)
 return {"mesh": st.commit(), "tris": tris}

func _build_geometry() -> void:
 # Forward axis is -Z (matches Godot look-at & CharacterBody visual conventions).
 var body_mat := StandardMaterial3D.new()
 body_mat.albedo_color = Color.WHITE
 body_mat.vertex_color_use_as_albedo = true
 body_mat.roughness = 0.50
 body_mat.metallic = 0.14

 var glass_mat := StandardMaterial3D.new()
 glass_mat.albedo_color = Color("#183440")
 glass_mat.roughness = 0.14
 glass_mat.metallic = 0.42

 var wheel_mat := StandardMaterial3D.new()
 wheel_mat.albedo_color = Color.WHITE
 wheel_mat.vertex_color_use_as_albedo = true
 wheel_mat.roughness = 0.68
 wheel_mat.metallic = 0.16

 var ivory := Color("#b8c8c6")
 var teal := Color("#16695e")
 var coral := Color("#d9443c")
 var dark := Color("#1d2830")
 var trim := Color("#95adb2")
 var drl := Color("#8eeff2")
 var tail := Color("#e05046")

 # --- Near LOD Body (228 triangles, 1 surface) ---
 var nb := SurfaceTool.new()
 nb.begin(Mesh.PRIMITIVE_TRIANGLES)
 nb.set_material(body_mat)
 var nb_tris := 0
 # Lower aero chassis & dark rocker skirt
 nb_tris += _add_taper_box(nb, Vector3(0, 0.28, 0.04), Vector2(1.44, 3.16), Vector3(0, 0.56, 0.02), Vector2(1.54, 3.30), dark)
 # Front sculpted bumper & aerodynamic diffuser
 nb_tris += _add_taper_box(nb, Vector3(0, 0.30, -1.62), Vector2(1.36, 0.18), Vector3(0, 0.58, -1.58), Vector2(1.48, 0.26), teal)
 # Rear step bumper
 nb_tris += _add_taper_box(nb, Vector3(0, 0.28, 1.64), Vector2(1.42, 0.20), Vector3(0, 0.54, 1.60), Vector2(1.50, 0.24), teal)
 # Sloped futuristic nose / hood
 nb_tris += _add_taper_box(nb, Vector3(0, 0.56, -1.16), Vector2(1.50, 0.94), Vector3(0, 1.02, -0.92), Vector2(1.38, 0.62), ivory)
 # Main futuristic patient bay & cab body
 nb_tris += _add_taper_box(nb, Vector3(0, 0.56, 0.38), Vector2(1.54, 2.24), Vector3(0, 1.56, 0.44), Vector2(1.42, 2.12), ivory)
 # Sculpted aero roof fairing
 nb_tris += _add_taper_box(nb, Vector3(0, 1.56, 0.34), Vector2(1.40, 2.26), Vector3(0, 1.72, 0.44), Vector2(1.18, 1.90), teal)
 # Medical teal lower side stripes (L & R)
 for side in [-1.0, 1.0]:
  nb_tris += _add_box(nb, Vector3(side * 0.775, 0.74, 0.32), Vector3(0.03, 0.16, 2.34), teal)
  # Crisp medical coral cross on both sides of the patient bay
  nb_tris += _add_box(nb, Vector3(side * 0.77, 1.12, 0.44), Vector3(0.03, 0.38, 0.11), coral)
  nb_tris += _add_box(nb, Vector3(side * 0.77, 1.12, 0.44), Vector3(0.03, 0.11, 0.38), coral)
  # Sleek aero side mirrors
  nb_tris += _add_box(nb, Vector3(side * 0.84, 1.08, -0.78), Vector3(0.14, 0.08, 0.12), dark)
 # Roof medical cross (visible from elevated 3rd-person camera!)
 nb_tris += _add_box(nb, Vector3(0.0, 1.735, 0.56), Vector3(0.14, 0.03, 0.56), coral)
 nb_tris += _add_box(nb, Vector3(0.0, 1.735, 0.56), Vector3(0.56, 0.03, 0.14), coral)
 # Front cyan-white LED headlight bar & rear coral taillight bar
 nb_tris += _add_box(nb, Vector3(0.0, 0.68, -1.62), Vector3(1.26, 0.09, 0.06), drl)
 nb_tris += _add_box(nb, Vector3(0.0, 0.74, 1.54), Vector3(1.30, 0.10, 0.06), tail)
 # Central aerodynamic roof lightbar housing
 nb_tris += _add_box(nb, Vector3(0.0, 1.76, -0.44), Vector3(0.32, 0.10, 0.22), trim)
 near_body_mesh = nb.commit()

 # --- Far LOD Body (60 triangles, 1 surface) ---
 var fb := SurfaceTool.new()
 fb.begin(Mesh.PRIMITIVE_TRIANGLES)
 fb.set_material(body_mat)
 var fb_tris := 0
 fb_tris += _add_taper_box(fb, Vector3(0, 0.28, 0.02), Vector2(1.48, 3.24), Vector3(0, 0.56, 0.02), Vector2(1.54, 3.32), teal)
 fb_tris += _add_taper_box(fb, Vector3(0, 0.56, -1.14), Vector2(1.50, 0.96), Vector3(0, 1.02, -0.92), Vector2(1.38, 0.62), ivory)
 fb_tris += _add_taper_box(fb, Vector3(0, 0.56, 0.38), Vector2(1.54, 2.24), Vector3(0, 1.56, 0.44), Vector2(1.42, 2.12), ivory)
 fb_tris += _add_taper_box(fb, Vector3(0, 1.56, 0.34), Vector2(1.40, 2.26), Vector3(0, 1.72, 0.44), Vector2(1.18, 1.90), teal)
 fb_tris += _add_box(fb, Vector3(0.0, 1.76, -0.44), Vector3(0.32, 0.10, 0.22), trim)
 far_body_mesh = fb.commit()

 body_instance = MeshInstance3D.new()
 body_instance.name = "AmbulanceBodyMesh"
 body_instance.mesh = near_body_mesh
 body_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 visual.add_child(body_instance)
 model_surfaces += 1

 # --- Near LOD Glass (72 triangles, 1 surface) ---
 var ng := SurfaceTool.new()
 ng.begin(Mesh.PRIMITIVE_TRIANGLES)
 ng.set_material(glass_mat)
 var ng_tris := 0
 # Panoramic angled front windshield
 ng_tris += _add_taper_box(ng, Vector3(0, 0.98, -1.12), Vector2(1.34, 0.22), Vector3(0, 1.52, -0.68), Vector2(1.26, 0.20), Color.WHITE)
 # Side cockpit windows & bay observation strips
 for side in [-1.0, 1.0]:
  ng_tris += _add_box(ng, Vector3(side * 0.72, 1.24, -0.66), Vector3(0.05, 0.38, 0.58), Color.WHITE)
  ng_tris += _add_box(ng, Vector3(side * 0.73, 1.32, 0.54), Vector3(0.04, 0.20, 1.28), Color.WHITE)
 # Rear panoramic observation glass
 ng_tris += _add_box(ng, Vector3(0.0, 1.26, 1.48), Vector3(1.14, 0.34, 0.05), Color.WHITE)
 near_glass_mesh = ng.commit()

 # --- Far LOD Glass (24 triangles, 1 surface) ---
 var fg := SurfaceTool.new()
 fg.begin(Mesh.PRIMITIVE_TRIANGLES)
 fg.set_material(glass_mat)
 var fg_tris := 0
 fg_tris += _add_taper_box(fg, Vector3(0, 0.98, -1.12), Vector2(1.34, 0.22), Vector3(0, 1.52, -0.68), Vector2(1.26, 0.20), Color.WHITE)
 fg_tris += _add_box(fg, Vector3(0.0, 1.26, 1.48), Vector3(1.14, 0.34, 0.05), Color.WHITE)
 far_glass_mesh = fg.commit()

 glass_instance = MeshInstance3D.new()
 glass_instance.name = "AmbulanceGlassMesh"
 glass_instance.mesh = near_glass_mesh
 glass_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 visual.add_child(glass_instance)
 model_surfaces += 1

 # --- Emergency Roof Lightbar Beacons (Left Coral-Red + Right Aurora-Cyan, 12 tris each) ---
 beacon_left_mat = StandardMaterial3D.new()
 beacon_left_mat.albedo_color = Color("#e03c36")
 beacon_left_mat.roughness = 0.25
 beacon_left_mat.emission_enabled = true
 beacon_left_mat.emission = Color("#ff3b30")
 beacon_left_mat.emission_energy_multiplier = 0.15

 beacon_right_mat = StandardMaterial3D.new()
 beacon_right_mat.albedo_color = Color("#2ec9d6")
 beacon_right_mat.roughness = 0.25
 beacon_right_mat.emission_enabled = true
 beacon_right_mat.emission = Color("#34e6f2")
 beacon_right_mat.emission_energy_multiplier = 0.15

 var bl_st := SurfaceTool.new()
 bl_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 bl_st.set_material(beacon_left_mat)
 var bl_tris := _add_box(bl_st, Vector3.ZERO, Vector3(0.36, 0.11, 0.20), Color.WHITE)
 beacon_left = MeshInstance3D.new()
 beacon_left.name = "BeaconLeft"
 beacon_left.mesh = bl_st.commit()
 beacon_left.position = Vector3(-0.34, 1.77, -0.44)
 beacon_left.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 visual.add_child(beacon_left)
 model_surfaces += 1

 var br_st := SurfaceTool.new()
 br_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 br_st.set_material(beacon_right_mat)
 var br_tris := _add_box(br_st, Vector3.ZERO, Vector3(0.36, 0.11, 0.20), Color.WHITE)
 beacon_right = MeshInstance3D.new()
 beacon_right.name = "BeaconRight"
 beacon_right.mesh = br_st.commit()
 beacon_right.position = Vector3(0.34, 1.77, -0.44)
 beacon_right.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 visual.add_child(beacon_right)
 model_surfaces += 1

 # --- 4 Rotating Wheels (Near 12-seg vs Far 6-seg) ---
 var nw := _build_wheel_mesh(12, wheel_mat)
 var fw := _build_wheel_mesh(6, wheel_mat)
 near_wheel_mesh = nw.mesh
 far_wheel_mesh = fw.mesh
 var wheel_specs := [
  ["WheelFL", Vector3(-0.74, WHEEL_RADIUS, -1.04), true],
  ["WheelFR", Vector3(0.74, WHEEL_RADIUS, -1.04), true],
  ["WheelRL", Vector3(-0.74, WHEEL_RADIUS, 1.02), false],
  ["WheelRR", Vector3(0.74, WHEEL_RADIUS, 1.02), false],
 ]
 for spec in wheel_specs:
  var holder := Node3D.new()
  holder.name = String(spec[0]) + "Steer"
  holder.position = spec[1]
  visual.add_child(holder)
  if bool(spec[2]):
   front_wheel_holders.append(holder)
  var pivot := Node3D.new()
  pivot.name = String(spec[0]) + "Spin"
  holder.add_child(pivot)
  wheel_pivots.append(pivot)
  var wm := MeshInstance3D.new()
  wm.name = String(spec[0])
  wm.mesh = near_wheel_mesh
  wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  pivot.add_child(wm)
  wheel_meshes.append(wm)
  model_surfaces += 1

 near_triangles = nb_tris + ng_tris + bl_tris + br_tris + int(nw.tris) * 4
 far_triangles = fb_tris + fg_tris + bl_tris + br_tris + int(fw.tris) * 4
 selected_triangles = near_triangles

func _build_signs() -> void:
 # Non-billboard side badges adhered to the ambulance body.
 for side in [-1.0, 1.0]:
  var badge := Label3D.new()
  badge.name = "AmbulanceBadgeL" if side < 0.0 else "AmbulanceBadgeR"
  badge.text = "AMBULANCIA · AURORA"
  badge.position = Vector3(side * 0.785, 0.89, 0.44)
  badge.rotation.y = -PI * 0.5 if side < 0.0 else PI * 0.5
  badge.font_size = 28
  badge.pixel_size = 0.0029
  badge.outline_size = 2
  badge.modulate = Color("#0f4a43")
  badge.outline_modulate = Color(0.92, 0.96, 0.95)
  badge.billboard = BaseMaterial3D.BILLBOARD_DISABLED
  badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  visual.add_child(badge)
  side_signs.append(badge)

 status_label = Label3D.new()
 status_label.name = "AmbulanceStatusLabel"
 status_label.position = Vector3(0.0, 2.22, 0.0)
 status_label.font_size = 28
 status_label.pixel_size = 0.0034
 status_label.outline_size = 6
 status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
 status_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 status_label.visible = false
 add_child(status_label)

func _build_siren() -> void:
 # Original procedural two-tone Aurora medical siren (no external audio assets).
 # 22050 Hz 16-bit mono, 1.6s seamless loop alternating 520 Hz and 695 Hz with
 # soft harmonic warmth and smooth envelope so it is pleasant on mobile speakers.
 var rate := 22050
 var dur := 1.6
 var samples := int(rate * dur)
 var pcm := PackedByteArray()
 pcm.resize(samples * 2)
 var phase_acc := 0.0
 for i in range(samples):
  var t := float(i) / float(rate)
  var cycle := fmod(t / dur, 1.0)
  var blend := 0.5 - 0.5 * cos(TAU * cycle)
  var freq := lerpf(520.0, 695.0, blend)
  phase_acc += TAU * freq / float(rate)
  var env := 0.85 + 0.15 * sin(TAU * cycle * 2.0)
  var wave := (sin(phase_acc) * 0.72 + sin(phase_acc * 2.0) * 0.18 + sin(phase_acc * 3.0) * 0.06) * env * 0.34
  var s16 := clampi(roundi(wave * 32767.0), -32767, 32767)
  pcm.encode_s16(i * 2, s16)
 siren_stream = AudioStreamWAV.new()
 siren_stream.format = AudioStreamWAV.FORMAT_16_BITS
 siren_stream.mix_rate = rate
 siren_stream.stereo = false
 siren_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
 siren_stream.loop_begin = 0
 siren_stream.loop_end = samples
 siren_stream.data = pcm

 siren_player = AudioStreamPlayer3D.new()
 siren_player.name = "AmbulanceSirenVoice"
 siren_player.stream = siren_stream
 siren_player.unit_size = 7.0
 siren_player.max_distance = 32.0
 siren_player.max_polyphony = 1
 siren_player.volume_db = -80.0
 siren_player.max_db = -3.0
 siren_player.position = Vector3(0.0, 1.85, -0.44)
 add_child(siren_player)

func horizontal() -> Vector2:
 return Vector2(position.x, position.z)

func player_pos() -> Vector2:
 return Vector2(player.position.x, player.position.z) if is_instance_valid(player) else Vector2.ZERO

func stop_for(target_site: int) -> Vector2:
 return CLINIC_STOP if target_site == 0 else SOUTH_STOP

func dispatch(target_site: int) -> bool:
 if target_site not in [0, 1]:
  return false
 if phase in ["responding", "waiting"]:
  return false
 site = target_site
 var dest := stop_for(target_site)
 var cur := horizontal()
 # Smoothly join the dedicated west emergency asphalt lane without cutting corners.
 if cur.distance_to(HOME) < 1.0 or cur.x > 0.5:
  route.assign([LANE_ENTRY, dest])
 else:
  route.assign([dest])
 route_index = 0
 phase = "responding"
 blocked_time = 0.0
 dispatch_count += 1
 _set_siren(true)
 _update_status_label()
 return true

func start_return(is_cancel := false) -> void:
 if phase == "idle":
  return
 if is_cancel:
  cancel_count += 1
 var back: Array[Vector2] = []
 var cur := horizontal()
 if cur.distance_to(LANE_ENTRY) > 0.65 and cur.x < 0.8:
  back.append(LANE_ENTRY)
 back.append(HOME)
 route = back
 route_index = 0
 phase = "returning"
 blocked_time = 0.0
 _set_siren(false)
 _update_status_label()

func status_label_text() -> String:
 match phase:
  "responding":
   return "Ambulancia 01 · En ruta (%.0f m)" % horizontal().distance_to(stop_for(site))
  "waiting":
   return "Ambulancia 01 · En punto seguro"
  "returning":
   return "Ambulancia 01 · Regresando a clínica"
  _:
   return "Ambulancia 01 · Base Clínica"

func _update_status_label() -> void:
 if is_instance_valid(status_label):
  status_label.text = status_label_text()

func _audio_gain_db() -> float:
 if suspended:
  return -80.0
 var mode := 2
 if is_instance_valid(audio_controller):
  if bool(audio_controller.get("suspended")):
   return -80.0
  mode = int(audio_controller.get("mode"))
 if mode <= 0:
  return -80.0
 var gain := 0.44 if mode == 1 else 0.78
 return -11.0 + linear_to_db(gain)

func _set_siren(enabled: bool) -> void:
 var want := enabled and not suspended
 if want and not siren_active:
  siren_activations += 1
 siren_active = want
 _sync_siren_voice()

func _sync_siren_voice() -> void:
 if not is_instance_valid(siren_player):
  return
 var db := _audio_gain_db()
 if not siren_active or db <= -70.0:
  if siren_player.playing:
   siren_player.stop()
  siren_player.volume_db = -80.0
  return
 siren_player.volume_db = db
 if audible_output and not siren_player.playing:
  siren_player.play()

func _update_beacons(dt: float) -> void:
 if not is_instance_valid(beacon_left_mat) or not is_instance_valid(beacon_right_mat):
  return
 if phase == "idle":
  beacon_timer = 0.0
  _last_beacon_phase = -1
  beacon_left_mat.emission_energy_multiplier = 0.12
  beacon_right_mat.emission_energy_multiplier = 0.12
  beacon_left_mat.emission = Color("#ff3b30")
  beacon_right_mat.emission = Color("#34e6f2")
  return
 beacon_timer += dt
 if phase == "returning":
  var pulse := 0.65 + 0.55 * sin(beacon_timer * 6.0)
  beacon_left_mat.emission = Color("#f2b644")
  beacon_right_mat.emission = Color("#f2b644")
  beacon_left_mat.emission_energy_multiplier = pulse
  beacon_right_mat.emission_energy_multiplier = pulse
  return
 # Alternating high-contrast coral-red / aurora-cyan strobe during emergency response & waiting.
 var slot := int(floor(beacon_timer * 5.0)) % 2
 if slot != _last_beacon_phase:
  _last_beacon_phase = slot
  beacon_flashes += 1
 beacon_left_mat.emission = Color("#ff3b30")
 beacon_right_mat.emission = Color("#34e6f2")
 beacon_left_mat.emission_energy_multiplier = 2.6 if slot == 0 else 0.18
 beacon_right_mat.emission_energy_multiplier = 2.6 if slot == 1 else 0.18

func _apply_lod(use_far: bool, force := false) -> void:
 if use_far == far_lod_active and not force:
  return
 far_lod_active = use_far
 if is_instance_valid(body_instance):
  body_instance.mesh = far_body_mesh if far_lod_active else near_body_mesh
 if is_instance_valid(glass_instance):
  glass_instance.mesh = far_glass_mesh if far_lod_active else near_glass_mesh
 for wm in wheel_meshes:
  if is_instance_valid(wm):
   wm.mesh = far_wheel_mesh if far_lod_active else near_wheel_mesh
 selected_triangles = far_triangles if far_lod_active else near_triangles

func _path_blocked(before: Vector2, dir: Vector2) -> bool:
 # Yield cleanly to player or paramedic standing directly in front of the bumper.
 var probe := before + dir * 1.45
 if is_instance_valid(player):
  var pp := player_pos()
  if probe.distance_to(pp) < YIELD_DISTANCE and (pp - before).dot(dir) > 0.35:
   return true
 if is_instance_valid(medic):
  var mp := Vector2(medic.position.x, medic.position.z)
  if probe.distance_to(mp) < 1.55 and (mp - before).dot(dir) > 0.35:
   return true
 return false

func _physics_process(dt: float) -> void:
 var before := horizontal()
 var wish := Vector2.ZERO
 var target_steer := 0.0
 if phase in ["responding", "returning"] and route_index < route.size():
  var goal := route[route_index]
  var delta := goal - before
  if delta.length() < 0.22:
   route_index += 1
   blocked_time = 0.0
   if route_index >= route.size():
    if phase == "responding":
     phase = "waiting"
     arrivals += 1
     _set_siren(false)
    else:
     phase = "idle"
     site = -1
     _set_siren(false)
    _update_status_label()
  elif not delta.is_zero_approx():
   var dir := delta.normalized()
   # Slow smoothly near the southern crosswalk corridor (z in [31.5, 35.0]).
   var speed_cap := CROSSWALK_SLOW_SPEED if (before.y < 35.0 and before.y > 31.2) else CRUISE_SPEED
   if not _path_blocked(before, dir):
    var approach_speed := minf(speed_cap, maxf(0.95, delta.length() * 1.9))
    wish = dir * minf(approach_speed, delta.length() / maxf(dt, 0.001))
    var target_yaw := atan2(-dir.x, -dir.y)
    target_steer = clampf(wrapf(target_yaw - visual.rotation.y, -PI, PI) * 0.65, -0.42, 0.42)
 var rate := ACCEL if wish.length_squared() > 0.01 else BRAKE
 velocity.x = move_toward(velocity.x, wish.x, rate * dt)
 velocity.z = move_toward(velocity.z, wish.y, rate * dt)
 if not is_on_floor():
  velocity.y -= 9.8 * dt
 move_and_slide()

 var moved := horizontal() - before
 var dist_step := moved.length()
 traveled += dist_step
 if phase == "responding":
  blocked_time = blocked_time + dt if dist_step < 0.002 else 0.0
 if dist_step > 0.002:
  var heading := atan2(-moved.x, -moved.y)
  visual.rotation.y = lerp_angle(visual.rotation.y, heading, minf(1.0, dt * 6.5))
  wheel_spin += dist_step / WHEEL_RADIUS
 elif phase == "idle":
  visual.rotation.y = lerp_angle(visual.rotation.y, HOME_YAW, minf(1.0, dt * 4.5))
 if is_instance_valid(body_collider):
  body_collider.rotation.y = visual.rotation.y
 steer_angle = lerpf(steer_angle, target_steer, minf(1.0, dt * 10.0))
 for holder in front_wheel_holders:
  holder.rotation.y = steer_angle
 for pivot in wheel_pivots:
  pivot.rotation.x = -wheel_spin

 _update_beacons(dt)
 _sync_siren_voice()
 if is_instance_valid(status_label):
  status_label.visible = is_instance_valid(player) and horizontal().distance_to(player_pos()) < 14.0
  if phase != "idle":
   status_label.text = status_label_text()

func _process(_dt: float) -> void:
 var mode := 2
 if is_instance_valid(quality_controller):
  mode = int(quality_controller.current_mode)
 if mode != last_quality_mode:
  last_quality_mode = mode
  if mode >= 2:
   _apply_lod(false)
 var camera := get_viewport().get_camera_3d()
 if mode in [0, 1] and is_instance_valid(player) and is_instance_valid(camera):
  var d2 := minf(global_position.distance_squared_to(player.global_position), global_position.distance_squared_to(camera.global_position))
  var enter_m := 13.0 if mode == 0 else 18.0
  var exit_m := 10.5 if mode == 0 else 15.0
  var want_far := d2 > exit_m * exit_m if far_lod_active else d2 >= enter_m * enter_m
  _apply_lod(want_far)
 else:
  _apply_lod(false)

func _notification(what: int) -> void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  suspended = true
  _sync_siren_voice()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  suspended = false
  _sync_siren_voice()

func _exit_tree() -> void:
 if is_instance_valid(siren_player):
  siren_player.stop()
