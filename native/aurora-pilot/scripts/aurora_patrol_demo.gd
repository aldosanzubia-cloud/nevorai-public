extends Node3D
## Standalone showcase for AuroraPatrolVehicle.
## Lets reviewers inspect geometry, 4-wheel rolling & front steering, 2-level
## camera-distance LOD with hysteresis, emissive beacons, and optional siren
## controls without connecting the vehicle to the main Aurora map.

const PatrolScene = preload("res://scenes/aurora_patrol_vehicle.tscn")

var vehicle: Node3D
var camera: Camera3D
var env_resource: Environment
var hud_layer: CanvasLayer
var telemetry_label: Label

var orbit_yaw: float = 2.52 # Faces the -Z front nose (3/4 right-front)
var orbit_pitch: float = -0.24
var orbit_dist: float = 5.4
var target_pos := Vector3(0.0, 0.72, 0.0)

var demo_speed: float = 0.0
var auto_steer: bool = false
var manual_steer_deg: float = 0.0
var auto_steer_phase: float = 0.0
var quality_mode: int = 1
var volume_mode: int = 2
var beacons_on: bool = false
var siren_on: bool = false

var _dragging: bool = false
var _last_touch_pos: Vector2 = Vector2.ZERO
var _touch_id: int = -1
var _hud_timer: float = 0.0
var _quality_names := ["Ahorro", "Equilibrado", "Alto"]
var _volume_names := ["Silencio", "Suave", "Normal"]

var _btn_beacons: Button
var _btn_siren: Button
var _btn_volume: Button
var _btn_quality: Button
var _btn_steer_auto: Button


func _ready() -> void:
	name = "AuroraPatrolDemo"
	_ensure_actions()
	_build_environment()
	_build_showroom_ground()
	_build_vehicle()
	_build_camera()
	_build_hud()
	_apply_camera()
	_sync_telemetry()


func _ensure_actions() -> void:
	var mappings := [
		["patrol_left", KEY_A], ["patrol_left", KEY_LEFT],
		["patrol_right", KEY_D], ["patrol_right", KEY_RIGHT],
		["patrol_in", KEY_W], ["patrol_in", KEY_UP],
		["patrol_out", KEY_S], ["patrol_out", KEY_DOWN],
		["patrol_up", KEY_E], ["patrol_down", KEY_Q],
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
	world_env.name = "PatrolDemoEnv"
	var e := Environment.new()
	var sky := Sky.new()
	var sk := ProceduralSkyMaterial.new()
	sk.sky_top_color = Color(0.20, 0.36, 0.54)
	sk.sky_horizon_color = Color(0.72, 0.83, 0.84)
	sk.ground_horizon_color = Color(0.62, 0.68, 0.66)
	sk.ground_bottom_color = Color(0.18, 0.22, 0.22)
	sky.sky_material = sk
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.94
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.85, 0.93)
	e.ambient_light_energy = 0.78
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_begin = 36.0
	e.fog_depth_end = 95.0
	e.fog_density = 0.22
	e.ssao_enabled = false
	e.volumetric_fog_enabled = false
	env_resource = e
	world_env.environment = e
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "DemoSun"
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.shadow_enabled = false
	add_child(sun)


func _build_showroom_ground() -> void:
	# Reuses only CC0 1.0 Poly Haven scans already bundled in res://assets/scans/
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = load("res://assets/scans/asphalt_02-soft-color.jpg")
	road_mat.normal_enabled = true
	road_mat.normal_texture = load("res://assets/scans/asphalt_02-normal.png")
	road_mat.normal_scale = 0.42
	road_mat.roughness = 0.90
	road_mat.roughness_texture = load("res://assets/scans/asphalt_02-rough.jpg")
	road_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	road_mat.uv1_scale = Vector3(24.0, 24.0, 1.0)
	road_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var road := MeshInstance3D.new()
	road.name = "ShowroomAsphalt"
	var rm := PlaneMesh.new()
	rm.size = Vector2(90.0, 90.0)
	road.mesh = rm
	road.material_override = road_mat
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)

	var pave_mat := StandardMaterial3D.new()
	pave_mat.albedo_texture = load("res://assets/scans/concrete_pavement_02-color.jpg")
	pave_mat.normal_enabled = true
	pave_mat.normal_texture = load("res://assets/scans/concrete_pavement_02-normal.webp")
	pave_mat.normal_scale = 0.35
	pave_mat.roughness = 0.82
	pave_mat.roughness_texture = load("res://assets/scans/concrete_pavement_02-arm.jpg")
	pave_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	pave_mat.albedo_color = Color("#b2bcc0")
	pave_mat.uv1_scale = Vector3(5.0, 7.0, 1.0)
	pave_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var pad := MeshInstance3D.new()
	pad.name = "ShowroomBayPad"
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.4, 9.2)
	pad.mesh = pm
	pad.position = Vector3(0.0, 0.004, 0.0)
	pad.material_override = pave_mat
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad)

	# Marked bay border stripes
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color("#2f93c4")
	line_mat.roughness = 0.72
	for side: float in [-1.0, 1.0]:
		var stripe := MeshInstance3D.new()
		var sm := PlaneMesh.new()
		sm.size = Vector2(0.08, 5.4)
		stripe.mesh = sm
		stripe.position = Vector3(side * 1.15, 0.007, 0.0)
		stripe.material_override = line_mat
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stripe)

	# Soft non-shadow ground contact darkening mat beneath chassis (zero dynamic lights)
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.05, 0.08, 0.11, 0.42)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ao := MeshInstance3D.new()
	ao.name = "GroundContactShade"
	var am := PlaneMesh.new()
	am.size = Vector2(2.05, 4.75)
	ao.mesh = am
	ao.position = Vector3(0.0, 0.009, 0.0)
	ao.material_override = shadow_mat
	ao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ao)

	var bay_lbl := Label3D.new()
	bay_lbl.name = "BayMarkingLabel"
	bay_lbl.text = "POLICÍA DE AURORA · DEMO P-01"
	bay_lbl.position = Vector3(0.0, 0.012, 3.05)
	bay_lbl.rotation.x = -PI * 0.5
	bay_lbl.font_size = 44
	bay_lbl.pixel_size = 0.0042
	bay_lbl.modulate = Color("#182936")
	bay_lbl.outline_size = 2
	bay_lbl.outline_modulate = Color("#d8e6ee")
	bay_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	bay_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bay_lbl)


func _build_vehicle() -> void:
	vehicle = PatrolScene.instantiate()
	add_child(vehicle)
	vehicle.configure_audio(null)
	vehicle.set_volume_mode(volume_mode)
	vehicle.enable_siren(siren_on)
	vehicle.set_emergency_active(beacons_on)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DemoOrbitCamera"
	camera.current = true
	camera.fov = 52.0
	camera.near = 0.08
	camera.far = 140.0
	add_child(camera)


func _make_btn(parent: Node, txt: String, cb: Callable, min_w: float = 82.0) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(min_w, 36.0)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "PatrolDemoHUD"
	add_child(hud_layer)

	var info_panel := PanelContainer.new()
	info_panel.position = Vector2(14.0, 12.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.11, 0.16, 0.84)
	style.border_color = Color(0.24, 0.62, 0.80, 0.78)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	info_panel.add_theme_stylebox_override("panel", style)
	hud_layer.add_child(info_panel)

	telemetry_label = Label.new()
	telemetry_label.add_theme_font_size_override("font_size", 13)
	telemetry_label.add_theme_color_override("font_color", Color("#edf6fa"))
	info_panel.add_child(telemetry_label)

	var ctrl_panel := PanelContainer.new()
	ctrl_panel.anchor_left = 0.0
	ctrl_panel.anchor_right = 1.0
	ctrl_panel.anchor_top = 1.0
	ctrl_panel.anchor_bottom = 1.0
	ctrl_panel.offset_left = 14.0
	ctrl_panel.offset_right = -14.0
	ctrl_panel.offset_top = -132.0
	ctrl_panel.offset_bottom = -12.0
	ctrl_panel.add_theme_stylebox_override("panel", style)
	hud_layer.add_child(ctrl_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	ctrl_panel.add_child(vbox)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	vbox.add_child(row1)
	_make_btn(row1, "Frontal 3/4", func(): set_camera_orbit(2.52, -0.24, 5.4), 104.0)
	_make_btn(row1, "Lateral", func(): set_camera_orbit(PI * 0.5, -0.10, 5.8), 80.0)
	_make_btn(row1, "Trasera", func(): set_camera_orbit(0.62, -0.22, 5.4), 80.0)
	_make_btn(row1, "LOD 25 m", func(): set_camera_orbit(0.75, -0.20, 25.0), 96.0)
	_btn_beacons = _make_btn(row1, "Balizas: OFF", func(): set_demo_beacons(not beacons_on), 116.0)
	_btn_siren = _make_btn(row1, "Sirena: OFF", func(): set_demo_siren(not siren_on), 112.0)
	_btn_volume = _make_btn(row1, "Vol: Normal", func(): set_demo_volume((volume_mode + 1) % 3), 116.0)
	_btn_quality = _make_btn(row1, "LOD: Equilibrado", func(): set_demo_quality((quality_mode + 1) % 3), 138.0)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	vbox.add_child(row2)
	var lbl_spd := Label.new()
	lbl_spd.text = "Vel.:"
	row2.add_child(lbl_spd)
	_make_btn(row2, "0 m/s", func(): set_demo_speed(0.0), 70.0)
	_make_btn(row2, "4.5 m/s", func(): set_demo_speed(4.5), 78.0)
	_make_btn(row2, "11 m/s", func(): set_demo_speed(11.0), 76.0)
	_make_btn(row2, "-3.5 m/s", func(): set_demo_speed(-3.5), 86.0)
	var lbl_dir := Label.new()
	lbl_dir.text = "  Giro:"
	row2.add_child(lbl_dir)
	_make_btn(row2, "-26°", func(): set_demo_steer(-26.0, false), 66.0)
	_make_btn(row2, "0°", func(): set_demo_steer(0.0, false), 56.0)
	_make_btn(row2, "+26°", func(): set_demo_steer(26.0, false), 66.0)
	_btn_steer_auto = _make_btn(row2, "Auto: OFF", func(): set_demo_steer(0.0, not auto_steer), 100.0)


func set_camera_orbit(p_yaw: float, p_pitch: float, p_dist: float) -> void:
	orbit_yaw = p_yaw
	orbit_pitch = clampf(p_pitch, -0.78, -0.04)
	orbit_dist = clampf(p_dist, 3.2, 28.0)
	_apply_camera()


func set_demo_speed(v: float) -> void:
	demo_speed = clampf(v, -12.0, 20.0)
	_sync_telemetry()


func set_demo_steer(deg_: float, p_auto: bool) -> void:
	auto_steer = p_auto
	manual_steer_deg = clampf(deg_, -28.0, 28.0)
	if not auto_steer and is_instance_valid(vehicle):
		vehicle.set_steering(deg_to_rad(manual_steer_deg))
	if is_instance_valid(_btn_steer_auto):
		_btn_steer_auto.text = "Auto: " + ("ON" if auto_steer else "OFF")
	_sync_telemetry()


func set_demo_beacons(on: bool) -> void:
	beacons_on = on
	if is_instance_valid(vehicle):
		vehicle.set_emergency_active(beacons_on)
	if is_instance_valid(_btn_beacons):
		_btn_beacons.text = "Balizas: " + ("ON" if beacons_on else "OFF")
	_sync_telemetry()


func set_demo_siren(on: bool) -> void:
	siren_on = on
	if is_instance_valid(vehicle):
		vehicle.enable_siren(siren_on)
	if is_instance_valid(_btn_siren):
		_btn_siren.text = "Sirena: " + ("ON" if siren_on else "OFF")
	_sync_telemetry()


func set_demo_volume(mode: int) -> void:
	volume_mode = clampi(mode, 0, 2)
	if is_instance_valid(vehicle):
		vehicle.set_volume_mode(volume_mode)
	if is_instance_valid(_btn_volume):
		_btn_volume.text = "Vol: " + _volume_names[volume_mode]
	_sync_telemetry()


func set_demo_quality(mode: int) -> void:
	quality_mode = clampi(mode, 0, 2)
	if is_instance_valid(vehicle) and is_instance_valid(camera):
		vehicle.update_lod(camera.global_position, Vector3(INF, INF, INF), quality_mode)
	if is_instance_valid(_btn_quality):
		_btn_quality.text = "LOD: " + _quality_names[quality_mode]
	_sync_telemetry()


func _apply_camera() -> void:
	if not is_instance_valid(camera):
		return
	var offset := Vector3(
		sin(orbit_yaw) * cos(orbit_pitch),
		-sin(orbit_pitch),
		cos(orbit_yaw) * cos(orbit_pitch)
	) * orbit_dist
	camera.look_at_from_position(target_pos + offset, target_pos, Vector3.UP)
	if is_instance_valid(vehicle):
		vehicle.update_lod(camera.global_position, Vector3(INF, INF, INF), quality_mode)


func _sync_telemetry() -> void:
	if not is_instance_valid(telemetry_label) or not is_instance_valid(vehicle) or not is_instance_valid(camera):
		return
	var dist: float = vehicle.global_position.distance_to(camera.global_position)
	var lod_str := "Lejano" if vehicle.far_active else "Cercano"
	var s_str := "activa" if vehicle.siren_active else ("armada (sin vel.)" if siren_on and beacons_on else "inactiva")
	telemetry_label.text = (
		"PATRULLA DE AURORA · Demo independiente (sin conexión al mapa)\n"
		+ "Triángulos: %d activos (cerca %d / lejos %d) · %d superficies · %d materiales · 0 luces extra\n"
		+ "Cámara: %.1f m · LOD: %s (%s) · Vel.: %.1f m/s · Giro: %.0f° · Sirena: %s"
	) % [
		vehicle.selected_triangles, vehicle.triangle_count, vehicle.far_triangles,
		vehicle.surface_count, vehicle.material_count, dist, lod_str, _quality_names[quality_mode],
		demo_speed, rad_to_deg(vehicle.steer_angle), s_str
	]


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event
		if e.pressed and _touch_id == -1 and e.position.y < get_viewport().get_visible_rect().size.y - 140.0:
			_touch_id = e.index
			_dragging = true
			_last_touch_pos = e.position
		elif not e.pressed and e.index == _touch_id:
			_touch_id = -1
			_dragging = false
	elif event is InputEventScreenDrag and event.index == _touch_id and _dragging:
		var rel: Vector2 = event.position - _last_touch_pos
		_last_touch_pos = event.position
		orbit_yaw -= rel.x * 0.008
		orbit_pitch = clampf(orbit_pitch - rel.y * 0.006, -0.78, -0.04)
		_apply_camera()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_camera_orbit(orbit_yaw, orbit_pitch, orbit_dist - 1.1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_camera_orbit(orbit_yaw, orbit_pitch, orbit_dist + 1.1)


func _physics_process(dt: float) -> void:
	var moved := false
	if Input.is_action_pressed("patrol_left"):
		orbit_yaw += 1.4 * dt
		moved = true
	if Input.is_action_pressed("patrol_right"):
		orbit_yaw -= 1.4 * dt
		moved = true
	if Input.is_action_pressed("patrol_in"):
		orbit_dist = maxf(3.2, orbit_dist - 8.0 * dt)
		moved = true
	if Input.is_action_pressed("patrol_out"):
		orbit_dist = minf(28.0, orbit_dist + 8.0 * dt)
		moved = true
	if Input.is_action_pressed("patrol_up"):
		orbit_pitch = clampf(orbit_pitch - 0.8 * dt, -0.78, -0.04)
		moved = true
	if Input.is_action_pressed("patrol_down"):
		orbit_pitch = clampf(orbit_pitch + 0.8 * dt, -0.78, -0.04)
		moved = true
	if moved:
		_apply_camera()

	if auto_steer and is_instance_valid(vehicle):
		auto_steer_phase = fposmod(auto_steer_phase + dt * 1.4, TAU)
		vehicle.set_steering(sin(auto_steer_phase) * deg_to_rad(26.0))

	if is_instance_valid(vehicle):
		vehicle.set_motion(demo_speed, dt)
		vehicle.update_lod(camera.global_position, Vector3(INF, INF, INF), quality_mode)

	_hud_timer += dt
	if _hud_timer >= 0.12:
		_hud_timer = 0.0
		_sync_telemetry()
