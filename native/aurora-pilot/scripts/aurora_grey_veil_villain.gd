extends CharacterBody3D
## Original articulated «Velo Gris» villain actor for NÉVORAI Aurora.
## Two distinct personalities:
##   - "kael"   («Bruma» Kael · Vanguardia Impulsiva, amber-ash visor)
##   - "vesper" («Sombra» Vesper · Tejedora Táctica, violet-mist visor)
## States: sabotage -> alert -> chase <-> retreat -> defeated (non-lethal kneel).
## Pure fictional energy encounters: zero real weapons, zero dynamic lights.

const STATE_LABELS := {
	"sabotage": "Sabotaje",
	"alert": "Alerta",
	"chase": "Persecución",
	"retreat": "Retirada",
	"defeated": "Neutralizado",
}

var villain_id: String = "kael"
var display_name: String = "Kael"
var archetype_label: String = "Vanguardia"
var personality_note: String = "Impulsivo: presiona de frente y se repliega si lo saturan."
var visor_color: Color = Color("#f08c3a")

var max_hp: float = 110.0
var hp: float = 110.0
var move_speed: float = 2.85
var preferred_range: float = 2.6
var attack_cooldown: float = 2.1
var windup_duration: float = 0.55
var projectile_speed: float = 7.6
var projectile_damage: float = 18.0
var citizen_damage: float = 15.0
var retreat_threshold: float = 0.40
var strafe_sign: float = 1.0

var state: String = "sabotage"
var visited_states: Dictionary = {
	"alert": false,
	"chase": false,
	"retreat": false,
	"defeated": false,
}
var last_bark: String = ""
var target_kind: String = "player"

var alert_timer: float = 0.0
var retreat_timer: float = 0.0
var cooldown_timer: float = 0.8
var windup_timer: float = 0.0
var telegraph_active: bool = false
var hit_flash_timer: float = 0.0
var low_hp_retreat_used: bool = false
var partner_retreat_used: bool = false
var attacks_launched: int = 0
var times_interrupted: int = 0

var knockback_vel: Vector3 = Vector3.ZERO
var cover_target: Vector3 = Vector3.ZERO
var home_pos: Vector3 = Vector3.ZERO
var gait_phase: float = 0.0
var anim_time: float = 0.0

var model_triangles: int = 0
var surface_count: int = 0

var visual_root: Node3D
var torso_pivot: Node3D
var head_pivot: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var cloak_pivot: Node3D
var focus_prism: MeshInstance3D
var visor_mat: StandardMaterial3D
var armor_mat: StandardMaterial3D
var coat_mat: StandardMaterial3D
var containment_ring: MeshInstance3D
var telegraph_ring: MeshInstance3D
var badge: Label3D

var _built: bool = false
var _base_coat_color: Color = Color("#293038")
var _base_armor_color: Color = Color("#1a2027")


func setup(kind: String) -> void:
	villain_id = "vesper" if kind == "vesper" else "kael"
	if villain_id == "kael":
		display_name = "Kael"
		archetype_label = "Vanguardia"
		personality_note = "Impulsivo: presiona de frente y se repliega si lo saturan."
		visor_color = Color("#f08c3a")
		_base_coat_color = Color("#2a313a")
		_base_armor_color = Color("#1a2028")
		max_hp = 110.0
		move_speed = 2.85
		preferred_range = 2.7
		attack_cooldown = 2.10
		windup_duration = 0.55
		projectile_speed = 7.6
		projectile_damage = 18.0
		citizen_damage = 14.0
		retreat_threshold = 0.40
		strafe_sign = 1.0
	else:
		display_name = "Vesper"
		archetype_label = "Tejedora"
		personality_note = "Táctica: flanquea a media distancia y apunta al habitante desprotegido."
		visor_color = Color("#b56cff")
		_base_coat_color = Color("#424957")
		_base_armor_color = Color("#242934")
		max_hp = 95.0
		move_speed = 2.55
		preferred_range = 5.4
		attack_cooldown = 2.35
		windup_duration = 0.65
		projectile_speed = 6.9
		projectile_damage = 15.0
		citizen_damage = 13.0
		retreat_threshold = 0.45
		strafe_sign = -1.0
	hp = max_hp
	if _built:
		_refresh_badge()


func _ready() -> void:
	name = "Villain_" + villain_id.capitalize()
	collision_layer = 4
	collision_mask = 3
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(46.0)
	if not _built:
		_build_body()
	_set_state("sabotage")


func _make_mat(col: Color, rough: float = 0.68, metal: float = 0.15, emissive_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emissive_energy > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emissive_energy
	return m


func _attach_box(parent: Node3D, part_name: String, sz: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	model_triangles += 12
	surface_count += 1
	return mi


func _attach_cyl(parent: Node3D, part_name: String, top_r: float, bot_r: float, h: float, segs: int, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	model_triangles += segs * 4
	surface_count += 1
	return mi


func _build_body() -> void:
	_built = true
	model_triangles = 0
	surface_count = 0

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.72
	col.shape = cap
	col.position.y = 0.86
	add_child(col)

	visual_root = Node3D.new()
	visual_root.name = "VisualRoot"
	add_child(visual_root)

	coat_mat = _make_mat(_base_coat_color, 0.72, 0.12)
	armor_mat = _make_mat(_base_armor_color, 0.44, 0.42)
	var accent_mat := _make_mat(Color("#707a88") if villain_id == "kael" else Color("#7d7894"), 0.40, 0.35)
	visor_mat = _make_mat(visor_color, 0.20, 0.10, 1.15)

	var body_scale: float = 1.0 if villain_id == "kael" else 0.96
	visual_root.scale = Vector3(1.06 if villain_id == "kael" else 0.94, 1.0 if villain_id == "kael" else 1.05, body_scale)

	# Hips & legs
	leg_l = Node3D.new()
	leg_l.position = Vector3(-0.14, 0.78, 0.0)
	visual_root.add_child(leg_l)
	_attach_box(leg_l, "LegL", Vector3(0.16, 0.68, 0.18), Vector3(0.0, -0.34, 0.0), armor_mat)
	_attach_box(leg_l, "BootL", Vector3(0.17, 0.14, 0.25), Vector3(0.0, -0.71, -0.04), accent_mat)

	leg_r = Node3D.new()
	leg_r.position = Vector3(0.14, 0.78, 0.0)
	visual_root.add_child(leg_r)
	_attach_box(leg_r, "LegR", Vector3(0.16, 0.68, 0.18), Vector3(0.0, -0.34, 0.0), armor_mat)
	_attach_box(leg_r, "BootR", Vector3(0.17, 0.14, 0.25), Vector3(0.0, -0.71, -0.04), accent_mat)

	# Torso & silhouette distinctions
	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0.0, 0.80, 0.0)
	visual_root.add_child(torso_pivot)
	_attach_box(torso_pivot, "Pelvis", Vector3(0.36, 0.16, 0.24), Vector3(0.0, 0.04, 0.0), armor_mat)
	var chest_w: float = 0.50 if villain_id == "kael" else 0.40
	_attach_box(torso_pivot, "Torso", Vector3(chest_w, 0.50, 0.26), Vector3(0.0, 0.36, 0.0), coat_mat)
	_attach_box(torso_pivot, "ChestTrim", Vector3(chest_w * 0.62, 0.24, 0.04), Vector3(0.0, 0.40, -0.14), accent_mat)
	_attach_box(torso_pivot, "CoreEmblem", Vector3(0.11, 0.11, 0.03), Vector3(0.0, 0.42, -0.16), visor_mat)

	if villain_id == "kael":
		# Broad angular vanguard pauldrons
		_attach_box(torso_pivot, "PauldronL", Vector3(0.24, 0.18, 0.28), Vector3(-0.34, 0.57, 0.0), armor_mat, Vector3(0.0, 0.0, 0.22))
		_attach_box(torso_pivot, "PauldronR", Vector3(0.24, 0.18, 0.28), Vector3(0.34, 0.57, 0.0), armor_mat, Vector3(0.0, 0.0, -0.22))
	else:
		# High geometric Velo Gris collar mantle
		_attach_cyl(torso_pivot, "CollarMantle", 0.25, 0.32, 0.16, 6, Vector3(0.0, 0.60, 0.02), coat_mat)

	# Split mist cloak panel behind torso
	cloak_pivot = Node3D.new()
	cloak_pivot.position = Vector3(0.0, 0.56, 0.14)
	torso_pivot.add_child(cloak_pivot)
	_attach_box(cloak_pivot, "CloakMain", Vector3(0.42 if villain_id == "kael" else 0.48, 0.84 if villain_id == "kael" else 0.96, 0.04), Vector3(0.0, -0.44, 0.03), coat_mat)
	_attach_box(cloak_pivot, "CloakStripe", Vector3(0.07, 0.66, 0.02), Vector3(0.0, -0.40, 0.06), visor_mat)

	# Head & luminous visor (faces local -Z)
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.66, 0.0)
	torso_pivot.add_child(head_pivot)
	_attach_cyl(head_pivot, "Helm", 0.14 if villain_id == "kael" else 0.12, 0.15, 0.28, 6, Vector3(0.0, 0.15, 0.0), armor_mat)
	if villain_id == "kael":
		_attach_box(head_pivot, "VisorAmber", Vector3(0.24, 0.058, 0.04), Vector3(0.0, 0.16, -0.14), visor_mat)
	else:
		_attach_box(head_pivot, "HoodCrest", Vector3(0.08, 0.18, 0.28), Vector3(0.0, 0.29, 0.02), coat_mat, Vector3(-0.22, 0.0, 0.0))
		_attach_box(head_pivot, "VisorViolet", Vector3(0.065, 0.15, 0.04), Vector3(0.0, 0.16, -0.14), visor_mat)

	# Arms
	var sh_x: float = 0.34 if villain_id == "kael" else 0.28
	arm_l = Node3D.new()
	arm_l.position = Vector3(-sh_x, 0.54, 0.0)
	torso_pivot.add_child(arm_l)
	_attach_box(arm_l, "ArmL", Vector3(0.13, 0.52, 0.14), Vector3(0.0, -0.24, 0.0), coat_mat)
	_attach_box(arm_l, "GauntletL", Vector3(0.14, 0.16, 0.15), Vector3(0.0, -0.49, -0.02), visor_mat)

	arm_r = Node3D.new()
	arm_r.position = Vector3(sh_x, 0.54, 0.0)
	torso_pivot.add_child(arm_r)
	_attach_box(arm_r, "ArmR", Vector3(0.13, 0.52, 0.14), Vector3(0.0, -0.24, 0.0), coat_mat)
	_attach_box(arm_r, "GauntletR", Vector3(0.14, 0.16, 0.15), Vector3(0.0, -0.49, -0.02), visor_mat)

	if villain_id == "vesper":
		# Fictional arcane focus prism hovering near right hand
		focus_prism = _attach_cyl(arm_r, "ArcaneFocus", 0.0, 0.095, 0.24, 4, Vector3(0.0, -0.66, -0.18), visor_mat)

	# Ground telegraph ring (visible only during attack wind-up; 0 Light3D)
	var t_mesh := CylinderMesh.new()
	t_mesh.top_radius = 0.72
	t_mesh.bottom_radius = 0.72
	t_mesh.height = 0.025
	t_mesh.radial_segments = 12
	t_mesh.rings = 1
	telegraph_ring = MeshInstance3D.new()
	telegraph_ring.name = "TelegraphRing"
	telegraph_ring.mesh = t_mesh
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(visor_color.r, visor_color.g, visor_color.b, 0.52)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	telegraph_ring.material_override = tm
	telegraph_ring.position = Vector3(0.0, 0.04, 0.0)
	telegraph_ring.visible = false
	telegraph_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(telegraph_ring)
	model_triangles += 48
	surface_count += 1

	# Non-lethal civic containment halo (visible only when defeated)
	var c_mesh := CylinderMesh.new()
	c_mesh.top_radius = 0.68
	c_mesh.bottom_radius = 0.68
	c_mesh.height = 0.06
	c_mesh.radial_segments = 10
	c_mesh.rings = 1
	containment_ring = MeshInstance3D.new()
	containment_ring.name = "ContainmentRing"
	containment_ring.mesh = c_mesh
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.28, 0.88, 0.84, 0.58)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	containment_ring.material_override = cm
	containment_ring.position = Vector3(0.0, 0.06, 0.0)
	containment_ring.visible = false
	containment_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(containment_ring)
	model_triangles += 40
	surface_count += 1

	badge = Label3D.new()
	badge.name = "VillainBadge"
	badge.position = Vector3(0.0, 2.08 if villain_id == "kael" else 2.16, 0.0)
	badge.pixel_size = 0.0034
	badge.font_size = 28
	badge.outline_size = 6
	badge.outline_modulate = Color("#0c141c")
	badge.modulate = visor_color.lightened(0.25)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(badge)
	_refresh_badge()


func _bark_for(new_state: String) -> String:
	if villain_id == "kael":
		match new_state:
			"sabotage": return "Kael: Drena el relé rápido, Vesper. Nadie vigila Alba."
			"alert": return "Kael: ¡Intruso en la plazuela! Yo lo aparto del relé."
			"chase": return "Kael: ¡Tu pulso cívico no romperá el Velo Gris!"
			"retreat": return "Kael: ¡Demasiada resonancia! ¡Replegando tras los pilares!"
			"defeated": return "Kael: Manto... bloqueado... no puedo canalizar..."
	else:
		match new_state:
			"sabotage": return "Vesper: Frecuencia de Alba aislada. Casi tenemos el núcleo."
			"alert": return "Vesper: Presencia hostil. Cúbreme, Kael; quebraré el resguardo."
			"chase": return "Vesper: Si proteges al técnico, expones tu flanco."
			"retreat": return "Vesper: Vector comprometido. Reubicando a distancia segura."
			"defeated": return "Vesper: Circuito neutralizado... el relé resiste..."
	return ""


func _set_state(new_state: String) -> void:
	state = new_state
	if visited_states.has(new_state):
		visited_states[new_state] = true
	last_bark = _bark_for(new_state)
	if new_state == "retreat" or new_state == "defeated" or new_state == "sabotage":
		windup_timer = 0.0
		telegraph_active = false
	if is_instance_valid(containment_ring):
		containment_ring.visible = (new_state == "defeated")
	if is_instance_valid(telegraph_ring):
		telegraph_ring.visible = false
	_refresh_badge()


func _refresh_badge() -> void:
	if not is_instance_valid(badge):
		return
	var st_txt: String = str(STATE_LABELS.get(state, state))
	badge.text = "%s · %s\n%d/%d [%s]" % [display_name, archetype_label, ceili(maxf(0.0, hp)), roundi(max_hp), st_txt]


func trigger_alert(duration: float = 0.95) -> void:
	if state == "defeated":
		return
	alert_timer = maxf(0.25, duration)
	cooldown_timer = maxf(cooldown_timer, 0.75)
	_set_state("alert")


func force_retreat(cover_pos: Vector3, duration: float = 2.4) -> void:
	if state == "defeated":
		return
	cover_target = Vector3(cover_pos.x, global_position.y, cover_pos.z)
	retreat_timer = maxf(0.8, duration)
	_set_state("retreat")


func on_partner_defeated(cover_pos: Vector3) -> void:
	if state == "defeated" or partner_retreat_used:
		return
	if villain_id == "vesper":
		partner_retreat_used = true
		force_retreat(cover_pos, 2.3)


func apply_energy_hit(amount: float, push_dir: Vector3, cover_pos: Vector3, interrupts: bool = true) -> bool:
	if state == "defeated" or not is_finite(amount) or amount <= 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	hit_flash_timer = 0.14
	var flat_push := Vector3(push_dir.x, 0.0, push_dir.z)
	if flat_push.length_squared() > 0.0001:
		knockback_vel += flat_push.normalized() * 3.8
	if interrupts and telegraph_active:
		windup_timer = 0.0
		telegraph_active = false
		cooldown_timer = maxf(cooldown_timer, 1.0)
		times_interrupted += 1
	if hp <= 0.0:
		velocity = Vector3.ZERO
		knockback_vel = Vector3.ZERO
		_set_state("defeated")
		return true
	if state == "sabotage":
		trigger_alert(0.45)
	elif not low_hp_retreat_used and hp <= max_hp * retreat_threshold:
		low_hp_retreat_used = true
		force_retreat(cover_pos, 2.5 if villain_id == "kael" else 2.7)
	elif villain_id == "vesper" and state == "chase" and flat_push.length() < 0.01:
		_refresh_badge()
	_refresh_badge()
	return true


func reset_villain(spawn_pos: Vector3, facing_yaw: float) -> void:
	hp = max_hp
	global_position = spawn_pos
	velocity = Vector3.ZERO
	knockback_vel = Vector3.ZERO
	home_pos = spawn_pos
	cover_target = spawn_pos
	alert_timer = 0.0
	retreat_timer = 0.0
	cooldown_timer = 0.85 if villain_id == "kael" else 1.25
	windup_timer = 0.0
	telegraph_active = false
	hit_flash_timer = 0.0
	low_hp_retreat_used = false
	partner_retreat_used = false
	attacks_launched = 0
	times_interrupted = 0
	visited_states = {
		"alert": false,
		"chase": false,
		"retreat": false,
		"defeated": false,
	}
	if is_instance_valid(visual_root):
		visual_root.position = Vector3.ZERO
		visual_root.rotation = Vector3(0.0, facing_yaw, 0.0)
	_set_state("sabotage")


func step_ai(dt: float, player_pos: Vector3, citizen_pos: Vector3, relay_pos: Vector3, cover_pos: Vector3, encounter_combat: bool, arena_bounds: Rect2) -> Dictionary:
	## Advances movement, state transitions, attack wind-up, and animations.
	## Returns {"fire": true, "origin": Vector3, "dir": Vector3, "target": String} when firing.
	var fire_event: Dictionary = {}
	if not is_finite(dt) or dt <= 0.0 or dt > 0.25:
		return fire_event

	anim_time += dt
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - dt)

	var wish_vel := Vector3.ZERO
	var look_target := relay_pos

	if state == "sabotage":
		look_target = relay_pos
	elif state == "alert":
		look_target = player_pos
		alert_timer -= dt
		if alert_timer <= 0.0 and encounter_combat:
			_set_state("chase")
	elif state == "chase":
		var dist_player_to_citizen: float = Vector2(player_pos.x - citizen_pos.x, player_pos.z - citizen_pos.z).length()
		if villain_id == "vesper" and dist_player_to_citizen > 4.2:
			target_kind = "citizen"
			look_target = citizen_pos
		else:
			target_kind = "player"
			look_target = player_pos

		var to_target := Vector3(look_target.x - global_position.x, 0.0, look_target.z - global_position.z)
		var dist: float = to_target.length()
		var dir: Vector3 = to_target / maxf(dist, 0.001)
		var right := Vector3(-dir.z, 0.0, dir.x)

		# Position relative to preferred combat range
		var range_err: float = dist - preferred_range
		if range_err > 0.65:
			wish_vel += dir * move_speed
		elif range_err < -0.95:
			wish_vel -= dir * (move_speed * 0.72)
		# Distinct strafing personality (Vesper weaves more than Kael)
		var strafe_amp: float = 0.55 if villain_id == "kael" else 0.85
		wish_vel += right * strafe_sign * sin(anim_time * 1.15) * move_speed * strafe_amp

		if telegraph_active:
			wish_vel *= 0.28
			windup_timer -= dt
			if windup_timer <= 0.0:
				telegraph_active = false
				cooldown_timer = attack_cooldown
				attacks_launched += 1
				var muzzle: Vector3 = global_position + Vector3(0.0, 1.24, 0.0) + dir * 0.45
				fire_event = {
					"fire": true,
					"origin": muzzle,
					"dir": dir,
					"target": target_kind,
					"speed": projectile_speed,
					"damage": citizen_damage if target_kind == "citizen" else projectile_damage,
					"color": visor_color,
					"owner": villain_id,
				}
		else:
			cooldown_timer = maxf(0.0, cooldown_timer - dt)
			if encounter_combat and cooldown_timer <= 0.0 and dist <= 12.5:
				telegraph_active = true
				windup_timer = windup_duration
	elif state == "retreat":
		retreat_timer -= dt
		var to_cover := Vector3(cover_target.x - global_position.x, 0.0, cover_target.z - global_position.z)
		var d_cov: float = to_cover.length()
		if d_cov > 0.45:
			wish_vel = (to_cover / d_cov) * (move_speed * 1.12)
		look_target = player_pos
		if retreat_timer <= 0.0 and encounter_combat:
			cover_target = cover_pos
			_set_state("chase")
	elif state == "defeated":
		wish_vel = Vector3.ZERO
		look_target = player_pos

	# Integrate velocity + knockback with arena containment
	knockback_vel = knockback_vel.move_toward(Vector3.ZERO, 14.0 * dt)
	if state == "defeated":
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		var target_xz := wish_vel + knockback_vel
		velocity.x = move_toward(velocity.x, target_xz.x, 15.0 * dt)
		velocity.z = move_toward(velocity.z, target_xz.z, 15.0 * dt)
	if not is_on_floor():
		velocity.y -= 9.8 * dt
	else:
		velocity.y = 0.0
	move_and_slide()

	# Keep strictly inside plaza bounds
	var clamped_x: float = clampf(global_position.x, arena_bounds.position.x + 0.65, arena_bounds.end.x - 0.65)
	var clamped_z: float = clampf(global_position.z, arena_bounds.position.y + 0.65, arena_bounds.end.y - 0.65)
	global_position.x = clamped_x
	global_position.z = clamped_z

	# Face look target smoothly (except defeated stays bowed)
	if is_instance_valid(visual_root) and state != "defeated":
		var face_v := Vector3(look_target.x - global_position.x, 0.0, look_target.z - global_position.z)
		if face_v.length_squared() > 0.01:
			var yaw: float = atan2(-face_v.x, -face_v.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, yaw, minf(1.0, dt * 8.5))

	var planar_speed: float = Vector2(velocity.x, velocity.z).length()
	_animate_pose(dt, planar_speed)
	return fire_event


func _animate_pose(dt: float, planar_speed: float) -> void:
	if not is_instance_valid(visual_root):
		return
	var blend: float = minf(1.0, dt * 11.0)
	if is_instance_valid(telegraph_ring):
		telegraph_ring.visible = telegraph_active and state == "chase"
		if telegraph_ring.visible:
			var pulse_s: float = 0.72 + 0.34 * (1.0 - clampf(windup_timer / maxf(windup_duration, 0.01), 0.0, 1.0))
			telegraph_ring.scale = Vector3(pulse_s, 1.0, pulse_s)
	if is_instance_valid(containment_ring) and containment_ring.visible:
		containment_ring.rotation.y += dt * 1.4
	if is_instance_valid(focus_prism):
		focus_prism.rotation.y += dt * (4.0 if telegraph_active else 1.8)
	if is_instance_valid(visor_mat):
		if hit_flash_timer > 0.0:
			visor_mat.emission = Color.WHITE
			visor_mat.emission_energy_multiplier = 2.2
		elif state == "defeated":
			visor_mat.emission = visor_color
			visor_mat.emission_energy_multiplier = 0.14
		elif state == "alert" or telegraph_active:
			visor_mat.emission = visor_color
			visor_mat.emission_energy_multiplier = 1.95
		else:
			visor_mat.emission = visor_color
			visor_mat.emission_energy_multiplier = 1.15
	if is_instance_valid(coat_mat):
		coat_mat.albedo_color = _base_coat_color.lightened(0.45) if hit_flash_timer > 0.0 else _base_coat_color

	if state == "sabotage":
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, blend)
		torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, -0.10, blend)
		head_pivot.rotation.y = lerpf(head_pivot.rotation.y, sin(anim_time * 1.6) * 0.18, blend)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 1.05 + sin(anim_time * 3.8) * 0.14, blend)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 1.15 - sin(anim_time * 3.8) * 0.14, blend)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, blend)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, blend)
		cloak_pivot.rotation.x = lerpf(cloak_pivot.rotation.x, 0.12 + sin(anim_time * 2.2) * 0.04, blend)
	elif state == "alert":
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, blend)
		torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, 0.06, blend)
		head_pivot.rotation.y = lerpf(head_pivot.rotation.y, sin(anim_time * 6.0) * 0.34, blend)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.45, blend)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 1.55, blend)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.10, blend)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, -0.10, blend)
		cloak_pivot.rotation.x = lerpf(cloak_pivot.rotation.x, 0.28, blend)
	elif state == "chase":
		gait_phase += planar_speed * dt * 4.4
		var stride: float = clampf(planar_speed / 2.6, 0.0, 1.0) * 0.58
		visual_root.position.y = lerpf(visual_root.position.y, absf(sin(gait_phase)) * 0.055 * (stride / 0.58 if stride > 0.01 else 0.0), blend)
		torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, -0.18 if not telegraph_active else -0.05, blend)
		head_pivot.rotation.y = lerpf(head_pivot.rotation.y, 0.0, blend)
		if telegraph_active:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, 1.48, blend)
			arm_r.rotation.x = lerpf(arm_r.rotation.x, 1.48, blend)
		else:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -sin(gait_phase) * stride * 0.85, blend)
			arm_r.rotation.x = lerpf(arm_r.rotation.x, sin(gait_phase) * stride * 0.85 + 0.28, blend)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, sin(gait_phase) * stride, blend)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, -sin(gait_phase) * stride, blend)
		cloak_pivot.rotation.x = lerpf(cloak_pivot.rotation.x, 0.25 + stride * 0.55, blend)
	elif state == "retreat":
		gait_phase += planar_speed * dt * 4.8
		var stride_r: float = clampf(planar_speed / 2.8, 0.0, 1.0) * 0.52
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, blend)
		torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, 0.14, blend)
		head_pivot.rotation.y = lerpf(head_pivot.rotation.y, 0.18, blend)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 1.25, blend) # defensive ward guard
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.85, blend)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, sin(gait_phase) * stride_r, blend)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, -sin(gait_phase) * stride_r, blend)
		cloak_pivot.rotation.x = lerpf(cloak_pivot.rotation.x, 0.42, blend)
	else: # defeated — non-lethal containment kneel
		visual_root.position.y = lerpf(visual_root.position.y, -0.34, blend)
		torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, -0.38, blend)
		head_pivot.rotation.y = lerpf(head_pivot.rotation.y, -0.14, blend)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, -0.25, blend)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, -0.20, blend)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 1.15, blend)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, -0.78, blend)
		cloak_pivot.rotation.x = lerpf(cloak_pivot.rotation.x, 0.22, blend)
