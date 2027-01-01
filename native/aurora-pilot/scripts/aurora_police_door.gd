extends Node3D
## Reusable physical sliding glass portal for the Aurora Police Station.
## Supports X-aligned (e.g. 2-leaf main entrance) and Z-aligned (e.g. 1-leaf
## patrol bay door) openings. Never imparts platform velocity and guards
## every closing sweep against player/NPC bodies (collision_mask = 6).

const DEPTH: float = 0.044
const OPEN_TIME: float = 0.65
const CLOSE_TIME: float = 0.95
const CLOSE_DELAY: float = 1.35
const PLAYER_TRIGGER_DISTANCE: float = 3.1
const ACTOR_MASK: int = 6
const SWEEP_MARGIN: float = 0.08
const FRAME_SIDE: float = 0.052
const FRAME_RAIL: float = 0.058

var axis_is_x: bool = true
var portal_center: Vector3 = Vector3.ZERO
var opening_span: float = 2.4
var leaf_width: float = 1.2
var bottom_y: float = 0.16
var top_y: float = 2.76
var slide_signs: Array[float] = [-1.0, 1.0]
var metal_color: Color = Color("#2e4452")
var glass_color: Color = Color(0.56, 0.77, 0.88, 0.36)

var leaves: Array[StaticBody3D] = []
var closed_offsets: Array[float] = []
var open_offsets: Array[float] = []
var observer: Node3D
var enabled: bool = true

var opening: float = 0.0
var clear_time: float = 0.0
var initiated_open: int = 0
var closing_blocked: int = 0
var door_triangles: int = 0
var door_surfaces: int = 0

var _query_box := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _configured: bool = false
var _panel_size := Vector3.ONE
var _rail_mesh_inst: MeshInstance3D


func configure_portal(
	p_axis_is_x: bool,
	p_center: Vector3,
	p_opening_span: float,
	p_bottom_y: float,
	p_top_y: float,
	p_slide_signs: Array,
	p_metal_col: Color = Color("#2e4452"),
	p_glass_col: Color = Color(0.56, 0.77, 0.88, 0.36)
) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	leaves.clear()
	closed_offsets.clear()
	open_offsets.clear()
	door_triangles = 0
	door_surfaces = 0

	axis_is_x = p_axis_is_x
	portal_center = p_center
	opening_span = p_opening_span
	bottom_y = p_bottom_y
	top_y = p_top_y
	slide_signs.clear()
	for s in p_slide_signs:
		slide_signs.append(float(s))
	metal_color = p_metal_col
	glass_color = p_glass_col
	position = Vector3(p_center.x, 0.0, p_center.z)

	var count: int = maxi(1, slide_signs.size())
	leaf_width = opening_span / float(count)
	var height: float = top_y - bottom_y
	var panel_y: float = (bottom_y + top_y) * 0.5
	_panel_size = Vector3(leaf_width + 0.008, height, DEPTH) if axis_is_x else Vector3(DEPTH, height, leaf_width + 0.008)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = metal_color
	metal_mat.metallic = 0.42
	metal_mat.roughness = 0.40

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = glass_color
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.16
	glass_mat.metallic = 0.08
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var panel_mesh := _build_panel_mesh(metal_mat, glass_mat, height)
	var box := BoxShape3D.new()
	box.size = _panel_size

	for i in range(count):
		var c_off: float = -opening_span * 0.5 + leaf_width * (float(i) + 0.5)
		var sign_dir: float = slide_signs[i]
		var o_off: float = sign_dir * (opening_span * 0.5 + leaf_width * 0.5 + 0.05)
		closed_offsets.append(c_off)
		open_offsets.append(o_off)

		var leaf := StaticBody3D.new()
		leaf.name = "DoorLeaf%d" % i
		leaf.collision_layer = 1
		leaf.collision_mask = ACTOR_MASK
		leaf.position = Vector3(c_off, panel_y, 0.0) if axis_is_x else Vector3(0.0, panel_y, c_off)
		add_child(leaf)

		var col := CollisionShape3D.new()
		col.shape = box
		leaf.add_child(col)

		var art := MeshInstance3D.new()
		art.name = "PanelArt"
		art.mesh = panel_mesh
		art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.add_child(art)
		leaves.append(leaf)
		door_surfaces += panel_mesh.get_surface_count()

	var rail_len: float = opening_span + leaf_width * (2.0 if count > 1 else 1.15) + 0.24
	var rail_offset: float = 0.0 if count > 1 else slide_signs[0] * (leaf_width * 0.52)
	var rail_size := Vector3(rail_len, 0.11, 0.14) if axis_is_x else Vector3(0.14, 0.11, rail_len)
	var rail_center := Vector3(rail_offset, top_y + 0.058, 0.0) if axis_is_x else Vector3(0.0, top_y + 0.058, rail_offset)
	var sensor_size := Vector3(0.24, 0.055, 0.17) if axis_is_x else Vector3(0.17, 0.055, 0.24)
	var sensor_center := Vector3(0.0, top_y + 0.06, 0.0)

	var rail_st := SurfaceTool.new()
	rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rail_st.set_material(metal_mat)
	_append_box(rail_st, rail_center, rail_size)
	_append_box(rail_st, sensor_center, sensor_size)
	var rail_mesh := rail_st.commit()
	_rail_mesh_inst = MeshInstance3D.new()
	_rail_mesh_inst.name = "RailArt"
	_rail_mesh_inst.mesh = rail_mesh
	_rail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rail_mesh_inst)
	door_surfaces += 1

	_configured = true
	opening = 0.0
	clear_time = 0.0
	_apply_opening(0.0)
	_recompute_triangles(panel_mesh, rail_mesh, count)


func set_observer(actor: Node3D) -> void:
	observer = actor
	if _configured and is_instance_valid(observer) and is_inside_tree():
		var p := to_local(observer.global_position)
		var across: float = absf(p.z) if axis_is_x else absf(p.x)
		var along: float = absf(p.x) if axis_is_x else absf(p.z)
		if across < 0.45 and along < opening_span * 0.48 and p.y > bottom_y - 0.5 and p.y < top_y:
			_apply_opening(1.0)


func is_open() -> bool:
	return opening >= 0.88


func is_closed() -> bool:
	return opening <= 0.02


func _recompute_triangles(panel_mesh: ArrayMesh, rail_mesh: ArrayMesh, count: int) -> void:
	var panel_tris := 0
	for s in range(panel_mesh.get_surface_count()):
		var arr := panel_mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		panel_tris += verts.size() / 3
	var rail_tris := 0
	for s in range(rail_mesh.get_surface_count()):
		var arr := rail_mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		rail_tris += verts.size() / 3
	door_triangles = panel_tris * count + rail_tris


func _build_panel_mesh(metal_mat: Material, glass_mat: Material, height: float) -> ArrayMesh:
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	frame.set_material(metal_mat)
	for side: float in [-1.0, 1.0]:
		var stile_off: float = side * (leaf_width * 0.5 - FRAME_SIDE * 0.5)
		var rail_off: float = side * (height * 0.5 - FRAME_RAIL * 0.5)
		if axis_is_x:
			_append_box(frame, Vector3(stile_off, 0.0, 0.0), Vector3(FRAME_SIDE, height, DEPTH))
			_append_box(frame, Vector3(0.0, rail_off, 0.0), Vector3(leaf_width - FRAME_SIDE * 2.0, FRAME_RAIL, DEPTH))
		else:
			_append_box(frame, Vector3(0.0, 0.0, stile_off), Vector3(DEPTH, height, FRAME_SIDE))
			_append_box(frame, Vector3(0.0, rail_off, 0.0), Vector3(DEPTH, FRAME_RAIL, leaf_width - FRAME_SIDE * 2.0))
	# Horizontal midrail and bottom kickplate bar for modern civic realism.
	if axis_is_x:
		_append_box(frame, Vector3(0.0, -0.22, 0.0), Vector3(leaf_width - FRAME_SIDE * 2.0, 0.036, DEPTH))
		_append_box(frame, Vector3(0.0, -height * 0.5 + 0.14, 0.0), Vector3(leaf_width - FRAME_SIDE * 2.0, 0.12, DEPTH * 0.92))
	else:
		_append_box(frame, Vector3(0.0, -0.22, 0.0), Vector3(DEPTH, 0.036, leaf_width - FRAME_SIDE * 2.0))
		_append_box(frame, Vector3(0.0, -height * 0.5 + 0.14, 0.0), Vector3(DEPTH * 0.92, 0.12, leaf_width - FRAME_SIDE * 2.0))
	var mesh := frame.commit()

	var pane := SurfaceTool.new()
	pane.begin(Mesh.PRIMITIVE_TRIANGLES)
	pane.set_material(glass_mat)
	var hw: float = leaf_width * 0.5 - FRAME_SIDE
	var hh: float = height * 0.5 - FRAME_RAIL
	if axis_is_x:
		_append_quad(pane, Vector3.ZERO, Vector3(hw, 0.0, 0.0), Vector3(0.0, hh, 0.0), Vector3.BACK)
	else:
		_append_quad(pane, Vector3.ZERO, Vector3(0.0, 0.0, hw), Vector3(0.0, hh, 0.0), Vector3.RIGHT)
	pane.commit(mesh)
	return mesh


func _append_quad(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, n: Vector3) -> void:
	var pts := [c - u - v, c + u - v, c + u + v, c - u + v]
	var order := [0, 2, 1, 0, 3, 2] if u.cross(v).dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]
	for idx: int in order:
		st.set_normal(n)
		st.add_vertex(pts[idx])


func _append_box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	_append_quad(st, c + Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3(0, h.y, 0), Vector3.RIGHT)
	_append_quad(st, c - Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3(0, h.y, 0), Vector3.LEFT)
	_append_quad(st, c + Vector3(0, h.y, 0), Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3.UP)
	_append_quad(st, c - Vector3(0, h.y, 0), Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3.DOWN)
	_append_quad(st, c + Vector3(0, 0, h.z), Vector3(h.x, 0, 0), Vector3(0, h.y, 0), Vector3.BACK)
	_append_quad(st, c - Vector3(0, 0, h.z), Vector3(h.x, 0, 0), Vector3(0, h.y, 0), Vector3.FORWARD)


func _offset_at(i: int, f: float) -> float:
	return lerpf(closed_offsets[i], open_offsets[i], smoothstep(0.0, 1.0, f))


func _apply_opening(f: float) -> void:
	opening = clampf(f, 0.0, 1.0)
	for i in range(leaves.size()):
		if axis_is_x:
			leaves[i].position.x = _offset_at(i, opening)
		else:
			leaves[i].position.z = _offset_at(i, opening)


func _near_observer() -> bool:
	if not is_instance_valid(observer):
		return false
	var p := to_local(observer.global_position)
	if p.y < bottom_y - 0.8 or p.y > top_y + 0.6:
		return false
	var across: float = absf(p.z) if axis_is_x else absf(p.x)
	var along: float = absf(p.x) if axis_is_x else absf(p.z)
	return across <= PLAYER_TRIGGER_DISTANCE and along <= opening_span * 0.5 + 0.85


func _sensor_occupied() -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var height: float = top_y - bottom_y
	var sensor_size := (
		Vector3(opening_span + 0.70, height, 2.35)
		if axis_is_x
		else Vector3(2.35, height, opening_span + 0.70)
	)
	_query_box.size = sensor_size
	_query.shape = _query_box
	_query.collision_mask = ACTOR_MASK
	_query.exclude = []
	_query.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, (bottom_y + top_y) * 0.5, 0.0))
	return not space.intersect_shape(_query, 1).is_empty()


func _clear_sweep(target_f: float) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var height: float = top_y - bottom_y
	var panel_y: float = (bottom_y + top_y) * 0.5
	var opening_more: bool = target_f > opening
	for i in range(leaves.size()):
		var cur_off: float = _offset_at(i, opening)
		var next_off: float = _offset_at(i, target_f)
		var min_off: float
		var max_off: float
		if opening_more:
			# Only check the pocket edge the leaf is sliding into so someone standing
			# right against the closed center seam never jams the door shut.
			var dir: float = signf(open_offsets[i] - closed_offsets[i])
			if dir < 0.0:
				min_off = next_off - leaf_width * 0.5 - SWEEP_MARGIN
				max_off = cur_off - leaf_width * 0.5 + 0.02
			else:
				min_off = cur_off + leaf_width * 0.5 - 0.02
				max_off = next_off + leaf_width * 0.5 + SWEEP_MARGIN
		else:
			min_off = minf(cur_off, next_off) - leaf_width * 0.5 - SWEEP_MARGIN
			max_off = maxf(cur_off, next_off) + leaf_width * 0.5 + SWEEP_MARGIN
		var span: float = maxf(0.02, max_off - min_off)
		var mid: float = (min_off + max_off) * 0.5
		if axis_is_x:
			_query_box.size = Vector3(span, height, DEPTH + SWEEP_MARGIN * 2.0)
			_query.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(mid, panel_y, 0.0))
		else:
			_query_box.size = Vector3(DEPTH + SWEEP_MARGIN * 2.0, height, span)
			_query.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, panel_y, mid))
		_query.shape = _query_box
		_query.collision_mask = ACTOR_MASK
		_query.exclude = []
		if not space.intersect_shape(_query, 1).is_empty():
			return false
	return true


func _physics_process(dt: float) -> void:
	if not _configured or not enabled or leaves.is_empty():
		return
	var wanted := _near_observer() or _sensor_occupied()
	if wanted:
		clear_time = 0.0
		if opening <= 0.0:
			initiated_open += 1
	else:
		clear_time = minf(clear_time + dt, CLOSE_DELAY)
	var target: float = 1.0 if wanted or (clear_time < CLOSE_DELAY and opening > 0.0) else 0.0
	var duration: float = OPEN_TIME if target > opening else CLOSE_TIME
	var next: float = move_toward(opening, target, dt / duration)
	if is_equal_approx(next, opening):
		return
	if _clear_sweep(next):
		_apply_opening(next)
	elif next < opening:
		clear_time = 0.0
		closing_blocked += 1
