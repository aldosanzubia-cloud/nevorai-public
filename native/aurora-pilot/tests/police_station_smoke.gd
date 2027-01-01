extends SceneTree
## Smoke & adversarial physics test for the standalone Aurora Police Station.
## Runs at 60 Hz by default or 30 Hz when passed "-- 30".
## Verifies geometry/material/LOD budgets, Compatibility constraints, coverage
## predicates, marker clearances, continuous walking routes, automatic sliding
## doors, closing-sweep NPC safety, and camera SpringArm clearance.

var hz: int = 60
var demo: Node3D
var st: Node3D
var space: PhysicsDirectSpaceState3D
var checks: int = 0
var walked: float = 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] in ["30", "60"]:
		hz = int(args[0])
	Engine.physics_ticks_per_second = hz
	call_deferred("_run")


func req(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error("FAIL [%dHz]: %s" % [hz, msg])
		quit(1)
		assert(ok, msg)


func wait_s(seconds: float) -> void:
	var n := maxi(1, ceili(seconds * float(hz)))
	for i in range(n):
		await physics_frame


func walk_to(target_xz: Vector2, timeout_s: float = 10.0, tol: float = 0.28) -> void:
	var steps := ceili(timeout_s * float(hz))
	var prev: Vector3 = demo.avatar.global_position
	var reached := false
	for i in range(steps):
		var cur: Vector3 = demo.avatar.global_position
		var delta_xz := Vector2(target_xz.x - cur.x, target_xz.y - cur.z)
		if delta_xz.length() <= tol:
			reached = true
			break
		var dir := delta_xz.normalized()
		# yaw = 0 moves along -Z for move.y = -1; set yaw=0 and pass world XZ directly
		demo.set_look_angles(0.0, -0.18)
		demo.set_move_input(dir * (0.95 if delta_xz.length() > 0.7 else 0.55))
		await physics_frame
		var step_d: float = prev.distance_to(demo.avatar.global_position)
		req(step_d < 0.35, "continuous movement without teleport (step=%.3f at %s)" % [step_d, str(demo.avatar.global_position)])
		walked += step_d
		prev = demo.avatar.global_position
	demo.clear_scripted_move()
	await wait_s(0.25)
	req(reached, "walk reached %s (ended at %s)" % [str(target_xz), str(demo.avatar.global_position)])
	req(demo.avatar.is_on_floor(), "avatar grounded at milestone %s" % str(demo.avatar.global_position))


func ray_door(p0: Vector3, p1: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(p0, p1, 1))


func wait_door_state(door: Node3D, want_open: bool, limit_s: float, label: String) -> void:
	var ok := false
	var steps := ceili(limit_s * float(hz))
	for i in range(steps):
		await physics_frame
		if want_open and door.is_open():
			ok = true
			break
		if (not want_open) and door.is_closed():
			ok = true
			break
	req(ok, label + " (opening=%.2f)" % door.opening)


func _audit_geometry_and_compatibility() -> void:
	req(st.triangles_near > st.triangles_far and st.triangles_far > 0, "explicit near/far LOD triangle reduction")
	req(st.surface_count <= 24, "bounded surfaces (got %d)" % st.surface_count)
	req(st.collider_count >= 25, "solid architectural colliders (got %d)" % st.collider_count)
	var drop_pct: float = 100.0 * float(st.triangles_near - st.triangles_far) / float(st.triangles_near)
	var det_drop_pct: float = 100.0 * float(st._detail_near_tris - st._detail_far_tris) / float(maxi(1, st._detail_near_tris))
	req(det_drop_pct >= 30.0, "detail LOD batch shrinks >= 30%% (got %.1f%%)" % det_drop_pct)

	# Verify Compatibility-only rendering & zero dynamic shadow lights
	req(demo.env_resource.ssao_enabled == false, "SSAO disabled")
	req(demo.env_resource.volumetric_fog_enabled == false, "volumetric fog disabled")
	var omni_count := 0
	for node in st.find_children("*", "OmniLight3D", true, false):
		var l: OmniLight3D = node
		omni_count += 1
		req(not l.shadow_enabled, "OmniLight3D %s has shadows disabled" % l.name)
	req(omni_count == 2, "expected 2 shadowless ambient fills")

	# Verify all mesh instances are non-empty and all textures reuse res://assets/scans/
	var meshes := st.find_children("*", "MeshInstance3D", true, false)
	req(meshes.size() >= 5, "station contains batched meshes and door panels")
	for mi: MeshInstance3D in meshes:
		req(mi.mesh != null and mi.mesh.get_surface_count() > 0, "non-empty mesh on " + mi.name)
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = mat
				for tex: Texture2D in [sm.albedo_texture, sm.normal_texture, sm.roughness_texture]:
					if tex != null:
						req(tex.resource_path.begins_with("res://assets/scans/"), "reused scan asset only: " + tex.resource_path)

	print(
		"BUDGET [%dHz] near=%d far=%d (-%.1f%% total, -%.1f%% detail batch) base=%d det_near=%d det_far=%d doors=%d surfaces=%d colliders=%d"
		% [hz, st.triangles_near, st.triangles_far, drop_pct, det_drop_pct, st._base_triangles, st._detail_near_tris, st._detail_far_tris, st._door_tris, st.surface_count, st.collider_count]
	)


func _audit_coverage_and_markers() -> void:
	# Covered / inside / compact checks
	var interior_pts := [
		Vector3(-0.80, 0.16, 1.10),   # lobby center
		Vector3(-4.10, 0.16, 1.20),   # waiting area
		Vector3(-3.65, 0.16, -2.55),  # behind reception
		Vector3(3.20, 0.16, 0.70),    # office
	]
	for p: Vector3 in interior_pts:
		req(st.covered(p), "covered interior " + str(p))
		req(st.inside_building(p), "inside_building " + str(p))
		var above := Vector3(p.x, 4.60, p.z)
		var below := Vector3(p.x, -0.50, p.z)
		req(not st.covered(above), "roof top excluded " + str(above))
		req(not st.covered(below), "below floor excluded " + str(below))
		var ceil_hit := ray_door(p + Vector3.UP * 1.9, p + Vector3.UP * 4.5)
		req(not ceil_hit.is_empty(), "solid ceiling/skylight above " + str(p))

	req(st.inside_compact_room(Vector3(3.20, 0.16, 0.70)), "office is compact room")
	req(not st.inside_compact_room(Vector3(-0.80, 0.16, 1.10)), "lobby is not compact room")
	req(st.covered(Vector3(-0.80, 0.16, 5.20)) and not st.inside_building(Vector3(-0.80, 0.16, 5.20)), "portico covered exterior")
	req(st.covered(Vector3(8.10, 0.04, -0.60)) and not st.inside_building(Vector3(8.10, 0.04, -0.60)), "patrol bay covered exterior")
	req(not st.covered(Vector3(-0.80, 0.0, 10.60)), "open plaza not covered")
	req(not st.covered(Vector3(-6.48, 0.16, 3.50)), "solid outer wall excluded")

	# ServicePoints (8) & PatrolPoints (8) capsule clearance + firm floor
	var svc: Dictionary = st.get_service_points()
	var patrol: Array[Marker3D] = st.get_patrol_points()
	var bays: Array[Marker3D] = st.get_parking_bays()
	req(svc.size() == 8, "8 ServicePoints prepared")
	req(patrol.size() == 8, "8 PatrolPoints prepared")
	req(bays.size() == 3, "3 ParkingPoints prepared (2 bays + driveway entry)")

	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.65
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1

	var all_person_markers: Array[Marker3D] = []
	for mk in svc.values():
		all_person_markers.append(mk)
	all_person_markers.append_array(patrol)

	for mk: Marker3D in all_person_markers:
		var gp: Vector3 = mk.global_position
		var hit := ray_door(gp + Vector3.UP * 0.4, gp - Vector3.UP * 0.35)
		req(not hit.is_empty(), "floor under marker " + mk.name)
		q.transform = Transform3D(Basis.IDENTITY, Vector3(gp.x, hit.position.y + 0.86, gp.z))
		var hits := space.intersect_shape(q, 4)
		req(hits.is_empty(), "marker %s clear of solids (hits=%s)" % [mk.name, str(hits.map(func(h): return h.collider.name))])

	# Parking bays (PatrolBay01 & PatrolBay02) full vehicle box clearance
	var vbox := BoxShape3D.new()
	vbox.size = Vector3(1.65, 1.80, 4.20)
	var vq := PhysicsShapeQueryParameters3D.new()
	vq.shape = vbox
	vq.collision_mask = 1
	var bay_checked := 0
	for mk: Marker3D in bays:
		if mk.get_meta("vehicle_class", "") == "patrol_unit":
			var gp: Vector3 = mk.global_position
			var hit := ray_door(gp + Vector3.UP * 0.5, gp - Vector3.UP * 0.3)
			req(not hit.is_empty(), "deck under bay " + mk.name)
			vq.transform = Transform3D(Basis.IDENTITY, Vector3(gp.x, hit.position.y + 0.96, gp.z))
			var vhits := space.intersect_shape(vq, 4)
			req(vhits.is_empty(), "patrol bay %s clear for vehicle (hits=%s)" % [mk.name, str(vhits.map(func(h): return h.collider.name))])
			bay_checked += 1
	req(bay_checked == 2, "verified 2 vehicle patrol bays")


func _audit_lod_hysteresis() -> void:
	# Detach auto-observer update while testing exact thresholds
	var orig_obs: Node3D = st._observer
	var orig_cam: Camera3D = st._camera
	var probe := Node3D.new()
	root.add_child(probe)
	st._observer = probe
	st._camera = null

	# Ahorro (0): enter far >= 20.0, exit near <= 16.5, lights OFF
	st.set_quality_mode(0)
	for l: OmniLight3D in st._lights:
		req(not l.visible, "interior OmniLight3D off in Ahorro")
	probe.global_position = Vector3(0.0, 0.0, 12.0)
	st._update_lod(true)
	req(not st.lod_far_active and st.selected_triangles == st.triangles_near, "Ahorro near at 12m")
	probe.global_position = Vector3(0.0, 0.0, 21.0)
	st._update_lod(false)
	req(st.lod_far_active and st.selected_triangles == st.triangles_far, "Ahorro enters far at 21m")
	probe.global_position = Vector3(0.0, 0.0, 18.0)
	st._update_lod(false)
	req(st.lod_far_active, "Ahorro hysteresis holds far at 18m")
	probe.global_position = Vector3(0.0, 0.0, 16.0)
	st._update_lod(false)
	req(not st.lod_far_active, "Ahorro returns near at 16m")

	# Equilibrado (1): enter far >= 30.0, exit near <= 25.0, lights ON
	st.set_quality_mode(1)
	for l: OmniLight3D in st._lights:
		req(l.visible, "interior OmniLight3D on in Equilibrado")
	probe.global_position = Vector3(0.0, 0.0, 26.0)
	st._update_lod(false)
	req(not st.lod_far_active, "Equilibrado near at 26m")
	probe.global_position = Vector3(0.0, 0.0, 31.0)
	st._update_lod(false)
	req(st.lod_far_active, "Equilibrado enters far at 31m")
	probe.global_position = Vector3(0.0, 0.0, 27.0)
	st._update_lod(false)
	req(st.lod_far_active, "Equilibrado hysteresis holds far at 27m")
	probe.global_position = Vector3(0.0, 0.0, 24.5)
	st._update_lod(false)
	req(not st.lod_far_active, "Equilibrado returns near at 24.5m")

	# Alto (2): always near
	st.set_quality_mode(2)
	probe.global_position = Vector3(0.0, 0.0, 60.0)
	st._update_lod(false)
	req(not st.lod_far_active and st.selected_triangles == st.triangles_near, "Alto always near at 60m")

	st.set_quality_mode(1)
	st._observer = orig_obs
	st._camera = orig_cam
	st._update_lod(true)
	probe.queue_free()


func _probe_office_camera() -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.075
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.collision_mask = 1
	var old_yaw: float = demo.yaw
	var old_pitch: float = demo.pitch
	for i in range(12):
		demo.set_look_angles(TAU * float(i) / 12.0, -0.18)
		await wait_s(0.18)
		q.transform = Transform3D(Basis.IDENTITY, demo.get_camera_world_position())
		var hits := space.intersect_shape(q, 4)
		req(hits.is_empty(), "office camera clear at yaw=%.2f (hits=%s)" % [demo.yaw, str(hits.map(func(h): return h.collider.name))])
		req(demo.camera.global_position.distance_to(demo.pivot.global_position) > 0.06, "camera non-collapsed inside office")
	demo.set_look_angles(old_yaw, old_pitch)
	await wait_s(0.2)


func _audit_npc_closing_sweep_safety() -> void:
	var fdoor: Node3D = st.front_door
	# First verify door starts closed or let it open by placing an NPC far?
	# Move player out to plaza so doors close cleanly
	await walk_to(Vector2(-0.80, 9.20), 10.0)
	await wait_door_state(fdoor, false, 4.5, "front door closes after exit")

	# Spawn a dummy NPC on collision layer 4 to trigger opening, then step into sweep edge
	var npc := CharacterBody3D.new()
	npc.name = "DummyOfficerNPC"
	npc.collision_layer = 4
	npc.collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.23
	cap.height = 1.65
	cs.shape = cap
	cs.position.y = 0.825
	npc.add_child(cs)
	demo.add_child(npc)

	npc.global_position = Vector3(-0.80, 0.16, 5.05)
	await wait_door_state(fdoor, true, 2.5, "front door opens for NPC")

	# Place NPC outside sensor box (depth 2.35 -> half 1.175) temporarily so door starts closing,
	# then place NPC right inside the closing leaf path (x=-1.15, z=4.28) to confirm closing_blocked!
	npc.global_position = Vector3(-0.80, 0.16, 12.0)
	var before_blk: int = fdoor.closing_blocked
	# Wait until closing stroke begins (after CLOSE_DELAY=1.35s)
	var closing_started := false
	for i in range(ceili(2.5 * float(hz))):
		await physics_frame
		if fdoor.opening < 0.96 and fdoor.opening > 0.25:
			closing_started = true
			break
	req(closing_started, "front door began closing after clear delay")
	# Put NPC right in the leaf pocket path edge (not colliding with leaf yet, just inside sweep margin)
	npc.global_position = Vector3(-1.32, 0.16, 4.38)
	await wait_s(0.25)
	req(fdoor.opening > 0.15, "door does not crush or close through NPC")
	# Reopen check
	npc.global_position = Vector3(-0.80, 0.16, 4.28)
	await wait_door_state(fdoor, true, 2.0, "door reopens safely for NPC in threshold")
	npc.queue_free()
	await wait_door_state(fdoor, false, 4.5, "door closes after NPC leaves")
	# Explicitly note closing_blocked observed or reopened cleanly
	print("DOOR_SAFETY front initiated_open=%d closing_blocked=%d (before=%d)" % [fdoor.initiated_open, fdoor.closing_blocked, before_blk])


func _run() -> void:
	demo = load("res://scenes/police_station_demo.tscn").instantiate()
	root.add_child(demo)
	await wait_s(0.6)
	st = demo.station
	space = demo.avatar.get_world_3d().direct_space_state

	_audit_geometry_and_compatibility()
	_audit_coverage_and_markers()
	_audit_lod_hysteresis()

	# Initial doors must physically block raycasts through portals
	req(st.front_door.is_closed(), "front door starts closed")
	req(st.patrol_door.is_closed(), "patrol door starts closed")
	req(not ray_door(Vector3(-0.80, 1.3, 5.5), Vector3(-0.80, 1.3, 3.0)).is_empty(), "front door blocks raycast when closed")
	req(not ray_door(Vector3(7.2, 1.3, 0.7), Vector3(5.0, 1.3, 0.7)).is_empty(), "patrol door blocks raycast when closed")

	# Continuous physical walkthrough:
	# 1. Up front ramp -> auto-open front door -> Lobby center
	await walk_to(Vector2(-0.80, 1.10), 10.0)
	req(st.front_door.is_open(), "front door opened automatically on approach")
	req(st.inside_building(demo.avatar.global_position), "player inside building in lobby")
	req("Pasillo" in st.zone_name(demo.avatar.global_position), "lobby zone name")

	# 2. Waiting Area check
	await walk_to(Vector2(-4.10, 1.20), 8.0)
	req("Sala de espera" in st.zone_name(demo.avatar.global_position), "waiting area zone name")

	# 3. Front of Reception desk -> around west staff aisle (1.26 m wide) -> behind Reception
	await walk_to(Vector2(-5.70, 0.20), 8.0)
	await walk_to(Vector2(-5.70, -2.55), 8.0)
	await walk_to(Vector2(-3.65, -2.55), 8.0)
	req("Recepción" in st.zone_name(demo.avatar.global_position), "reception zone name")

	# 4. Return around west aisle -> lobby -> through 2.00 m arch into Tactical Office
	await walk_to(Vector2(-5.70, -2.55), 8.0)
	await walk_to(Vector2(-5.70, 0.70), 8.0)
	await walk_to(Vector2(0.80, 0.70), 10.0)
	await walk_to(Vector2(3.20, 0.70), 8.0)
	req(st.inside_compact_room(demo.avatar.global_position), "inside tactical office compact room")
	req("Oficina táctica" in st.zone_name(demo.avatar.global_position), "office zone name")
	await wait_s(0.45)
	req(demo.arm.spring_length < 1.9, "camera rig pulls in inside compact office (got %.2f)" % demo.arm.spring_length)
	await _probe_office_camera()

	# 5. Exit through side automatic patrol door onto carport walkway & patrol bays
	await walk_to(Vector2(5.30, 0.70), 6.0)
	await wait_door_state(st.patrol_door, true, 2.0, "patrol side door opens automatically")
	await walk_to(Vector2(7.60, 0.70), 8.0)
	await walk_to(Vector2(8.10, -0.60), 6.0)
	req(st.covered(demo.avatar.global_position) and not st.inside_building(demo.avatar.global_position), "in covered patrol bay")
	req("Bahía de patrullas" in st.zone_name(demo.avatar.global_position), "patrol bay zone name")

	# 6. Step to PatrolBay02 (4.67 m from side door, outside 3.1 m sensor) and confirm close
	await walk_to(Vector2(10.75, -0.60), 6.0)
	await wait_door_state(st.patrol_door, false, 4.5, "patrol door closes when cleared")

	# 7. Walk around front plaza & run NPC door safety sweep check
	await walk_to(Vector2(10.75, 7.60), 10.0)
	await walk_to(Vector2(-0.80, 7.60), 12.0)
	await _audit_npc_closing_sweep_safety()

	print("PASS police_station_smoke [%dHz]: checks=%d walked=%.2fm near=%d far=%d surfs=%d cols=%d" % [
		hz, checks, walked, st.triangles_near, st.triangles_far, st.surface_count, st.collider_count
	])
	quit(0)
