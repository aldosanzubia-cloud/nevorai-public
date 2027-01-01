extends Node3D
## Standalone showcase for AuroraPatrolVehicle.
## Redesigned for compact horizontal mobile screens with large grouped tactile
## controls, safe-area adaptation, zero global InputMap mutation on reopen,
## and strict HUD touch isolation from camera orbit.

const PatrolScene = preload("res://scenes/aurora_patrol_vehicle.tscn")
const TouchHUD = preload("res://scripts/aurora_touch_hud.gd")

const VIEW_PRESETS := [
	{"label": "Frontal", "yaw": 2.52, "pitch": -0.24, "dist": 5.4},
	{"label": "Lateral", "yaw": PI * 0.5, "pitch": -0.10, "dist": 5.8},
	{"label": "Trasera", "yaw": 0.62, "pitch": -0.22, "dist": 5.4},
	{"label": "25 m", "yaw": 0.75, "pitch": -0.20, "dist": 25.0},
]
const SPEED_PRESETS: Array[float] = [0.0, 4.5, 11.0, -3.5]
const STEER_PRESETS := [
	{"deg": 0.0, "auto": false, "label": "0°"},
	{"deg": 28.0, "auto": false, "label": "+28°"},
	{"deg": -28.0, "auto": false, "label": "-28°"},
	{"deg": 0.0, "auto": true, "label": "Auto"},
]
const BEACON_CYCLE: Array[int] = [2, 1, 0] # Reducido -> Fijo -> Apagado
const BEACON_NAMES := ["Apagado", "Fijo", "Reducido"]
const QUALITY_NAMES := ["Ahorro", "Equil.", "Alto"]
const VOLUME_NAMES := ["Silencio", "Suave", "Normal"]

var vehicle: Node3D
var camera: Camera3D
var env_resource: Environment
var hud_layer: CanvasLayer
var info_panel: Panel
var telemetry_label: Label

var viewport_size: Vector2 = Vector2(1280.0, 720.0)
var safe_rect: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)

var orbit_yaw: float = 2.52 # Faces the -Z front nose (3/4 right-front)
var orbit_pitch: float = -0.24
var orbit_dist: float = 5.4
var target_pos := Vector3(0.0, 0.72, 0.0)

var view_index: int = 0
var speed_index: int = 0
var steer_index: int = 0

var demo_speed: float = 0.0
var auto_steer: bool = false
var manual_steer_deg: float = 0.0
var auto_steer_phase: float = 0.0
var quality_mode: int = 1
var volume_mode: int = 2
var beacon_mode: int = 2 # Destello reducido by default
var beacons_on: bool = true
var siren_on: bool = false # Off by default

var btn_view: Button
var btn_quality: Button
var btn_speed: Button
var btn_steer: Button
var btn_beacons: Button
var btn_siren: Button
var btn_volume: Button
var tracked_buttons: Array[Button] = []
var held_buttons: Dictionary = {}

var _dragging: bool = false
var _last_touch_pos: Vector2 = Vector2.ZERO
var _touch_id: int = -1
var _hud_timer: float = 0.0
var _btn_style_normal: StyleBoxFlat
var _btn_style_hover: StyleBoxFlat
var _btn_style_pressed: StyleBoxFlat
var _btn_style_active: StyleBoxFlat
var _panel_style: StyleBoxFlat


func _ready() -> void:
	name = "AuroraPatrolDemo"
	_build_environment()
	_build_showroom_ground()
	_build_vehicle()
	_build_camera()
	_build_hud()
	get_viewport().size_changed.connect(update_layout)
	update_layout()
	_apply_camera()
	_sync_button_labels()
	_sync_telemetry()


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
	vehicle.set_beacon_mode(beacon_mode)
	vehicle.enable_siren(siren_on)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "DemoOrbitCamera"
	camera.current = true
	camera.fov = 52.0
	camera.near = 0.08
	camera.far = 140.0
	add_child(camera)


func _make_style(bg: Color, border: Color, radius: int = 10, pad_h: int = 6, pad_v: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _make_btn(btn_name: String, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.clip_text = true
	b.add_theme_color_override("font_color", Color("#eef7fb"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _btn_style_normal)
	b.add_theme_stylebox_override("hover", _btn_style_hover)
	b.add_theme_stylebox_override("pressed", _btn_style_pressed)
	b.pressed.connect(cb)
	hud_layer.add_child(b)
	tracked_buttons.append(b)
	return b


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "PatrolDemoHUD"
	add_child(hud_layer)

	_panel_style = _make_style(Color(0.04, 0.08, 0.12, 0.84), Color(0.28, 0.65, 0.80, 0.72), 10, 8, 4)
	_btn_style_normal = _make_style(Color(0.05, 0.10, 0.15, 0.88), Color(0.35, 0.68, 0.82, 0.78), 10, 6, 4)
	_btn_style_hover = _make_style(Color(0.09, 0.19, 0.27, 0.94), Color(0.50, 0.82, 0.94, 0.92), 10, 6, 4)
	_btn_style_pressed = _make_style(Color(0.13, 0.28, 0.38, 0.96), Color.WHITE, 10, 6, 4)
	_btn_style_active = _make_style(Color(0.07, 0.24, 0.32, 0.92), Color(0.45, 0.86, 0.96, 0.92), 10, 6, 4)

	info_panel = Panel.new()
	info_panel.name = "TelemetryPanel"
	info_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	info_panel.add_theme_stylebox_override("panel", _panel_style)
	hud_layer.add_child(info_panel)

	telemetry_label = Label.new()
	telemetry_label.name = "TelemetryLabel"
	telemetry_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	telemetry_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	telemetry_label.add_theme_color_override("font_color", Color("#edf6fa"))
	telemetry_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	telemetry_label.add_theme_constant_override("shadow_offset_x", 1)
	telemetry_label.add_theme_constant_override("shadow_offset_y", 1)
	info_panel.add_child(telemetry_label)

	btn_view = _make_btn("BtnView", "Vista: Frontal", _cycle_view)
	btn_quality = _make_btn("BtnQuality", "LOD: Equil.", func(): set_demo_quality((quality_mode + 1) % 3))
	btn_speed = _make_btn("BtnSpeed", "Vel: 0 m/s", _cycle_speed)
	btn_steer = _make_btn("BtnSteer", "Giro: 0°", _cycle_steer)
	btn_beacons = _make_btn("BtnBeacons", "Baliza: Reducido", _cycle_beacons)
	btn_siren = _make_btn("BtnSiren", "Sirena: Off", func(): set_demo_siren(not siren_on))
	btn_volume = _make_btn("BtnVolume", "Vol: Normal", func(): set_demo_volume((volume_mode + 2) % 3))


func update_layout() -> void:
	var v: Vector2 = get_viewport().get_visible_rect().size
	var safe := Rect2(Vector2.ZERO, v)
	if OS.get_name() == "Android":
		var a: Rect2i = DisplayServer.get_display_safe_area()
		var w: Vector2i = DisplayServer.window_get_size()
		var p: Vector2i = DisplayServer.window_get_position()
		safe = TouchHUD.safe_area_for_canvas(v, Vector2(w), Rect2(Vector2(a.position - p), Vector2(a.size)))
	apply_layout(v, safe)


func apply_layout(v: Vector2 = Vector2.ZERO, safe: Rect2 = Rect2()) -> void:
	if v.x <= 0.0 or v.y <= 0.0:
		v = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280.0, 720.0)
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		safe = Rect2(Vector2.ZERO, v)
	viewport_size = v
	safe_rect = safe
	if not is_instance_valid(info_panel) or tracked_buttons.size() < 7:
		return

	var pad: float = clampf(roundf(minf(safe.size.x, safe.size.y) * 0.024), 6.0, 14.0)
	var gap: float = clampf(roundf(safe.size.x * 0.011), 6.0, 12.0)
	var btn_h: float = clampf(roundf(safe.size.y * 0.130), 46.0, 90.0)

	# Top row: compact 2-line telemetry panel on left, [Vista, LOD] group on right
	var top_y: float = safe.position.y + pad
	var top_btn_w: float = clampf(floorf((safe.size.x * 0.38 - gap) * 0.5), 104.0, 240.0)
	btn_quality.position = Vector2(safe.end.x - pad - top_btn_w, top_y)
	btn_quality.size = Vector2(top_btn_w, btn_h)
	btn_view.position = Vector2(btn_quality.position.x - gap - top_btn_w, top_y)
	btn_view.size = Vector2(top_btn_w, btn_h)

	var info_x: float = safe.position.x + pad
	var info_max_w: float = btn_view.position.x - gap * 1.5 - info_x
	var info_w: float = clampf(info_max_w, 220.0, 740.0)
	var avail_w: float = maxf(40.0, info_w - 20.0)
	var avail_h: float = maxf(24.0, btn_h - 8.0)
	info_panel.position = Vector2(info_x, top_y)
	info_panel.size = Vector2(info_w, btn_h)
	_fit_telemetry_text(avail_w, avail_h)
	telemetry_label.position = Vector2(10.0, 4.0)
	telemetry_label.size = Vector2(avail_w, avail_h)

	# Bottom dock: 5 large tactile buttons in 2 visual groups [Vel, Giro] | [Baliza, Sirena, Vol]
	var bot_y: float = safe.end.y - pad - btn_h
	var dock_w: float = minf(safe.size.x - 2.0 * pad, maxf(880.0, safe.size.x * 0.88))
	var dock_x: float = safe.position.x + roundf((safe.size.x - dock_w) * 0.5)
	var group_gap: float = roundf(gap * 1.8)
	var bot_btn_w: float = floorf((dock_w - 3.0 * gap - group_gap) / 5.0)
	var bot_buttons: Array[Button] = [btn_speed, btn_steer, btn_beacons, btn_siren, btn_volume]
	var cur_x: float = dock_x
	for i in range(bot_buttons.size()):
		var b: Button = bot_buttons[i]
		b.position = Vector2(cur_x, bot_y)
		b.size = Vector2(bot_btn_w, btn_h)
		cur_x += bot_btn_w + (group_gap if i == 1 else gap)

	_fit_all_text()


func _fit_button_text(btn: Button) -> void:
	if not is_instance_valid(btn) or btn.size.x <= 12.0:
		return
	var font: Font = btn.get_theme_font("font")
	var sb: StyleBox = btn.get_theme_stylebox("normal")
	var pad_x: float = sb.get_content_margin(SIDE_LEFT) + sb.get_content_margin(SIDE_RIGHT) if sb != null else 12.0
	var avail: float = maxf(20.0, btn.size.x - pad_x)
	var target: int = roundi(clampf(btn.size.y * 0.28, 12.0, 24.0))
	var chosen: int = 10
	for fs in range(target, 9, -1):
		if font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= avail:
			chosen = fs
			break
	btn.add_theme_font_size_override("font_size", chosen)


func _fit_telemetry_text(avail_w: float = -1.0, avail_h: float = -1.0) -> void:
	if not is_instance_valid(telemetry_label) or not is_instance_valid(info_panel):
		return
	var w: float = avail_w if avail_w > 0.0 else maxf(40.0, info_panel.size.x - 20.0)
	var h: float = avail_h if avail_h > 0.0 else maxf(24.0, info_panel.size.y - 8.0)
	if w <= 20.0 or h <= 16.0:
		return
	var font: Font = telemetry_label.get_theme_font("font")
	var lines := telemetry_label.text.split("\n")
	var target: int = roundi(clampf(h * 0.34, 10.0, 22.0))
	var chosen: int = 8
	for fs in range(target, 7, -1):
		var total_h: float = font.get_height(fs) * float(lines.size()) + float(maxi(0, lines.size() - 1)) * 2.0
		var fits: bool = total_h <= h
		if fits:
			for line: String in lines:
				if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
					fits = false
					break
		if fits:
			chosen = fs
			break
	telemetry_label.add_theme_font_size_override("font_size", chosen)
	telemetry_label.add_theme_constant_override("line_spacing", 1)
	telemetry_label.size = Vector2(w, h)


func _fit_all_text() -> void:
	for b: Button in tracked_buttons:
		_fit_button_text(b)
	_fit_telemetry_text()


func _sync_button_labels() -> void:
	if is_instance_valid(btn_view):
		btn_view.text = "Vista: " + str(VIEW_PRESETS[view_index].label)
	if is_instance_valid(btn_quality):
		btn_quality.text = "LOD: " + QUALITY_NAMES[quality_mode]
	if is_instance_valid(btn_speed):
		var s_txt := "0" if is_zero_approx(demo_speed) else ("%.1f" % demo_speed if absf(demo_speed - roundf(demo_speed)) > 0.01 else "%.0f" % demo_speed)
		btn_speed.text = "Vel: %s m/s" % s_txt
		btn_speed.add_theme_stylebox_override("normal", _btn_style_active if absf(demo_speed) > 0.01 else _btn_style_normal)
	if is_instance_valid(btn_steer):
		if auto_steer:
			btn_steer.text = "Giro: Auto"
		else:
			btn_steer.text = "Giro: 0°" if is_zero_approx(manual_steer_deg) else "Giro: %+.0f°" % manual_steer_deg
		btn_steer.add_theme_stylebox_override("normal", _btn_style_active if (auto_steer or absf(manual_steer_deg) > 0.1) else _btn_style_normal)
	if is_instance_valid(btn_beacons):
		btn_beacons.text = "Baliza: " + BEACON_NAMES[beacon_mode]
		btn_beacons.add_theme_stylebox_override("normal", _btn_style_active if beacon_mode != 0 else _btn_style_normal)
	if is_instance_valid(btn_siren):
		btn_siren.text = "Sirena: " + ("On" if siren_on else "Off")
		btn_siren.add_theme_stylebox_override("normal", _btn_style_active if siren_on else _btn_style_normal)
	if is_instance_valid(btn_volume):
		btn_volume.text = "Vol: " + VOLUME_NAMES[volume_mode]
		btn_volume.add_theme_stylebox_override("normal", _btn_style_active if volume_mode > 0 else _btn_style_normal)
	_fit_all_text()


func _cycle_view() -> void:
	view_index = (view_index + 1) % VIEW_PRESETS.size()
	var preset: Dictionary = VIEW_PRESETS[view_index]
	set_camera_orbit(float(preset.yaw), float(preset.pitch), float(preset.dist))
	_sync_button_labels()
	_sync_telemetry()


func _cycle_speed() -> void:
	speed_index = (speed_index + 1) % SPEED_PRESETS.size()
	set_demo_speed(SPEED_PRESETS[speed_index])


func _cycle_steer() -> void:
	steer_index = (steer_index + 1) % STEER_PRESETS.size()
	var preset: Dictionary = STEER_PRESETS[steer_index]
	set_demo_steer(float(preset.deg), bool(preset.auto))


func _cycle_beacons() -> void:
	var idx: int = BEACON_CYCLE.find(beacon_mode)
	var next_mode: int = BEACON_CYCLE[(idx + 1) % BEACON_CYCLE.size()]
	set_demo_beacon_mode(next_mode)


func set_camera_orbit(p_yaw: float, p_pitch: float, p_dist: float) -> void:
	orbit_yaw = p_yaw
	orbit_pitch = clampf(p_pitch, -0.78, -0.04)
	orbit_dist = clampf(p_dist, 3.2, 28.0)
	_apply_camera()


func set_demo_speed(v: float) -> void:
	demo_speed = clampf(v, -12.0, 20.0) if is_finite(v) else 0.0
	for i in range(SPEED_PRESETS.size()):
		if is_equal_approx(SPEED_PRESETS[i], demo_speed):
			speed_index = i
			break
	_sync_button_labels()
	_sync_telemetry()


func set_demo_steer(deg_: float, p_auto: bool) -> void:
	auto_steer = p_auto
	manual_steer_deg = clampf(deg_, -28.0, 28.0) if is_finite(deg_) else 0.0
	for i in range(STEER_PRESETS.size()):
		if bool(STEER_PRESETS[i].auto) == auto_steer and (auto_steer or is_equal_approx(float(STEER_PRESETS[i].deg), manual_steer_deg)):
			steer_index = i
			break
	if not auto_steer and is_instance_valid(vehicle):
		vehicle.set_steering(deg_to_rad(manual_steer_deg))
	_sync_button_labels()
	_sync_telemetry()


func set_demo_beacon_mode(mode: int) -> void:
	var valid: int = mode if (mode >= 0 and mode <= 2) else 0
	beacon_mode = valid
	beacons_on = (beacon_mode != 0)
	if beacon_mode == 0:
		siren_on = false
	if is_instance_valid(vehicle):
		vehicle.set_beacon_mode(beacon_mode)
	_sync_button_labels()
	_sync_telemetry()


func set_demo_beacons(on: bool) -> void:
	set_demo_beacon_mode(2 if on else 0)


func set_demo_siren(on: bool) -> void:
	siren_on = on and (beacon_mode != 0)
	if is_instance_valid(vehicle):
		vehicle.enable_siren(siren_on)
	_sync_button_labels()
	_sync_telemetry()


func set_demo_volume(mode: int) -> void:
	volume_mode = clampi(mode, 0, 2)
	if is_instance_valid(vehicle):
		vehicle.set_volume_mode(volume_mode)
	_sync_button_labels()
	_sync_telemetry()


func set_demo_quality(mode: int) -> void:
	quality_mode = clampi(mode, 0, 2)
	if is_instance_valid(vehicle) and is_instance_valid(camera):
		vehicle.update_lod(camera.global_position, Vector3(INF, INF, INF), quality_mode)
	_sync_button_labels()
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
	var lod_str := "Lejos" if vehicle.far_active else "Cerca"
	var s_str := "Activa" if vehicle.siren_active else ("Espera" if siren_on and beacon_mode != 0 else "Off")
	telemetry_label.text = (
		"Patrulla P-01 · %d tri (%s, %.1f m)\n"
		+ "Vel %.1f m/s · Giro %+.0f° · Baliza %s · Sirena %s"
	) % [
		vehicle.selected_triangles, lod_str, dist,
		demo_speed, rad_to_deg(vehicle.steer_angle), BEACON_NAMES[beacon_mode], s_str,
	]
	_fit_telemetry_text()


func button_at(pos: Vector2) -> Button:
	for b: Button in tracked_buttons:
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return b
	return null


func is_ui_hit(pos: Vector2) -> bool:
	if button_at(pos) != null:
		return true
	if is_instance_valid(info_panel) and info_panel.is_visible_in_tree() and info_panel.get_global_rect().has_point(pos):
		return true
	return false


func handle_touch_button(event: InputEventScreenTouch) -> bool:
	if event.pressed:
		if held_buttons.has(event.index):
			return true
		var b := button_at(event.position)
		if b == null:
			return false
		held_buttons[event.index] = b
		return true
	if held_buttons.has(event.index):
		var b: Button = held_buttons[event.index]
		held_buttons.erase(event.index)
		if not event.canceled and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):
			b.pressed.emit()
		return true
	return false


func clear_touch() -> void:
	held_buttons.clear()
	_touch_id = -1
	_dragging = false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		clear_touch()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event
		if e.canceled:
			clear_touch()
			return
		if handle_touch_button(e):
			get_viewport().set_input_as_handled()
			return
		if e.pressed:
			if not e.position.is_finite() or not safe_rect.has_point(e.position) or is_ui_hit(e.position):
				return
			if _touch_id == -1:
				_touch_id = e.index
				_dragging = true
				_last_touch_pos = e.position
		elif e.index == _touch_id:
			_touch_id = -1
			_dragging = false
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if held_buttons.has(d.index) or not d.position.is_finite():
			return
		if d.index == _touch_id and _dragging:
			var rel: Vector2 = d.position - _last_touch_pos
			_last_touch_pos = d.position
			orbit_yaw -= rel.x * 0.008
			orbit_pitch = clampf(orbit_pitch - rel.y * 0.006, -0.78, -0.04)
			_apply_camera()
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var mb: InputEventMouseButton = event
		if mb.pressed and not is_ui_hit(mb.position):
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				set_camera_orbit(orbit_yaw, orbit_pitch, orbit_dist - 1.1)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				set_camera_orbit(orbit_yaw, orbit_pitch, orbit_dist + 1.1)
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var mm: InputEventMouseMotion = event
		if (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 and not is_ui_hit(mm.position):
			orbit_yaw -= mm.relative.x * 0.006
			orbit_pitch = clampf(orbit_pitch - mm.relative.y * 0.005, -0.78, -0.04)
			_apply_camera()


func _physics_process(dt: float) -> void:
	var moved := false
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		orbit_yaw += 1.4 * dt
		moved = true
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		orbit_yaw -= 1.4 * dt
		moved = true
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		orbit_dist = maxf(3.2, orbit_dist - 8.0 * dt)
		moved = true
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		orbit_dist = minf(28.0, orbit_dist + 8.0 * dt)
		moved = true
	if Input.is_physical_key_pressed(KEY_E):
		orbit_pitch = clampf(orbit_pitch - 0.8 * dt, -0.78, -0.04)
		moved = true
	if Input.is_physical_key_pressed(KEY_Q):
		orbit_pitch = clampf(orbit_pitch + 0.8 * dt, -0.78, -0.04)
		moved = true
	if moved:
		_apply_camera()

	if auto_steer and is_instance_valid(vehicle):
		auto_steer_phase = fposmod(auto_steer_phase + dt * 1.4, TAU)
		vehicle.set_steering(sin(auto_steer_phase) * deg_to_rad(28.0))

	if is_instance_valid(vehicle):
		vehicle.set_motion(demo_speed, dt)
		vehicle.update_lod(camera.global_position, Vector3(INF, INF, INF), quality_mode)

	_hud_timer += dt
	if _hud_timer >= 0.12:
		_hud_timer = 0.0
		_sync_telemetry()
