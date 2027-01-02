extends Node3D
## Presentation-only single-surface sky cloud canopy for Aurora (AG-062-CIELO R2).
## Reuses the existing ProceduralSkyMaterial sky_cover texture (0 new textures,
## 0 lights, 0 shadows, 0 colliders). Disabled in Ahorro (0), 1-tap shader in
## Equilibrado (1), and 3-tap integer-periodic parallax shader in Alto (2).

const DOME_RADIUS := 76.0
const SEGMENTS := 24
const RINGS := 7
const MIN_ELEV_RAD := 0.075
const TOP_RING_RAD := PI * 0.44
const MAX_BUDGET_TRIANGLES := 600
const MAX_BUDGET_SURFACES := 2

const EQUIL_SHADER_CODE := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D cloud_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform float gloom = 0.0;
uniform float wetness = 0.0;
uniform float break_glow = 0.0;
uniform float drift_u = 0.0;
uniform vec3 sun_dir = vec3(0.45, 0.72, -0.52);
uniform vec3 lit_color : source_color = vec3(0.95, 0.96, 0.98);
uniform vec3 shade_color : source_color = vec3(0.56, 0.62, 0.70);
uniform vec3 break_tint : source_color = vec3(0.96, 0.78, 0.62);
uniform float opacity_scale = 0.76;

varying vec3 v_dir;

void vertex() {
	v_dir = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float elev = clamp(d.y, 0.0, 1.0);
	float az = atan(d.x, -d.z) / 6.28318530718 + 0.5;
	float v_eq = acos(elev) / 3.14159265;
	float pole_blend = smoothstep(0.72, 0.96, elev);
	float v_main = clamp(mix(v_eq * 0.94, 0.015, pole_blend * 0.75), 0.0, 0.46);
	float mip = mix(0.55, 3.4, pole_blend);

	// Single texture read per fragment in Equilibrado (1-tap, exact integer period az*1.0).
	vec4 c1 = textureLod(cloud_tex, vec2(fract(az + drift_u), v_main), mip);

	float horizon_fade = smoothstep(0.08, 0.25, elev);
	float coverage = mix(0.46, 0.96, gloom);
	float raw_alpha = mix(c1.a, mix(0.24, 0.62, gloom), pole_blend * 0.55);
	float density = smoothstep(0.14 - gloom * 0.09, 0.76, raw_alpha * coverage + gloom * 0.22);
	float sun_dot = clamp(dot(d, normalize(sun_dir)), 0.0, 1.0);
	float rim = pow(sun_dot, 3.0) * (0.42 + break_glow * 0.52);
	float light_mix = clamp(0.32 + elev * 0.34 + rim - density * (0.28 + gloom * 0.20), 0.0, 1.0);

	vec3 base_lit = mix(lit_color, break_tint, break_glow * (0.35 + sun_dot * 0.45));
	vec3 col = mix(shade_color, base_lit, light_mix);
	float alpha = density * horizon_fade * mix(0.44, 0.88, gloom) * opacity_scale;
	alpha = clamp(alpha + break_glow * density * horizon_fade * 0.14, 0.0, 0.90);

	ALBEDO = col;
	ALPHA = alpha;
}
"""

const ALTO_SHADER_CODE := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D cloud_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform float gloom = 0.0;
uniform float wetness = 0.0;
uniform float break_glow = 0.0;
uniform float drift_u = 0.0;
uniform vec3 sun_dir = vec3(0.45, 0.72, -0.52);
uniform vec3 lit_color : source_color = vec3(0.96, 0.97, 0.99);
uniform vec3 shade_color : source_color = vec3(0.50, 0.56, 0.65);
uniform vec3 break_tint : source_color = vec3(0.97, 0.77, 0.58);
uniform float opacity_scale = 0.92;

varying vec3 v_dir;

void vertex() {
	v_dir = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float elev = clamp(d.y, 0.0, 1.0);
	float az = atan(d.x, -d.z) / 6.28318530718 + 0.5;
	float v_eq = acos(elev) / 3.14159265;
	float pole_blend = smoothstep(0.70, 0.95, elev);
	float pole_fade = 1.0 - pole_blend;
	float v_main = clamp(mix(v_eq * 0.94, 0.015, pole_blend * 0.78), 0.0, 0.46);
	float mip = mix(0.45, 3.6, pole_blend);

	// Tap 1: primary deck (exact integer period az * 1.0).
	vec4 c1 = textureLod(cloud_tex, vec2(fract(az + drift_u), v_main), mip);

	// Tap 2: secondary parallax deck (exact integer period az * 2.0, faded smoothly at zenith pole).
	float u2 = fract(az * 2.0 + drift_u * 1.65 + 0.37);
	float v2 = clamp(v_main * 0.90 + 0.024, 0.0, 0.45);
	vec4 c2 = textureLod(cloud_tex, vec2(u2, v2), mip + 0.35);

	// Tap 3: directional sun-offset tap for cloud self-shadowing and silver/copper lining.
	vec3 sdir = normalize(sun_dir);
	float sun_az = atan(sdir.x, -sdir.z) / 6.28318530718 + 0.5;
	float az_diff = fract(sun_az - az + 0.5) - 0.5;
	float u_off = clamp(az_diff, -0.028, 0.028) * pole_fade;
	float v_off = clamp((acos(clamp(sdir.y, 0.0, 1.0)) / 3.14159265 - v_main) * 0.08, -0.022, 0.022) * pole_fade;
	vec4 c_sun = textureLod(cloud_tex, vec2(fract(az + drift_u + u_off), clamp(v_main + v_off, 0.0, 0.46)), mip + 0.40);

	float horizon_fade = smoothstep(0.08, 0.24, elev);
	float combined = mix(c1.a, max(c1.a * 0.78 + c2.a * 0.52, c1.a), pole_fade * 0.85);
	combined = mix(combined, mix(0.24, 0.66, gloom), pole_blend * 0.60);
	float coverage = mix(0.52, 1.04, gloom);
	float density = smoothstep(0.12 - gloom * 0.09, 0.74, combined * coverage + gloom * 0.24);

	float sun_dot = clamp(dot(d, sdir), 0.0, 1.0);
	float forward_scatter = pow(sun_dot, 4.0) * (0.48 + break_glow * 0.62);
	float thickness_lit = clamp(density - c_sun.a * (0.58 + gloom * 0.16), 0.0, 1.0) * pole_fade + 0.25 * pole_blend;
	float light_mix = clamp(0.28 + elev * 0.28 + thickness_lit * 0.52 + forward_scatter - density * (0.24 + gloom * 0.22), 0.0, 1.0);

	vec3 base_lit = mix(lit_color, break_tint, break_glow * (0.42 + sun_dot * 0.48));
	vec3 deep_shade = mix(shade_color, shade_color * vec3(0.84, 0.86, 0.90), gloom * 0.65);
	vec3 col = mix(deep_shade, base_lit, light_mix);
	col += break_tint * forward_scatter * break_glow * (0.32 * (1.0 - density * 0.45));

	float alpha = density * horizon_fade * mix(0.48, 0.92, gloom) * opacity_scale;
	alpha = clamp(alpha + break_glow * density * horizon_fade * 0.16, 0.0, 0.93);

	ALBEDO = col;
	ALPHA = alpha;
}
"""

var dome_mesh_node: MeshInstance3D
var _equil_material: ShaderMaterial
var _alto_material: ShaderMaterial
var _active_material: ShaderMaterial
var _shared_cloud_texture: Texture2D

var current_mode: int = 1
var suspended: bool = false
var triangles: int = 0
var surfaces: int = 0
var active_triangles: int = 0
var active_surfaces: int = 0
var active_texture_reads_per_fragment: int = 0
var zenith_gap_meters: float = 0.0
var mesh_rebuild_count: int = 0
var scheduled_update_count: int = 0
var profile_refresh_count: int = 0
var drift_phase: float = 0.0

var _last_phase: float = 0.0
var _last_gloom: float = 0.0
var _last_wetness: float = 0.0
var _last_break: float = 0.0
var _last_sun_dir: Vector3 = Vector3(0.45, 0.72, -0.52)


func setup(cloud_texture: Texture2D) -> void:
	name = "AuroraCloudCanopy"
	_shared_cloud_texture = cloud_texture

	var equil_shader := Shader.new()
	equil_shader.code = EQUIL_SHADER_CODE
	_equil_material = ShaderMaterial.new()
	_equil_material.shader = equil_shader
	if _shared_cloud_texture != null:
		_equil_material.set_shader_parameter("cloud_tex", _shared_cloud_texture)

	var alto_shader := Shader.new()
	alto_shader.code = ALTO_SHADER_CODE
	_alto_material = ShaderMaterial.new()
	_alto_material.shader = alto_shader
	if _shared_cloud_texture != null:
		_alto_material.set_shader_parameter("cloud_tex", _shared_cloud_texture)

	var dome_mesh := _build_dome_mesh()
	mesh_rebuild_count += 1

	dome_mesh_node = MeshInstance3D.new()
	dome_mesh_node.name = "CloudDomeMesh"
	dome_mesh_node.mesh = dome_mesh
	dome_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_mesh_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	dome_mesh_node.extra_cull_margin = 16.0
	dome_mesh_node.visible = false
	add_child(dome_mesh_node)

	_apply_mode_material(current_mode)


func _build_dome_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_elevs: Array[float] = []
	for r in range(RINGS + 1):
		var t: float = float(r) / float(RINGS)
		ring_elevs.append(lerpf(MIN_ELEV_RAD, TOP_RING_RAD, t))

	var tri_count := 0
	for r in range(RINGS):
		var phi0: float = ring_elevs[r]
		var phi1: float = ring_elevs[r + 1]
		var y0: float = sin(phi0) * DOME_RADIUS
		var rad0: float = cos(phi0) * DOME_RADIUS
		var y1: float = sin(phi1) * DOME_RADIUS
		var rad1: float = cos(phi1) * DOME_RADIUS
		for s in range(SEGMENTS):
			var a0: float = TAU * float(s) / float(SEGMENTS)
			var a1: float = TAU * float(s + 1) / float(SEGMENTS)
			var p00 := Vector3(sin(a0) * rad0, y0, -cos(a0) * rad0)
			var p10 := Vector3(sin(a1) * rad0, y0, -cos(a1) * rad0)
			var p01 := Vector3(sin(a0) * rad1, y1, -cos(a0) * rad1)
			var p11 := Vector3(sin(a1) * rad1, y1, -cos(a1) * rad1)
			# Inward-facing winding (two triangles per quad)
			st.add_vertex(p00)
			st.add_vertex(p01)
			st.add_vertex(p11)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p10)
			tri_count += 2

	# Watertight zenith pole fan closing directly to exact apex (0, DOME_RADIUS, 0)
	var phi_top: float = ring_elevs[RINGS]
	var y_top: float = sin(phi_top) * DOME_RADIUS
	var rad_top: float = cos(phi_top) * DOME_RADIUS
	var apex := Vector3(0.0, DOME_RADIUS, 0.0)
	for s in range(SEGMENTS):
		var a0: float = TAU * float(s) / float(SEGMENTS)
		var a1: float = TAU * float(s + 1) / float(SEGMENTS)
		var pt0 := Vector3(sin(a0) * rad_top, y_top, -cos(a0) * rad_top)
		var pt1 := Vector3(sin(a1) * rad_top, y_top, -cos(a1) * rad_top)
		st.add_vertex(pt0)
		st.add_vertex(apex)
		st.add_vertex(pt1)
		tri_count += 1

	var mesh := st.commit()
	triangles = tri_count
	surfaces = mesh.get_surface_count()
	zenith_gap_meters = apex.distance_to(Vector3(0.0, DOME_RADIUS, 0.0))
	return mesh


func _apply_mode_material(mode: int) -> void:
	current_mode = clampi(mode, 0, 2)
	if not is_instance_valid(dome_mesh_node):
		return
	if current_mode == 0:
		dome_mesh_node.visible = false
		dome_mesh_node.material_override = null
		_active_material = null
		active_triangles = 0
		active_surfaces = 0
		active_texture_reads_per_fragment = 0
	elif current_mode == 1:
		_active_material = _equil_material
		dome_mesh_node.material_override = _equil_material
		dome_mesh_node.visible = true
		active_triangles = triangles
		active_surfaces = surfaces
		active_texture_reads_per_fragment = 1
	else:
		_active_material = _alto_material
		dome_mesh_node.material_override = _alto_material
		dome_mesh_node.visible = true
		active_triangles = triangles
		active_surfaces = surfaces
		active_texture_reads_per_fragment = 3


func set_quality_mode(mode: int) -> void:
	var clamped: int = clampi(mode, 0, 2)
	if clamped == current_mode and is_instance_valid(dome_mesh_node):
		return
	_apply_mode_material(clamped)
	if _active_material != null:
		_push_uniforms(_last_gloom, _last_wetness, _last_break, _last_sun_dir)
	profile_refresh_count += 1


func set_suspended(is_suspended: bool) -> void:
	suspended = is_suspended


func follow_anchor(anchor_pos: Vector3) -> void:
	if not is_inside_tree() or not is_instance_valid(dome_mesh_node) or not dome_mesh_node.visible:
		return
	if suspended:
		return
	global_position = Vector3(anchor_pos.x, 0.0, anchor_pos.z)


func apply_state(phase: float, gloom: float, wetness: float, break_glow: float, sun_dir: Vector3, is_scheduled: bool = true, allow_while_suspended: bool = false) -> void:
	if suspended and not allow_while_suspended:
		return
	_last_phase = phase
	_last_gloom = gloom
	_last_wetness = wetness
	_last_break = break_glow
	_last_sun_dir = sun_dir.normalized() if sun_dir.length_squared() > 0.0001 else Vector3(0.45, 0.72, -0.52)

	if current_mode == 0 or _active_material == null:
		if is_scheduled:
			scheduled_update_count += 1
		else:
			profile_refresh_count += 1
		return

	if not suspended:
		drift_phase = fposmod(phase / 78.0, 1.0)
	_push_uniforms(_last_gloom, _last_wetness, _last_break, _last_sun_dir)
	if is_scheduled:
		scheduled_update_count += 1
	else:
		profile_refresh_count += 1


func _push_uniforms(gloom: float, wetness: float, break_glow: float, sun_dir: Vector3) -> void:
	if _active_material == null:
		return
	var lit_col := Color(0.95, 0.96, 0.98).lerp(Color(0.56, 0.61, 0.68), gloom)
	var shade_col := Color(0.60, 0.68, 0.78).lerp(Color(0.24, 0.28, 0.35), gloom)
	var break_col := Color(0.97, 0.77, 0.58)
	_active_material.set_shader_parameter("gloom", gloom)
	_active_material.set_shader_parameter("wetness", wetness)
	_active_material.set_shader_parameter("break_glow", break_glow)
	_active_material.set_shader_parameter("drift_u", drift_phase)
	_active_material.set_shader_parameter("sun_dir", sun_dir)
	_active_material.set_shader_parameter("lit_color", lit_col)
	_active_material.set_shader_parameter("shade_color", shade_col)
	_active_material.set_shader_parameter("break_tint", break_col)
	_active_material.set_shader_parameter("opacity_scale", 0.78 if current_mode == 1 else 0.92)


func get_budget_report() -> Dictionary:
	return {
		"mode": current_mode,
		"triangles": triangles,
		"surfaces": surfaces,
		"active_triangles": active_triangles,
		"active_surfaces": active_surfaces,
		"texture_reads_per_fragment": active_texture_reads_per_fragment,
		"zenith_gap_meters": zenith_gap_meters,
		"mesh_rebuild_count": mesh_rebuild_count,
		"scheduled_update_count": scheduled_update_count,
		"profile_refresh_count": profile_refresh_count,
		"reuses_sky_cover_texture": _shared_cloud_texture != null,
	}
