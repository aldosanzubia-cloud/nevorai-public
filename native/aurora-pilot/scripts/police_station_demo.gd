extends Node3D
## Independent playable demo for the Aurora Police Station.
## Lets players walk in, explore Reception, Waiting Area, Tactical Office,
## exit via the side patrol door into the Patrol Parking Bay, test camera
## framing, automatic doors, and quality/LOD switching without touching main.gd.

const CameraRig = preload("res://scripts/aurora_camera_rig.gd")
const StationScene = preload("res://scenes/aurora_police_station.tscn")

var station: Node3D
var avatar: CharacterBody3D
var body_visual: Node3D
var animation_player: AnimationPlayer
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var camera_rig = CameraRig.new()
var sun: DirectionalLight3D
var env_resource: Environment

var yaw: float = 0.0 # Facing -Z (straight toward the front entrance)
var pitch: float = -0.18
var move_input: Vector2 = Vector2.ZERO
var _scripted_move: Vector2 = Vector2.ZERO
var _using_scripted_move: bool = false
var _move_touch_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _look_touch_id: int = -1
var _look_prev: Vector2 = Vector2.ZERO
var _jump_requested: bool = false
var _body_speed: float = 0.0
var _locomotion_clip: String = "Idle"
var _hero_loaded: bool = false
var quality_mode: int = 1

var hud_label: Label
var quality_btn: Button
var jump_btn: Button
var _quality_names := ["Ahorro", "Equilibrado", "Alto"]
var _hud_timer: float = 0.0


func _ready() -> void:
	name = "PoliceStationDemo"
	_ensure_actions()
	_build_environment()
	_build_ground()
	_build_station()
	_build_avatar()
	_build_hud()
	if is_instance_valid(station):
		station.set_observer(avatar, camera)
		station.set_quality_mode(quality_mode)
	_sync_hud()


func _ensure_actions() -> void:
	var mappings := [
		["demo_left", KEY_A], ["demo_left", KEY_LEFT],
		["demo_right", KEY_D], ["demo_right", KEY_RIGHT],
		["demo_fwd", KEY_W], ["demo_fwd", KEY_UP],
		["demo_back", KEY_S], ["demo_back", KEY_DOWN],
		["demo_jump", KEY_SPACE],
		["demo_yaw_l", KEY_Q],
		["demo_yaw_r", KEY_E],
	]
	for pair: Array in mappings:
		var act: String = pair[0]
		if not InputMap.has_action(act):
			InputMap.add_action(act)
		var ev := InputEventKey.new()
		ev.physical_keycode = pair[1]
		InputMap.action_add_event(act, ev)


func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "DemoEnvironment"
	var e := Environment.new()
	var sky := Sky.new()
	var sk := ProceduralSkyMaterial.new()
	sk.sky_top_color = Color(0.19, 0.36, 0.55)
	sk.sky_horizon_color = Color(0.72, 0.83, 0.82)
	sk.ground_horizon_color = Color(0.67, 0.72, 0.64)
	sk.ground_bottom_color = Color(0.17, 0.20, 0.17)
	sky.sky_material = sk
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.92
	e.tonemap_white = 2.0
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.83, 0.92)
	e.ambient_light_energy = 0.68
	# Compatibility depth fog only (never volumetric, never SSAO)
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_begin = 34.0
	e.fog_depth_end = 95.0
	e.fog_depth_curve = 1.0
	e.fog_density = 0.24
	e.fog_sky_affect = 0.0
	e.fog_aerial_perspective = 0.0
	e.fog_sun_scatter = 0.0
	e.fog_height_density = 0.0
	e.ssao_enabled = false
	e.volumetric_fog_enabled = false
	env_resource = e
	world_env.environment = e
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "DemoSun"
	sun.rotation_degrees = Vector3(-44.0, 32.0, 0.0)
	sun.light_energy = 1.32
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 48.0
	add_child(sun)


func _build_ground() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "DemoGroundPlaza"
	ground_body.collision_layer = 1
	ground_body.collision_mask = 6
	add_child(ground_body)

	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(96.0, 1.0, 96.0)
	col.shape = bx
	col.position = Vector3(2.0, -0.5, 2.0)
	ground_body.add_child(col)

	# Outer asphalt apron reusing CC0 scanned asphalt_02-soft
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = load("res://assets/scans/asphalt_02-soft-color.jpg")
	road_mat.normal_enabled = true
	road_mat.normal_texture = load("res://assets/scans/asphalt_02-normal.png")
	road_mat.normal_scale = 0.42
	road_mat.roughness = 0.90
	road_mat.roughness_texture = load("res://assets/scans/asphalt_02-rough.jpg")
	road_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	road_mat.uv1_scale = Vector3(26.0, 26.0, 1.0)
	road_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var road := MeshInstance3D.new()
	road.name = "DemoAsphaltPlane"
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(96.0, 96.0)
	road.mesh = pmesh
	road.position = Vector3(2.0, 0.0, 2.0)
	road.material_override = road_mat
	add_child(road)

	# Paved sidewalk apron framing the police station footprint (4 mm proud, non-colliding skin)
	var pave_mat := StandardMaterial3D.new()
	pave_mat.albedo_texture = load("res://assets/scans/concrete_pavement_02-color.jpg")
	pave_mat.normal_enabled = true
	pave_mat.normal_texture = load("res://assets/scans/concrete_pavement_02-normal.webp")
	pave_mat.normal_scale = 0.36
	pave_mat.roughness = 0.80
	pave_mat.roughness_texture = load("res://assets/scans/concrete_pavement_02-arm.jpg")
	pave_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	pave_mat.albedo_color = Color("#b8c1c1")
	pave_mat.uv1_scale = Vector3(11.0, 8.0, 1.0)
	pave_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var plaza := MeshInstance3D.new()
	plaza.name = "DemoSidewalkPlaza"
	var plaza_mesh := PlaneMesh.new()
	plaza_mesh.size = Vector2(24.0, 18.0)
	plaza.mesh = plaza_mesh
	plaza.position = Vector3(2.0, 0.004, 1.6)
	plaza.material_override = pave_mat
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plaza)

	# Subtle crosswalk lines leading toward front ramp (-0.80, +6.65..+11.5)
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color("#d6e0e6")
	line_mat.roughness = 0.82
	for k in range(5):
		var stripe := MeshInstance3D.new()
		var sm := PlaneMesh.new()
		sm.size = Vector2(0.45, 2.40)
		stripe.mesh = sm
		stripe.position = Vector3(-2.40 + float(k) * 0.80, 0.006, 9.20)
		stripe.material_override = line_mat
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stripe)


func _build_station() -> void:
	station = StationScene.instantiate()
	add_child(station)


func _find_animation(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for child in n.get_children():
		var found := _find_animation(child)
		if found != null:
			return found
	return null


func _build_avatar() -> void:
	avatar = CharacterBody3D.new()
	avatar.name = "Explorer"
	avatar.collision_layer = 2
	avatar.collision_mask = 5
	avatar.floor_snap_length = 0.18
	avatar.floor_max_angle = deg_to_rad(45.0)
	avatar.position = Vector3(-0.80, 0.04, 10.60)
	add_child(avatar)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.23
	cap.height = 1.65
	col.shape = cap
	col.position.y = 0.825
	avatar.add_child(col)

	body_visual = Node3D.new()
	body_visual.name = "ExplorerVisual"
	avatar.add_child(body_visual)

	var packed = load("res://assets/explorer-lod.glb")
	if packed is PackedScene:
		var hero = packed.instantiate()
		body_visual.add_child(hero)
		hero.scale = Vector3.ONE * 0.95
		animation_player = _find_animation(hero)
		_hero_loaded = (
			animation_player != null
			and animation_player.has_animation("Idle")
			and animation_player.has_animation("Walk")
			and animation_player.has_animation("Jog_Fwd")
		)
		if _hero_loaded:
			for nm in ["Idle", "Walk", "Jog_Fwd"]:
				animation_player.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
			animation_player.play("Idle")
		else:
			body_visual.remove_child(hero)
			hero.free()
			animation_player = null
	if not _hero_loaded:
		var torso := MeshInstance3D.new()
		var tm := CapsuleMesh.new()
		tm.radius = 0.23
		tm.height = 0.90
		torso.mesh = tm
		torso.position.y = 0.96
		body_visual.add_child(torso)

	pivot = Node3D.new()
	pivot.position.y = CameraRig.BASE_PIVOT_Y
	avatar.add_child(pivot)

	arm = SpringArm3D.new()
	arm.spring_length = CameraRig.OUTDOOR_SPRING_LENGTH
	arm.collision_mask = 1
	var cam_shape := SphereShape3D.new()
	cam_shape.radius = 0.14
	arm.shape = cam_shape
	pivot.add_child(arm)

	camera = Camera3D.new()
	camera.current = true
	camera.fov = CameraRig.BASE_FOV
	camera.near = 0.08
	camera.far = 110.0
	arm.add_child(camera)
	camera_rig.reset(pivot, arm, camera, yaw, pitch, avatar.position.y, false, body_visual, false)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DemoHUD"
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(14.0, 12.0)
	panel.custom_minimum_size = Vector2(360.0, 68.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.10, 0.14, 0.80)
	style.border_color = Color(0.24, 0.62, 0.80, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)

	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 14)
	hud_label.add_theme_color_override("font_color", Color("#eaf6fa"))
	panel.add_child(hud_label)

	quality_btn = Button.new()
	quality_btn.text = "Calidad: Equilibrado"
	quality_btn.position = Vector2(14.0, 92.0)
	quality_btn.custom_minimum_size = Vector2(180.0, 42.0)
	quality_btn.pressed.connect(cycle_quality)
	layer.add_child(quality_btn)

	jump_btn = Button.new()
	jump_btn.text = "↑ Saltar"
	jump_btn.anchor_left = 1.0
	jump_btn.anchor_right = 1.0
	jump_btn.anchor_top = 1.0
	jump_btn.anchor_bottom = 1.0
	jump_btn.offset_left = -132.0
	jump_btn.offset_right = -20.0
	jump_btn.offset_top = -84.0
	jump_btn.offset_bottom = -24.0
	jump_btn.pressed.connect(jump_now)
	layer.add_child(jump_btn)


func cycle_quality() -> void:
	quality_mode = (quality_mode + 1) % 3
	if is_instance_valid(station):
		station.set_quality_mode(quality_mode)
	if is_instance_valid(quality_btn):
		quality_btn.text = "Calidad: " + _quality_names[quality_mode]
	_sync_hud()


func set_move_input(v: Vector2) -> void:
	_scripted_move = v.limit_length(1.0)
	_using_scripted_move = true


func clear_scripted_move() -> void:
	_scripted_move = Vector2.ZERO
	_using_scripted_move = false


func set_look_angles(p_yaw: float, p_pitch: float) -> void:
	yaw = p_yaw
	pitch = clampf(p_pitch, -0.78, 0.45)
	camera_rig.snap_orientation(pivot, yaw, pitch)


func jump_now() -> void:
	_jump_requested = true


func get_camera_world_position() -> Vector3:
	return camera.global_position if is_instance_valid(camera) else Vector3.ZERO


func _sync_hud() -> void:
	if not is_instance_valid(hud_label) or not is_instance_valid(station) or not is_instance_valid(avatar):
		return
	var z_name: String = station.zone_name(avatar.global_position)
	var f_state := "abierta" if is_instance_valid(station.front_door) and station.front_door.is_open() else "cerrada/mov."
	var s_state := "abierta" if is_instance_valid(station.patrol_door) and station.patrol_door.is_open() else "cerrada/mov."
	var lod_str := "Lejano" if station.lod_far_active else "Cercano"
	hud_label.text = "%s · LOD %s (%d tris)\nPortal frontal: %s · Patrullas: %s\nWASD / táctil mover · Q/E o deslizar mirar · Espacio saltar" % [
		z_name, lod_str, station.selected_triangles, f_state, s_state
	]


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event
		var vp_w: float = get_viewport().get_visible_rect().size.x
		if e.pressed:
			if e.position.x < vp_w * 0.48 and _move_touch_id == -1:
				_move_touch_id = e.index
				_move_origin = e.position
			elif e.position.x >= vp_w * 0.48 and _look_touch_id == -1:
				_look_touch_id = e.index
				_look_prev = e.position
		else:
			if e.index == _move_touch_id:
				_move_touch_id = -1
				move_input = Vector2.ZERO
			elif e.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if d.index == _move_touch_id:
			var delta := (d.position - _move_origin) / 70.0
			move_input = CameraRig.shape_touch_move(delta)
		elif d.index == _look_touch_id:
			var rel := d.position - _look_prev
			_look_prev = d.position
			yaw -= rel.x * 0.0055
			pitch = clampf(pitch - rel.y * 0.0045, -0.78, 0.45)


func _physics_process(dt: float) -> void:
	if Input.is_action_pressed("demo_yaw_l"):
		yaw += 1.65 * dt
	if Input.is_action_pressed("demo_yaw_r"):
		yaw -= 1.65 * dt
	if Input.is_action_just_pressed("demo_jump"):
		_jump_requested = true

	camera_rig.step_orientation(dt, pivot, yaw, pitch)

	var raw_move := _scripted_move if _using_scripted_move else move_input
	if not _using_scripted_move and raw_move.length_squared() < 0.0001:
		var kb := Input.get_vector("demo_left", "demo_right", "demo_fwd", "demo_back")
		raw_move = kb

	var basis_yaw := Basis(Vector3.UP, camera_rig.smoothed_yaw)
	var wish_dir := (basis_yaw * Vector3(raw_move.x, 0.0, raw_move.y))
	wish_dir.y = 0.0
	var speed_cap: float = 3.85 if raw_move.length() > 0.72 else 2.10
	var target_vel := wish_dir * speed_cap

	var prev_pos := avatar.global_position
	avatar.velocity.x = lerpf(avatar.velocity.x, target_vel.x, minf(1.0, dt * 12.0))
	avatar.velocity.z = lerpf(avatar.velocity.z, target_vel.z, minf(1.0, dt * 12.0))
	if not avatar.is_on_floor():
		avatar.velocity.y -= 18.0 * dt
	elif _jump_requested:
		avatar.velocity.y = 5.6
		_jump_requested = false
	else:
		avatar.velocity.y = -0.1

	avatar.move_and_slide()

	var travelled := Vector2(avatar.global_position.x - prev_pos.x, avatar.global_position.z - prev_pos.z)
	_body_speed = travelled.length() / maxf(dt, 0.001)
	var turn_delta := 0.0
	if travelled.length_squared() > 0.00001:
		var desired_yaw := atan2(-travelled.x, -travelled.y)
		turn_delta = angle_difference(body_visual.rotation.y, desired_yaw)
		body_visual.rotation.y = lerp_angle(body_visual.rotation.y, desired_yaw, minf(1.0, dt * 12.0))

	if _hero_loaded and is_instance_valid(animation_player):
		var clip := "Idle" if _body_speed < 0.25 else ("Walk" if _body_speed < 2.55 else "Jog_Fwd")
		if clip != _locomotion_clip:
			animation_player.play(clip, CameraRig.transition_blend(_locomotion_clip, clip))
			_locomotion_clip = clip
		animation_player.speed_scale = CameraRig.clip_speed_scale(_locomotion_clip, _body_speed, avatar.is_on_floor())

	var indoor: bool = station.inside_building(avatar.global_position)
	var compact: bool = station.inside_compact_room(avatar.global_position)
	camera_rig.update_body_feel(dt, body_visual, _body_speed, turn_delta, avatar.velocity.y, avatar.is_on_floor())
	camera_rig.update(dt, pivot, arm, camera, yaw, pitch, avatar.position.y, _body_speed, indoor, compact)

	_hud_timer += dt
	if _hud_timer >= 0.15:
		_hud_timer = 0.0
		_sync_hud()
