extends SceneTree
## Reproducible verification suite for AuroraGreyVeilEncounter at 30 Hz and 60 Hz:
##   1. Compatibility, triangle budget, distinct villains (Kael & Vesper), audio guards.
##   2. Voluntary invitation (no unconsented combat on walking close) & graceful cancel/disengage
##      without teleporting the main avatar.
##   3. Separation between standalone demo reset and external activation (activate_external / return_to_free_play).
##   4. Exact focus-loss / pause freeze reproduction (2.0 s pause: shield_timer & Elian HP frozen bit-for-bit)
##      and clean resumption.
##   5. Solid physical obstacles (cover pillars, relay, north arch, pedestal, Elian) & arena perimeter limits,
##      plus projectile blocking on cover obstacles.
##   6. Victory & both Defeat outcomes (player_down, citizen_lost) achieved STRICTLY via real controls
##      and real combat projectiles — ZERO direct HP assignments or direct damage/hit shortcut calls.

var hz: int = 60
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] in ["30", "60"]:
		hz = int(args[0])
	Engine.physics_ticks_per_second = hz
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL [%dHz]: %s" % [hz, msg])


func wait_ticks(seconds: float) -> void:
	for i in range(maxi(1, ceili(seconds * float(hz)))):
		await physics_frame


func _make_player(pos: Vector3) -> CharacterBody3D:
	var p := CharacterBody3D.new()
	p.name = "TestPlayer"
	p.collision_layer = 2
	p.collision_mask = 5
	p.floor_snap_length = 0.20
	p.floor_max_angle = deg_to_rad(45.0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.65
	col.shape = cap
	col.position.y = 0.825
	p.add_child(col)
	p.position = pos
	return p


func _step_player_and_encounter(enc: Node3D, player: CharacterBody3D, move_dir: Vector3, speed: float, dt: float) -> void:
	if enc.dash_timer > 0.0:
		player.velocity.x = enc.dash_velocity.x
		player.velocity.z = enc.dash_velocity.z
	else:
		var flat := Vector3(move_dir.x, 0.0, move_dir.z)
		if flat.length_squared() > 0.0001:
			flat = flat.normalized()
		player.velocity.x = flat.x * speed
		player.velocity.z = flat.z * speed
	if not player.is_on_floor():
		player.velocity.y -= 9.8 * dt
	else:
		player.velocity.y = 0.0
	player.move_and_slide()
	enc.step_encounter(dt, player)


func _walk_towards(enc: Node3D, player: CharacterBody3D, target_local: Vector3, dt: float, max_sec: float = 4.0) -> void:
	var target_world: Vector3 = enc.to_global(target_local)
	var max_steps: int = ceili(max_sec * float(hz))
	for i in range(max_steps):
		var delta := Vector3(target_world.x - player.global_position.x, 0.0, target_world.z - player.global_position.z)
		if delta.length() <= 0.22:
			_step_player_and_encounter(enc, player, Vector3.ZERO, 0.0, dt)
			return
		_step_player_and_encounter(enc, player, delta, 4.4, dt)


func _run() -> void:
	var enc: Node3D = load("res://scenes/aurora_grey_veil_encounter.tscn").instantiate()
	var player := _make_player(enc.PLAYER_SPAWN)
	root.add_child(enc)
	root.add_child(player)
	enc.player_ref = player
	await wait_ticks(0.1)
	var dt: float = 1.0 / float(hz)

	# ------------------------------------------------------------------
	# 1. Compatibility, geometry budget, villain identities, audio guards
	# ------------------------------------------------------------------
	check(enc.find_children("*", "Light3D", true, false).is_empty(), "zero dynamic Light3D in encounter")
	for mi: MeshInstance3D in enc.find_children("*", "MeshInstance3D", true, false):
		check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "shadowless mesh " + mi.name)
	check(enc.triangle_count > 500 and enc.triangle_count <= 3500, "encounter triangles <= 3500 (got %d)" % enc.triangle_count)
	check(enc.kael != null and enc.vesper != null, "both Velo Gris villains created")
	check(enc.kael.display_name == "Kael" and enc.vesper.display_name == "Vesper", "distinct villain names")
	check(enc.kael.max_hp != enc.vesper.max_hp and enc.kael.preferred_range < enc.vesper.preferred_range, "distinct villain stats and preferred ranges")
	check(enc.kael.visor_color != enc.vesper.visor_color and enc.kael.personality_note != enc.vesper.personality_note, "distinct villain identities")

	var aud: Node3D = enc.audio
	check(is_instance_valid(aud) and not aud.audible_output, "headless default has no real audio output")
	check(not aud.play_cue("pulse"), "play_cue refuses playback without output in headless")
	aud.set_audible_output(true)
	aud.set_sound_mode(0)
	check(not aud.play_cue("pulse"), "mute mode blocks audio cues")
	aud.set_sound_mode(2)
	aud.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not aud.play_cue("pulse"), "focus-out blocks audio cues")
	aud.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(aud.play_cue("pulse"), "cue intent accepted when focused with simulated output")
	aud.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not aud.play_cue("shield"), "APPLICATION_PAUSED blocks cues")
	aud.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	paused = true
	check(not aud.play_cue("dash"), "SceneTree.paused blocks cues")
	paused = false
	aud.set_audible_output(false)
	check(not aud.play_cue("pulse"), "loss of audible_output blocks cues")
	aud.set_audible_output(true)

	# ------------------------------------------------------------------
	# 2. Voluntary invitation: walking near NEVER starts unconsented combat
	#    and walking away NEVER causes defeat or teleports the avatar
	# ------------------------------------------------------------------
	check(enc.phase == "discovery" and not enc.invitation_available, "starts in peaceful discovery with no invitation")
	check(enc.kael.state == "sabotage" and enc.vesper.state == "sabotage", "villains start in sabotage state")
	_walk_towards(enc, player, Vector3(0.0, 0.08, 5.2), dt, 2.5)
	check(enc.phase == "discovery", "walking close stays in discovery (no unconsented combat)")
	check(enc.invitation_available and enc.incident_discovered, "walking close surfaces voluntary invitation")
	check(enc.kael.state == "sabotage" and enc.vesper.state == "sabotage", "villains do not attack before player consents")
	check(is_equal_approx(enc.citizen_hp, 100.0) and is_equal_approx(enc.player_hp, 100.0), "zero damage taken while unconsented")
	check(not enc.cast_energy_pulse(Vector3.FORWARD), "powers stay inactive during peaceful discovery")
	check(not enc.cast_arcane_shield(), "shield stays inactive during peaceful discovery")

	# Decline invitation -> stays at exact position, invitation hides
	var pos_before_decline: Vector3 = player.global_position
	check(enc.cancel_encounter("invitation_declined"), "declining voluntary invitation succeeds")
	check(enc.phase == "discovery" and not enc.invitation_available and enc.outcome == "cancelled", "decline returns cleanly to free discovery")
	check(player.global_position.distance_to(pos_before_decline) < 0.001, "declining invitation does NOT teleport avatar")

	# Walk away past INVITE_EXIT_RANGE and back in -> invitation re-offers
	_walk_towards(enc, player, Vector3(0.0, 0.08, 9.5), dt, 2.5)
	check(enc.phase == "discovery" and not enc.invitation_available, "walking away hides invitation and never causes defeat")
	_walk_towards(enc, player, Vector3(0.0, 0.08, 5.2), dt, 2.5)
	check(enc.invitation_available, "returning after leaving re-offers voluntary invitation")

	# Accept invitation -> alert -> combat without teleporting avatar
	var pos_before_accept: Vector3 = player.global_position
	check(enc.accept_invitation(), "accept_invitation starts encounter voluntarily")
	check(enc.phase == "alert", "accepting enters alert phase")
	check(player.global_position.distance_to(pos_before_accept) < 0.001, "accepting invitation does NOT teleport avatar")
	for i in range(ceili(1.05 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.phase == "combat", "alert transitions cleanly to combat")

	# Walk away past DISENGAGE_RANGE -> graceful cancel, NO defeat, NO teleport
	_walk_towards(enc, player, Vector3(0.0, 0.08, 9.9), dt, 3.0)
	var pos_after_leave: Vector3 = player.global_position
	check(enc.phase == "discovery" and enc.outcome == "cancelled" and enc.defeat_reason == "", "walking away during combat disengages cleanly without defeat (phase=%s outcome=%s)" % [enc.phase, enc.outcome])
	check(pos_after_leave.z > 8.8, "walking away preserves avatar world position without teleporting back (z=%.2f)" % pos_after_leave.z)
	check(is_equal_approx(enc.citizen_hp, 100.0) and is_equal_approx(enc.player_hp, 100.0), "disengaging resets encounter vitals cleanly")

	# ------------------------------------------------------------------
	# 3. External activation & return_to_free_play NEVER teleport avatar
	# ------------------------------------------------------------------
	var custom_ext_pos: Vector3 = enc.to_global(Vector3(3.1, 0.08, 4.4))
	player.global_position = custom_ext_pos
	player.velocity = Vector3.ZERO
	check(enc.activate_external(player), "activate_external starts encounter for external host")
	check(enc.phase == "alert", "activate_external enters alert")
	check(player.global_position.distance_to(custom_ext_pos) < 0.001, "activate_external NEVER teleports external avatar")
	check(enc.return_to_free_play(), "return_to_free_play exits cleanly")
	check(enc.phase == "discovery" and enc.outcome == "cancelled", "return_to_free_play restores discovery")
	check(player.global_position.distance_to(custom_ext_pos) < 0.001, "return_to_free_play NEVER teleports external avatar")
	enc.reset_encounter_state()
	check(player.global_position.distance_to(custom_ext_pos) < 0.001, "reset_encounter_state NEVER teleports external avatar")

	# ------------------------------------------------------------------
	# 4. Exact Focus-Loss / Pause Reproduction (2.0 s) & Clean Resumption
	#    Reproduces Dot's exact scenario: shield at ~2.37 s + Vesper aiming
	#    at Elian (player > 4.2 m away). On focus loss for 2.0 s, BOTH
	#    shield_timer AND Elian HP MUST remain 100% frozen.
	# ------------------------------------------------------------------
	player.global_position = enc.to_global(Vector3(5.0, 0.08, 4.8))
	check(enc.activate_external(player), "activate combat for pause reproduction")
	for i in range(ceili(1.05 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.phase == "combat", "in active combat before pause reproduction")
	# Let Vesper approach & begin targeting Elian for ~1.5 s while Elian is still 100 HP
	for i in range(ceili(1.2 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.cast_arcane_shield(), "cast arcane shield before losing focus")
	# Step ~0.033 s so shield_timer is ~2.37 s (matching Dot's reproduction)
	for i in range(maxi(1, roundi(0.033 * float(hz)))):
		enc.step_encounter(dt, player)

	var snap_shield: float = enc.shield_timer
	var snap_citizen: float = enc.citizen_hp
	var snap_player_hp: float = enc.player_hp
	var snap_energy: float = enc.player_energy
	var snap_time: float = enc.encounter_time
	var snap_kael_pos: Vector3 = enc.kael.global_position
	var snap_vesper_pos: Vector3 = enc.vesper.global_position
	var snap_vesper_cd: float = enc.vesper.cooldown_timer
	var snap_shield_cd: float = enc.shield_cd
	check(snap_shield >= 2.25 and snap_shield <= 2.40, "shield_timer near ~2.37s before focus-out (got %.3f)" % snap_shield)

	# Lose focus AND also test overlapping APPLICATION_PAUSED
	enc.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(enc.is_simulation_paused(), "simulation_paused true on APPLICATION_FOCUS_OUT")
	for i in range(ceili(2.0 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.shield_timer == snap_shield, "2.0s focus-out: shield_timer frozen exactly (was %.4f, now %.4f)" % [snap_shield, enc.shield_timer])
	check(enc.citizen_hp == snap_citizen, "2.0s focus-out: Elian HP frozen exactly (was %.2f, now %.2f)" % [snap_citizen, enc.citizen_hp])
	check(enc.player_hp == snap_player_hp, "2.0s focus-out: player HP frozen")
	check(enc.player_energy == snap_energy, "2.0s focus-out: player energy frozen")
	check(enc.encounter_time == snap_time, "2.0s focus-out: encounter_time frozen")
	check(enc.kael.global_position == snap_kael_pos and enc.vesper.global_position == snap_vesper_pos, "2.0s focus-out: villains frozen in place")
	check(enc.vesper.cooldown_timer == snap_vesper_cd and enc.shield_cd == snap_shield_cd, "2.0s focus-out: AI & power cooldowns frozen")
	check(not enc.cast_energy_pulse(Vector3.FORWARD), "focus-out rejects pulse input")
	check(not enc.cast_dash(Vector3.LEFT, Vector3.FORWARD), "focus-out rejects dash input")
	check(not enc.cancel_encounter("player_cancelled"), "focus-out rejects cancel while frozen")

	# Overlapping pause: APPLICATION_PAUSED + FOCUS_IN must STAY paused until APPLICATION_RESUMED
	enc.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	enc.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(enc.is_simulation_paused(), "stays paused if FOCUS_IN arrives while APPLICATION_PAUSED active")
	for i in range(ceili(0.5 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.shield_timer == snap_shield and enc.encounter_time == snap_time, "timers still frozen while APPLICATION_PAUSED active")

	# Clean resumption
	enc.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not enc.is_simulation_paused(), "simulation resumes cleanly after FOCUS_IN + APPLICATION_RESUMED")
	for i in range(ceili(0.5 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.shield_timer < snap_shield - 0.35 and enc.shield_timer > snap_shield - 0.65, "after 0.5s resume, shield_timer ticks normally (%.3f -> %.3f)" % [snap_shield, enc.shield_timer])
	check(enc.encounter_time >= snap_time + 0.45, "after 0.5s resume, encounter_time advances normally")
	check(enc.cast_energy_pulse(Vector3.FORWARD), "inputs and powers work immediately upon resumption")

	# ------------------------------------------------------------------
	# 5. Solid Obstacles & Physical Arena Perimeter Limits + Projectile Cover
	# ------------------------------------------------------------------
	enc.reset_encounter_state()
	# 5a. Cover pillar collision (COVER_PILLARS[2] = (-5.4, 0, 3.2), half=0.725)
	player.global_position = enc.to_global(Vector3(-5.4, 0.08, 4.9))
	for i in range(ceili(1.0 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	var loc_p: Vector3 = enc.to_local(player.global_position)
	check(loc_p.z >= 3.2 + 0.725 + 0.20, "cover pillar physically blocks player (z=%.2f)" % loc_p.z)

	# 5b. Relay pylon collision (RELAY_POS = (0, 0, -1.6), half=0.75)
	player.global_position = enc.to_global(Vector3(0.0, 0.08, 0.1))
	for i in range(ceili(1.0 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	loc_p = enc.to_local(player.global_position)
	check(loc_p.z >= -1.6 + 0.75 + 0.20, "Alba relay physically blocks player (z=%.2f)" % loc_p.z)

	# 5c. North arch column collision ((-4.2, 0, -10.8), half=0.475)
	player.global_position = enc.to_global(Vector3(-4.2, 0.08, -9.2))
	for i in range(ceili(1.0 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	loc_p = enc.to_local(player.global_position)
	check(loc_p.z >= -10.8 + 0.475 + 0.18, "NorthArchColL physically blocks player (z=%.2f)" % loc_p.z)

	# 5d. Diagnostic pedestal & Elian solid colliders
	player.global_position = enc.to_global(Vector3(-1.35, 0.08, 2.7))
	for i in range(ceili(0.8 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	loc_p = enc.to_local(player.global_position)
	check(loc_p.z >= 1.5 + 0.23 + 0.18, "DiagnosticPedestal physically blocks player (z=%.2f)" % loc_p.z)

	player.global_position = enc.to_global(Vector3(0.0, 0.08, 2.9))
	for i in range(ceili(0.8 * float(hz))):
		_step_player_and_encounter(enc, player, Vector3(0.0, 0.0, -1.0), 4.4, dt)
	loc_p = enc.to_local(player.global_position)
	check(loc_p.z >= 1.5 + 0.28 + 0.18, "Elian collider physically blocks player (z=%.2f)" % loc_p.z)

	# 5e. Perimeter boundary walls keep player strictly inside plaza (N/S/W/E)
	var wall_tests := [
		[Vector3(0.0, 0.08, -10.6), Vector3(0.0, 0.0, -1.0), "north"],
		[Vector3(0.0, 0.08, 11.4), Vector3(0.0, 0.0, 1.0), "south"],
		[Vector3(-9.8, 0.08, 0.0), Vector3(-1.0, 0.0, 0.0), "west"],
		[Vector3(9.8, 0.08, 0.0), Vector3(1.0, 0.0, 0.0), "east"],
	]
	for wt: Array in wall_tests:
		player.global_position = enc.to_global(wt[0])
		for i in range(ceili(1.0 * float(hz))):
			_step_player_and_encounter(enc, player, wt[1], 6.0, dt)
		loc_p = enc.to_local(player.global_position)
		check(loc_p.x > -11.1 and loc_p.x < 11.1 and loc_p.z > -11.9 and loc_p.z < 12.7, "perimeter %s wall contains player (pos=%s)" % [wt[2], str(loc_p)])

	# 5f. Solid cover pillar physically blocks energy pulse projectile
	player.global_position = enc.to_global(Vector3(-5.4, 0.08, 5.2))
	check(enc.activate_external(player), "activate for projectile obstacle block test")
	var obs_before: int = enc.obstacle_blocks_count
	check(enc.cast_energy_pulse(Vector3(0.0, 0.0, -1.0)), "fire pulse directly into southwest cover pillar")
	for i in range(ceili(0.45 * float(hz))):
		enc.step_encounter(dt, player)
	check(enc.obstacle_blocks_count > obs_before, "cover pillar physically blocks energy pulse (blocks=%d)" % enc.obstacle_blocks_count)

	# ------------------------------------------------------------------
	# 6. REAL-CONTROL VICTORY (ZERO direct HP edits or direct damage calls)
	#    Steer player via move_and_slide() and use ONLY cast_energy_pulse,
	#    cast_arcane_shield, and cast_dash until both villains organically
	#    traverse alert -> chase -> retreat -> defeated and phase == victory.
	# ------------------------------------------------------------------
	player.global_position = enc.to_global(Vector3(0.0, 0.08, 4.6))
	check(enc.activate_external(player), "activate real-control victory run")
	var used_dash_v: bool = false
	var used_shield_v: bool = false
	var max_combat_steps: int = ceili(36.0 * float(hz))
	for step_i in range(max_combat_steps):
		if enc.phase in ["victory", "defeat"]:
			break
		# Choose closest active villain (focus Kael first so Vesper also triggers partner retreat)
		var target_v: CharacterBody3D = enc.kael if enc.kael.state != "defeated" else enc.vesper
		var to_v := Vector3(target_v.global_position.x - player.global_position.x, 0.0, target_v.global_position.z - player.global_position.z)
		var dist_v: float = to_v.length()
		var dir_v: Vector3 = to_v / maxf(dist_v, 0.001)

		# Stay near Elian (to protect him and pull Vesper agro) while keeping clear line of sight
		var desired_local := Vector3(2.4 if target_v == enc.vesper else -2.2, 0.08, 2.8)
		var desired_world: Vector3 = enc.to_global(desired_local)
		var move_v := Vector3(desired_world.x - player.global_position.x, 0.0, desired_world.z - player.global_position.z)
		if move_v.length() < 0.35:
			move_v = Vector3.ZERO

		if enc.phase == "combat":
			# Use real arcane shield whenever off cooldown and a villain is telegraphing or shooting
			if enc.shield_cd <= 0.0 and enc.player_energy >= enc.SHIELD_COST and (enc.kael.telegraph_active or enc.vesper.telegraph_active or not used_shield_v):
				if enc.cast_arcane_shield():
					used_shield_v = true
			# Use real dash at least once to evade/reposition
			if not used_dash_v and enc.dash_cd <= 0.0 and enc.player_energy >= enc.DASH_COST and enc.shield_timer <= 0.0:
				if enc.cast_dash(Vector3(1.0, 0.0, 0.0), dir_v):
					used_dash_v = true
			# Fire real energy pulse when clear of solid obstacles
			if enc.pulse_cd <= 0.0 and enc.player_energy >= enc.PULSE_COST:
				var p_origin: Vector3 = player.global_position + Vector3(0.0, 1.15, 0.0)
				if not enc._segment_hits_obstacle(p_origin, target_v.global_position + Vector3(0.0, 1.15, 0.0)):
					enc.cast_energy_pulse(dir_v)

		_step_player_and_encounter(enc, player, move_v, 4.4, dt)

	# Let kneel animation settle for 0.45 s
	for i in range(ceili(0.45 * float(hz))):
		enc.step_encounter(dt, player)

	check(enc.phase == "victory" and enc.outcome == "victory", "real-control combat ends in victory (phase=%s, kael=%.0f, vesper=%.0f, p_hp=%.0f, c_hp=%.0f)" % [enc.phase, enc.kael.hp, enc.vesper.hp, enc.player_hp, enc.citizen_hp])
	check(enc.hits_landed >= 8 and enc.pulses_fired >= 8, "victory achieved via real energy pulses (pulses=%d hits=%d)" % [enc.pulses_fired, enc.hits_landed])
	check(used_shield_v and used_dash_v, "shield and dash both exercised in real combat")
	check(enc.blocks_count >= 1, "arcane shield organically blocked >=1 real villain projectile (blocks=%d)" % enc.blocks_count)
	check(enc.kael.visited_states.alert and enc.kael.visited_states.chase and enc.kael.visited_states.retreat and enc.kael.visited_states.defeated, "Kael traversed alert/chase/retreat/defeated organically")
	check(enc.vesper.visited_states.alert and enc.vesper.visited_states.chase and enc.vesper.visited_states.retreat and enc.vesper.visited_states.defeated, "Vesper traversed alert/chase/retreat/defeated organically")
	check(enc.kael.visual_root.position.y < -0.22 and enc.vesper.visual_root.position.y < -0.22, "defeated villains kneel in containment")
	check(enc.kael.containment_ring.visible and enc.vesper.containment_ring.visible, "containment rings visible on victory")

	# ------------------------------------------------------------------
	# 7. REAL-COMBAT DEFEAT #1: player_down (ZERO direct HP/damage calls)
	#    Stand close to Elian without shielding/dashing so villain shots
	#    organically reduce player_hp from 100 to 0.
	# ------------------------------------------------------------------
	player.global_position = enc.to_global(Vector3(0.0, 0.08, 4.1))
	check(enc.activate_external(player), "activate real-combat player_down run")
	for step_i in range(ceili(28.0 * float(hz))):
		if enc.phase in ["victory", "defeat"]:
			break
		_step_player_and_encounter(enc, player, Vector3.ZERO, 0.0, dt)
	check(enc.phase == "defeat" and enc.outcome == "defeat" and enc.defeat_reason == "player_down", "real villain projectiles organically trigger defeat (player_down): got phase=%s reason=%s p_hp=%.1f c_hp=%.1f" % [enc.phase, enc.defeat_reason, enc.player_hp, enc.citizen_hp])
	check(enc.player_hp <= 0.0 and enc.citizen_hp > 0.0, "player_down leaves Elian alive while player fell")

	# ------------------------------------------------------------------
	# 8. REAL-COMBAT DEFEAT #2: citizen_lost (ZERO direct HP/damage calls)
	#    Player stays in east flank (x ~ 6.0, z ~ 1.5: > 5.0 m from Elian,
	#    ~6.8 m from relay << DISENGAGE_RANGE) and survives Kael using real
	#    shield & lateral movement while leaving Elian unguarded so Vesper's
	#    real projectiles organically defeat Elian.
	# ------------------------------------------------------------------
	player.global_position = enc.to_global(Vector3(6.2, 0.08, 1.5))
	check(enc.activate_external(player), "activate real-combat citizen_lost run")
	for step_i in range(ceili(45.0 * float(hz))):
		if enc.phase in ["victory", "defeat"]:
			break
		var t_ang: float = float(step_i) * dt * 1.4
		var patrol_local := Vector3(6.4 + cos(t_ang) * 0.7, 0.08, 1.5 + sin(t_ang) * 1.1)
		var patrol_world: Vector3 = enc.to_global(patrol_local)
		var move_p := Vector3(patrol_world.x - player.global_position.x, 0.0, patrol_world.z - player.global_position.z)
		if enc.phase == "combat":
			if enc.shield_cd <= 0.0 and enc.player_energy >= enc.SHIELD_COST:
				enc.cast_arcane_shield()
			elif enc.dash_cd <= 0.0 and enc.player_energy >= enc.DASH_COST and enc.kael.telegraph_active and enc.shield_timer <= 0.0:
				enc.cast_dash(Vector3(0.0, 0.0, 1.0 if player.global_position.z < enc.to_global(Vector3(0, 0, 1.5)).z else -1.0), Vector3.LEFT)
		_step_player_and_encounter(enc, player, move_p, 4.4, dt)
	check(enc.phase == "defeat" and enc.outcome == "defeat" and enc.defeat_reason == "citizen_lost", "Vesper's real projectiles organically trigger defeat (citizen_lost): got phase=%s reason=%s p_hp=%.1f c_hp=%.1f" % [enc.phase, enc.defeat_reason, enc.player_hp, enc.citizen_hp])
	check(enc.citizen_hp <= 0.0 and enc.player_hp > 0.0, "citizen_lost occurred with player alive while Elian fell")

	print("GREY_VEIL_BUDGET [%dHz] tris=%d surfs=%d kael_tris=%d vesper_tris=%d max_vfx_pool=%d obs_blocks=%d" % [
		hz, enc.triangle_count, enc.surface_count, enc.kael.model_triangles, enc.vesper.model_triangles,
		enc.PROJECTILE_POOL_SIZE + enc.RING_POOL_SIZE, enc.obstacle_blocks_count
	])
	var status := "PASS" if failures == 0 else "FAIL"
	print("%s grey_veil_encounter_smoke [%dHz]: checks=%d failures=%d (desktop headless; no Android FPS measurement)" % [status, hz, checks, failures])
	enc.queue_free()
	player.queue_free()
	quit(0 if failures == 0 else 1)
