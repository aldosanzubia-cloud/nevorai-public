extends Node3D
signal return_to_aurora_requested
var hosted_mode:=false
var host_transitioning:=false
var host_input_locked:=false
## Standalone playable showcase for the «Velo Gris» action encounter.
## Reuses V55 explorer rig (local loop copies only, never mutates shared imports)
## and AuroraCameraRig with SpringArm3D collision. Zero InputMap mutations,
## zero edits to main.gd, zero save writes, full focus/pause freeze, and clean
## separation between standalone reset_demo() and external activation.

const CameraRig = preload("res://scripts/aurora_camera_rig.gd")
const EncounterScene = preload("res://scenes/aurora_grey_veil_encounter.tscn")
const GreyVeilHUD = preload("res://scripts/aurora_grey_veil_hud.gd")

var encounter: Node3D
var avatar: CharacterBody3D
var body_visual: Node3D
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var animation_player: AnimationPlayer
var hud_layer: CanvasLayer
var hud: Control
var env_resource: Environment

var camera_rig = CameraRig.new()
var yaw: float = 0.0
var pitch: float = -0.22

var move_id: int = -1
var look_id: int = -1
var touch_origin: Vector2 = Vector2.ZERO
var look_previous: Vector2 = Vector2.ZERO
var touch_move: Vector2 = Vector2.ZERO

var input_paused: bool = false
var _window_unfocused: bool = false
var _app_paused: bool = false
var _tree_paused: bool = false

var _pulse_key_held: bool = false
var _shield_key_held: bool = false
var _dash_key_held: bool = false
var _restart_key_held: bool = false
var _hud_timer: float = 0.0


func _ready() -> void:
	name = "AuroraGreyVeilDemo"
	_build_environment()
	encounter = EncounterScene.instantiate()
	add_child(encounter)
	_build_avatar()
	_build_hud()
	encounter.player_ref = avatar
	reset_demo()


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "GreyVeilDemoEnv"
	var e := Environment.new()
	var sky := Sky.new()
	var sk := ProceduralSkyMaterial.new()
	sk.sky_top_color = Color(0.18, 0.31, 0.46)
	sk.sky_horizon_color = Color(0.68, 0.78, 0.80)
	sk.ground_horizon_color = Color(0.56, 0.62, 0.60)
	sk.ground_bottom_color = Color(0.16, 0.20, 0.22)
	sky.sky_material = sk
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.90
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.76, 0.84, 0.90)
	e.ambient_light_energy = 0.68
	e.ssao_enabled = false
	e.volumetric_fog_enabled = false
	env_resource = e
	we.environment = e
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "EncounterSun"
	sun.rotation_degrees = Vector3(-44.0, -32.0, 0.0)
	sun.light_energy = 1.08
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.shadow_enabled = false
	add_child(sun)


func _find_animation(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var res := _find_animation(child)
		if res != null:
			return res
	return null


func _ensure_local_loops(anim: AnimationPlayer) -> void:
	if not is_instance_valid(anim):
		return
	var src := anim.get_animation_library("")
	if src == null:
		return
	var needs_copy := false
	for clip: String in ["Idle", "Walk", "Jog_Fwd"]:
		if anim.has_animation(clip) and anim.get_animation(clip).loop_mode != Animation.LOOP_LINEAR:
			needs_copy = true
	if not needs_copy:
		return
	var local := AnimationLibrary.new()
	for clip: String in src.get_animation_list():
		var a := src.get_animation(clip)
		if clip in ["Idle", "Walk", "Jog_Fwd"] and a.loop_mode != Animation.LOOP_LINEAR:
			a = a.duplicate() as Animation
			a.loop_mode = Animation.LOOP_LINEAR
		local.add_animation(clip, a)
	anim.remove_animation_library("")
	anim.add_animation_library("", local)


func _build_avatar() -> void:
	avatar = CharacterBody3D.new()
	avatar.name = "Explorer"
	avatar.collision_layer = 2
	avatar.collision_mask = 5
	avatar.floor_snap_length = 0.20
	avatar.floor_max_angle = deg_to_rad(45.0)
	avatar.position = encounter.PLAYER_SPAWN
	add_child(avatar)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.65
	col.shape = cap
	col.position.y = 0.825
	avatar.add_child(col)

	body_visual = Node3D.new()
	avatar.add_child(body_visual)
	var hero := preload("res://assets/explorer-lod.glb").instantiate()
	hero.scale = Vector3.ONE * 0.96
	body_visual.add_child(hero)
	animation_player = _find_animation(hero)
	_ensure_local_loops(animation_player)
	if is_instance_valid(animation_player) and animation_player.has_animation("Idle"):
		animation_player.play("Idle")

	pivot = Node3D.new()
	pivot.position.y = 1.26
	avatar.add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = 4.4
	arm.collision_mask = 1
	var cam_sh := SphereShape3D.new()
	cam_sh.radius = 0.14
	arm.shape = cam_sh
	pivot.add_child(arm)

	camera = Camera3D.new()
	camera.current = true
	camera.fov = 64.0
	camera.near = 0.08
	camera.far = 96.0
	arm.add_child(camera)
	camera_rig.reset(pivot, arm, camera, yaw, pitch, avatar.position.y, false, body_visual)


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "GreyVeilHUDLayer"
	add_child(hud_layer)
	hud = GreyVeilHUD.new()
	hud.hosted_mode=hosted_mode
	hud_layer.add_child(hud)
	hud.pulse_pressed.connect(_trigger_pulse)
	hud.shield_pressed.connect(func():
		if _is_paused():
			return
		encounter.cast_arcane_shield()
		hud.apply_snapshot(encounter.get_hud_snapshot())
	)
	hud.dash_pressed.connect(_trigger_dash)
	hud.sound_pressed.connect(func():
		if _is_paused():
			return
		if is_instance_valid(encounter.audio):
			encounter.audio.cycle_sound_mode()
		hud.apply_snapshot(encounter.get_hud_snapshot())
	)
	hud.accept_pressed.connect(func():
		if _is_paused():
			return
		clear_touch()
		encounter.accept_invitation()
		hud.apply_snapshot(encounter.get_hud_snapshot())
	)
	hud.decline_pressed.connect(func():
		if _is_paused():
			return
		clear_touch()
		encounter.cancel_encounter("invitation_declined")
		hud.apply_snapshot(encounter.get_hud_snapshot())
	)
	hud.exit_pressed.connect(func():
		if _is_paused():
			return
		clear_touch()
		encounter.cancel_encounter("player_exited")
		hud.apply_snapshot(encounter.get_hud_snapshot())
	)
	hud.free_play_pressed.connect(func():
		if _is_paused():
			return
		clear_touch()
		encounter.return_to_free_play()
		hud.apply_snapshot(encounter.get_hud_snapshot())
	)
	if hosted_mode:
		hud.return_aurora_pressed.connect(func():
			if _is_paused() or host_transitioning or host_input_locked:return
			host_transitioning=true
			clear_touch()
			return_to_aurora_requested.emit()
		)
	hud.restart_pressed.connect(func():
		if _is_paused():
			return
		reset_demo()
	)
	encounter.phase_changed.connect(func(_p: String):
		if is_instance_valid(hud) and is_instance_valid(encounter):
			hud.apply_snapshot(encounter.get_hud_snapshot())
	)
	encounter.encounter_cancelled.connect(func(_reason: String):
		clear_touch()
		if is_instance_valid(hud) and is_instance_valid(encounter):
			hud.apply_snapshot(encounter.get_hud_snapshot())
	)
	get_viewport().size_changed.connect(clear_touch)


func reset_demo() -> void:
	## Standalone demo reset only: repositions demo avatar & camera and resets encounter state.
	## External integrations should call encounter.activate_external(avatar) instead.
	clear_touch()
	if is_instance_valid(encounter):
		encounter.reset_encounter_state()
	if is_instance_valid(avatar) and is_instance_valid(encounter):
		avatar.global_position = encounter.to_global(encounter.PLAYER_SPAWN)
		avatar.velocity = Vector3.ZERO
	yaw = 0.0
	pitch = -0.22
	if is_instance_valid(avatar):
		camera_rig.reset(pivot, arm, camera, yaw, pitch, avatar.position.y, false, body_visual)
	if is_instance_valid(hud) and is_instance_valid(encounter):
		hud.apply_snapshot(encounter.get_hud_snapshot())


func _is_paused() -> bool:
	var tree_p: bool = _tree_paused or (is_inside_tree() and get_tree() != null and get_tree().paused)
	input_paused = _window_unfocused or _app_paused or tree_p
	if is_instance_valid(encounter):
		return input_paused or encounter.is_simulation_paused()
	return input_paused


func _sync_pause_state() -> void:
	var tree_p: bool = _tree_paused or (is_inside_tree() and get_tree() != null and get_tree().paused)
	input_paused = _window_unfocused or _app_paused or tree_p
	if is_instance_valid(encounter):
		encounter.set_simulation_paused(input_paused)
	if input_paused:
		clear_touch()
		_pulse_key_held = false
		_shield_key_held = false
		_dash_key_held = false
		_restart_key_held = false
		if is_instance_valid(avatar):
			avatar.velocity = Vector3.ZERO
		if is_instance_valid(animation_player):
			animation_player.speed_scale = 0.0
	if is_instance_valid(hud) and is_instance_valid(encounter):
		hud.apply_snapshot(encounter.get_hud_snapshot())


func _facing_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()


func _current_move_world() -> Vector3:
	var intent := touch_move
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		intent.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		intent.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		intent.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		intent.y += 1.0
	intent = intent.limit_length()
	return Vector3(intent.x, 0.0, intent.y).rotated(Vector3.UP, camera_rig.smoothed_yaw)


func _trigger_pulse() -> void:
	if _is_paused():
		return
	encounter.cast_energy_pulse(_facing_forward())
	hud.apply_snapshot(encounter.get_hud_snapshot())


func _trigger_dash() -> void:
	if _is_paused():
		return
	var move_dir := _current_move_world()
	encounter.cast_dash(move_dir, _facing_forward())
	hud.apply_snapshot(encounter.get_hud_snapshot())


func clear_touch() -> void:
	move_id = -1
	look_id = -1
	touch_move = Vector2.ZERO
	look_previous = Vector2.ZERO
	if is_instance_valid(hud):
		hud.clear_actions()
		hud.set_joystick(false)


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
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_window_unfocused = false
		_sync_pause_state()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = false
		_sync_pause_state()
	elif what == NOTIFICATION_UNPAUSED:
		_tree_paused = false
		_sync_pause_state()


func _input(event: InputEvent) -> void:
	if not is_instance_valid(hud):
		return
	if host_transitioning or host_input_locked:
		get_viewport().set_input_as_handled()
		return
	if _is_paused():
		clear_touch()
		return
	var rect: Rect2 = hud.safe_rect
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event
		if e.canceled:
			clear_touch()
			return
		if hud.handle_touch_button(e):
			get_viewport().set_input_as_handled()
			return
		if e.pressed:
			if not e.position.is_finite() or not rect.has_point(e.position) or hud.is_ui_hit(e.position):
				return
			if e.position.x < rect.position.x + rect.size.x * 0.45 and e.position.y > rect.position.y + rect.size.y * 0.36 and move_id < 0:
				move_id = e.index
				touch_origin = e.position
				hud.set_joystick(true, touch_origin)
			elif look_id < 0:
				look_id = e.index
				look_previous = e.position
		elif e.index == move_id:
			move_id = -1
			touch_move = Vector2.ZERO
			hud.set_joystick(false)
		elif e.index == look_id:
			look_id = -1
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if hud.held_buttons.has(d.index) or not d.position.is_finite():
			return
		if d.index == move_id:
			var radius: float = maxf(24.0, hud.joystick_radius)
			touch_move = CameraRig.shape_touch_move((d.position - touch_origin) / radius)
			hud.set_joystick(true, touch_origin, touch_move)
		elif d.index == look_id:
			var rel: Vector2 = (d.position - look_previous).limit_length(120.0)
			look_previous = d.position
			yaw -= rel.x * 0.0055
			pitch = clampf(pitch - rel.y * 0.0045, -0.64, 0.14)
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var mm: InputEventMouseMotion = event
		if (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 and not hud.is_ui_hit(mm.position):
			yaw -= mm.relative.x * 0.005
			pitch = clampf(pitch - mm.relative.y * 0.004, -0.64, 0.14)


func _physics_process(dt: float) -> void:
	if host_transitioning or host_input_locked:return
	if not is_instance_valid(avatar) or not is_instance_valid(encounter):
		return
	if _is_paused():
		avatar.velocity = Vector3.ZERO
		if is_instance_valid(animation_player):
			animation_player.speed_scale = 0.0
		return

	# Edge-triggered desktop physical keys (0 InputMap mutations)
	var pk: bool = Input.is_physical_key_pressed(KEY_J) or Input.is_physical_key_pressed(KEY_1) or Input.is_physical_key_pressed(KEY_SPACE)
	var sk: bool = Input.is_physical_key_pressed(KEY_K) or Input.is_physical_key_pressed(KEY_2)
	var dk: bool = Input.is_physical_key_pressed(KEY_L) or Input.is_physical_key_pressed(KEY_3) or Input.is_physical_key_pressed(KEY_SHIFT)
	var rk: bool = Input.is_physical_key_pressed(KEY_R)
	if pk and not _pulse_key_held:
		_trigger_pulse()
	if sk and not _shield_key_held:
		encounter.cast_arcane_shield()
	if dk and not _dash_key_held:
		_trigger_dash()
	if rk and not _restart_key_held:
		reset_demo()
	_pulse_key_held = pk
	_shield_key_held = sk
	_dash_key_held = dk
	_restart_key_held = rk

	camera_rig.step_orientation(dt, pivot, yaw, pitch)
	var move_world := _current_move_world()
	if encounter.dash_timer > 0.0:
		avatar.velocity.x = encounter.dash_velocity.x
		avatar.velocity.z = encounter.dash_velocity.z
	elif encounter.phase in ["victory", "defeat"]:
		avatar.velocity.x = move_toward(avatar.velocity.x, 0.0, 22.0 * dt)
		avatar.velocity.z = move_toward(avatar.velocity.z, 0.0, 22.0 * dt)
	else:
		var target := move_world * 4.4
		avatar.velocity.x = move_toward(avatar.velocity.x, target.x, 20.0 * dt)
		avatar.velocity.z = move_toward(avatar.velocity.z, target.z, 20.0 * dt)
	if not avatar.is_on_floor():
		avatar.velocity.y -= 9.8 * dt
	else:
		avatar.velocity.y = 0.0

	var old_pos := avatar.position
	avatar.move_and_slide()
	var moved := Vector2(avatar.position.x - old_pos.x, avatar.position.z - old_pos.z)
	var speed: float = moved.length() / maxf(dt, 0.001) if moved.length() < 1.2 else 0.0
	if speed > 0.14:
		var heading: float = atan2(-moved.x, -moved.y)
		body_visual.rotation.y = lerp_angle(body_visual.rotation.y, heading, 1.0 - exp(-14.0 * dt))
	if is_instance_valid(animation_player):
		var clip := "Idle" if speed < 0.14 else ("Jog_Fwd" if speed > 2.7 else "Walk")
		if animation_player.has_animation(clip):
			if animation_player.current_animation != clip:
				animation_player.play(clip, 0.14)
			animation_player.speed_scale = CameraRig.clip_speed_scale(clip, speed, avatar.is_on_floor())
	camera_rig.update(dt, pivot, arm, camera, yaw, pitch, avatar.position.y, speed, false, false)

	encounter.step_encounter(dt, avatar)
	_hud_timer += dt
	if _hud_timer >= 0.08:
		_hud_timer = 0.0
		hud.apply_snapshot(encounter.get_hud_snapshot())
