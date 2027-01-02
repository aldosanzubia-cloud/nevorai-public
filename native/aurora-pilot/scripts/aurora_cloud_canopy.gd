extends Node3D
## AG-062-CIELO: seamless single-surface directional-lit cloud dome driven
## strictly by Aurora's existing 78 s weather cycle and reusing the already-loaded
## res://assets/terrain/aurora-cloud-cover-v72.png texture (0 new textures/atlases,
## 0 lights, 0 shadows, 0 colliders, 0 stacked transparencies, 0 volumetric fog,
## 0 per-frame mesh rebuilds).
## Budget:
##   - Ahorro (0):      0 active triangles / 0 active surfaces (hidden)
##   - Equilibrado (1): 384 active triangles / 1 surface (single-shell dome, <= 600 tris / <= 2 surfs)
##   - Alto (2):        384 active triangles / 1 surface (full multi-layer directional shading)

const MAX_TRIANGLES := 600
const MAX_SURFACES := 2
const CYCLE_SECONDS := 78.0
const CLOUD_TEX_PATH := "res://assets/terrain/aurora-cloud-cover-v72.png"

const CLOUD_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_front;

uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float coverage : hint_range(0.0, 1.0) = 0.25;
uniform float density : hint_range(0.0, 1.0) = 0.45;
uniform float detail_mix : hint_range(0.0, 1.0) = 1.0;
uniform float drift_u = 0.0;
uniform float drift_v = 0.0;
uniform vec3 lit_color : source_color = vec3(0.98, 0.96, 0.91);
uniform vec3 mid_color : source_color = vec3(0.76, 0.81, 0.86);
uniform vec3 shadow_color : source_color = vec3(0.46, 0.54, 0.63);
uniform vec3 rim_color : source_color = vec3(1.0, 0.88, 0.72);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float horizon_mist : hint_range(0.0, 1.0) = 0.18;
uniform vec3 horizon_tint : source_color = vec3(0.68, 0.76, 0.78);

varying vec3 v_dir;

void vertex() {
	v_dir = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float elev = clamp(d.y, 0.0, 1.0);
	float az = atan(d.x, -d.z) / 6.2831853 + 0.5;
	// Map upper hemisphere smoothly into the top cloud band of aurora-cloud-cover-v72.png (v in 0.02..0.46)
	float v_band = mix(0.44, 0.04, pow(elev, 0.72));

	// Primary rolling cloud deck (seamless periodic drift along real rain wind)
	vec2 uv1 = vec2(fract(az * 1.0 + drift_u), clamp(v_band + drift_v * 0.06, 0.02, 0.46));
	vec4 s1 = texture(cloud_tex, uv1);
	float m1 = clamp((1.0 - dot(s1.rgb, vec3(0.30, 0.59, 0.11))) * 3.8 * s1.a + s1.a * 0.35, 0.0, 1.0);

	// Secondary counter-scaled upper/lower deck (enabled at higher weight in Alto)
	vec2 uv2 = vec2(fract(az * 1.5 - drift_u * 0.6 + 0.31), clamp(v_band * 0.84 + 0.05, 0.02, 0.46));
	vec4 s2 = texture(cloud_tex, uv2);
	float m2 = clamp((1.0 - dot(s2.rgb, vec3(0.30, 0.59, 0.11))) * 3.6 * s2.a + s2.a * 0.32, 0.0, 1.0);

	float raw_cloud = mix(m1, clamp(m1 * 0.68 + m2 * 0.56, 0.0, 1.0), detail_mix);

	// Directional sun-side sample for cloud-top silver/copper rim vs shadowed storm belly
	vec2 uv_sun = vec2(fract(uv1.x + 0.018), clamp(uv1.y - 0.016, 0.02, 0.46));
	vec4 s_sun = texture(cloud_tex, uv_sun);
	float m_sun = clamp((1.0 - dot(s_sun.rgb, vec3(0.30, 0.59, 0.11))) * 3.8 * s_sun.a + s_sun.a * 0.35, 0.0, 1.0);

	// Dynamic coverage threshold expands clouds cleanly from clear -> overcast -> storm -> drying
	float lo = mix(0.62, 0.10, coverage);
	float hi = mix(0.95, 0.58, coverage);
	float shape = smoothstep(lo, hi, raw_cloud);

	// Height-graded self-shadowing: darker undersides near lower storm bases, brighter crests up high
	float light_grad = clamp((raw_cloud - m_sun) * 2.2 + 0.52 + elev * 0.28, 0.0, 1.0);
	float belly = smoothstep(0.18, 0.88, raw_cloud) * (1.0 - elev * 0.45);
	vec3 col = mix(shadow_color, mid_color, smoothstep(0.12, 0.62, light_grad));
	col = mix(col, lit_color, smoothstep(0.55, 0.96, light_grad) * (1.0 - belly * 0.45));

	// Directional sun alignment for Aurora warm mineral/copper cloud rims
	vec3 sun_dir = normalize(vec3(0.404, 0.755, 0.516));
	float sun_align = pow(clamp(dot(d, sun_dir) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	float edge_rim = shape * (1.0 - smoothstep(0.45, 0.95, shape)) * 2.4;
	col = mix(col, rim_color, clamp((edge_rim * 0.55 + sun_align * 0.55) * rim_strength, 0.0, 0.75));

	// Subtle horizon haze integration so clouds emerge naturally above the skyline without hard cuts
	float hor_fade = smoothstep(0.025, 0.22, elev);
	float zenith_soft = 1.0 - smoothstep(0.86, 0.995, elev) * 0.25;
	col = mix(horizon_tint, col, smoothstep(0.04, 0.30, elev));

	float mist_band = (1.0 - smoothstep(0.05, 0.26, elev)) * smoothstep(0.01, 0.07, elev) * horizon_mist;
	float alpha = clamp(shape * density * hor_fade * zenith_soft + mist_band, 0.0, 0.92);

	ALBEDO = col;
	ALPHA = alpha;
}
"""

var mounted := false
var quality_mode := 1
var suspended := false
var total_triangles := 0
var active_triangles := 0
var active_surfaces := 0
var update_count := 0
var mesh_rebuild_count := 0

var dome_node: MeshInstance3D
var dome_material: ShaderMaterial
var cloud_texture: Texture2D

var _last_signature := Vector4(-1.0, -1.0, -1.0, -1.0)
var _last_mode := -1
var _last_pulse := -1.0


func setup() -> bool:
	if mounted:
		return true
	cloud_texture = load(CLOUD_TEX_PATH) as Texture2D
	if cloud_texture == null:
		return false

	name = "AuroraCloudCanopy"

	var shader := Shader.new()
	shader.code = CLOUD_SHADER_CODE
	dome_material = ShaderMaterial.new()
	dome_material.shader = shader
	dome_material.render_priority = -10
	dome_material.set_shader_parameter("cloud_tex", cloud_texture)

	var built: Dictionary = _build_dome_mesh(76.0, 24, 8)
	total_triangles = int(built.triangles)
	if total_triangles <= 0 or total_triangles > MAX_TRIANGLES:
		return false

	dome_node = MeshInstance3D.new()
	dome_node.name = "LayeredCloudDome"
	dome_node.mesh = built.mesh
	dome_node.material_override = dome_material
	dome_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_node.extra_cull_margin = 16.0
	add_child(dome_node)

	mesh_rebuild_count = 1
	mounted = true
	apply_state(0.0, 0.0, 0.0, 0.0, 1, 0.0, Vector3.ZERO, true)
	return true


func set_suspended(flag: bool) -> void:
	suspended = flag


func apply_state(phase: float, gloom: float, rain: float, wetness: float, mode: int, light_pulse: float, anchor_pos: Vector3, force: bool = false) -> void:
	if not mounted or not is_instance_valid(dome_node) or dome_material == null:
		return
	var clamped_mode := clampi(mode, 0, 2)
	quality_mode = clamped_mode
	if suspended and not force:
		return

	if anchor_pos.is_finite():
		var horiz := Vector3(anchor_pos.x, 0.0, anchor_pos.z)
		if is_inside_tree():
			global_position = horiz
		else:
			position = horiz

	if clamped_mode == 0:
		# Ahorro: strictly zero extra triangles, zero extra surfaces, zero shader cost
		var changed_off := dome_node.visible or _last_mode != 0
		dome_node.visible = false
		active_triangles = 0
		active_surfaces = 0
		if changed_off:
			_last_mode = 0
			update_count += 1
		return

	var sig := Vector4(
		snappedf(gloom, 0.002),
		snappedf(rain, 0.002),
		snappedf(wetness, 0.002),
		snappedf(fposmod(phase, CYCLE_SECONDS), 0.15)
	)
	var pulse_q := snappedf(clampf(light_pulse, 0.0, 0.12), 0.005)
	if not force and sig == _last_signature and clamped_mode == _last_mode and is_equal_approx(pulse_q, _last_pulse):
		return
	_last_signature = sig
	_last_mode = clamped_mode
	_last_pulse = pulse_q
	update_count += 1

	dome_node.visible = true
	active_triangles = total_triangles
	active_surfaces = 1

	# Post-storm copper sunbreak peaks while ground is wet and storm gloom lifts
	var post_storm := clampf(wetness * (1.0 - gloom) * 1.4, 0.0, 1.0)
	var storm_mass := clampf(gloom * 0.72 + rain * 0.28, 0.0, 1.0)

	# Seamless periodic drift: exact 0.0 at t=0 and t=78 s
	var cycle_t := fposmod(phase, CYCLE_SECONDS) / CYCLE_SECONDS
	var drift_u := sin(cycle_t * TAU) * 0.075
	var drift_v := (1.0 - cos(cycle_t * TAU)) * 0.22

	var coverage := clampf(0.18 + gloom * 0.58 + rain * 0.24 + post_storm * 0.30, 0.15, 0.98)
	var density := clampf(0.32 + gloom * 0.45 + rain * 0.18 + post_storm * 0.36, 0.28, 0.94)
	var detail_mix := 0.55 if clamped_mode == 1 else 1.0

	# Cohesive Aurora mineral / slate / copper cloud palette across all 4 phases
	var lit_col := Color(0.99, 0.97, 0.92).lerp(Color(0.76, 0.80, 0.85), smoothstep(0.0, 0.72, gloom))
	lit_col = lit_col.lerp(Color(0.50, 0.56, 0.64), smoothstep(0.25, 1.0, rain))
	lit_col = lit_col.lerp(Color(1.0, 0.86, 0.66), post_storm * 0.88)

	var mid_col := Color(0.80, 0.86, 0.90).lerp(Color(0.45, 0.52, 0.60), smoothstep(0.0, 0.80, gloom))
	mid_col = mid_col.lerp(Color(0.31, 0.37, 0.45), smoothstep(0.20, 1.0, rain))
	mid_col = mid_col.lerp(Color(0.82, 0.74, 0.65), post_storm * 0.76)

	var shad_col := Color(0.56, 0.65, 0.74).lerp(Color(0.26, 0.33, 0.41), smoothstep(0.0, 0.80, gloom))
	shad_col = shad_col.lerp(Color(0.15, 0.20, 0.27), smoothstep(0.20, 1.0, rain))
	shad_col = shad_col.lerp(Color(0.44, 0.49, 0.57), post_storm * 0.62)

	var rim_col := Color(1.0, 0.94, 0.82).lerp(Color(0.82, 0.86, 0.90), gloom).lerp(Color(1.0, 0.78, 0.48), post_storm * 0.92)
	var rim_str := lerpf(0.28, 0.16, storm_mass) + post_storm * 0.68

	if pulse_q > 0.001:
		# Subtle bounded lightning cloud-rim illumination (zero full-screen flash, off in Ahorro)
		var boost := pulse_q * 0.75
		lit_col = Color(minf(1.0, lit_col.r + boost * 0.85), minf(1.0, lit_col.g + boost * 0.92), minf(1.0, lit_col.b + boost))
		rim_str = minf(0.85, rim_str + pulse_q * 2.2)

	var hor_tint := Color(0.72, 0.83, 0.82).lerp(Color(0.42, 0.49, 0.56), gloom).lerp(Color(0.82, 0.81, 0.73), post_storm * 0.55)
	var hor_mist := clampf(gloom * 0.28 + rain * 0.14 + post_storm * 0.18, 0.0, 0.42)

	dome_material.set_shader_parameter("coverage", coverage)
	dome_material.set_shader_parameter("density", density)
	dome_material.set_shader_parameter("detail_mix", detail_mix)
	dome_material.set_shader_parameter("drift_u", drift_u)
	dome_material.set_shader_parameter("drift_v", drift_v)
	dome_material.set_shader_parameter("lit_color", Vector3(lit_col.r, lit_col.g, lit_col.b))
	dome_material.set_shader_parameter("mid_color", Vector3(mid_col.r, mid_col.g, mid_col.b))
	dome_material.set_shader_parameter("shadow_color", Vector3(shad_col.r, shad_col.g, shad_col.b))
	dome_material.set_shader_parameter("rim_color", Vector3(rim_col.r, rim_col.g, rim_col.b))
	dome_material.set_shader_parameter("rim_strength", rim_str)
	dome_material.set_shader_parameter("horizon_mist", hor_mist)
	dome_material.set_shader_parameter("horizon_tint", Vector3(hor_tint.r, hor_tint.g, hor_tint.b))


func get_budget_report() -> Dictionary:
	return {
		"mounted": mounted,
		"mode": quality_mode,
		"max_triangles": total_triangles,
		"active_triangles": active_triangles,
		"active_surfaces": active_surfaces,
		"max_surfaces": MAX_SURFACES,
		"new_textures": 0,
		"reused_texture": CLOUD_TEX_PATH,
		"new_lights": 0,
		"shadow_casters": 0,
		"colliders": 0,
		"stacked_transparencies": 0,
		"update_count": update_count,
		"mesh_rebuild_count": mesh_rebuild_count,
	}


func _build_dome_mesh(radius: float, segs: int, rings: int) -> Dictionary:
	# Single smooth inward-facing upper hemisphere shell (segs*rings*2 = 384 tris, 1 surface)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := 0
	for r in range(rings):
		var t0 := float(r) / float(rings)
		var t1 := float(r + 1) / float(rings)
		var phi0 := lerpf(0.0, PI * 0.495, t0)
		var phi1 := lerpf(0.0, PI * 0.495, t1)
		var y0 := sin(phi0) * radius
		var rad0 := cos(phi0) * radius
		var y1 := sin(phi1) * radius
		var rad1 := cos(phi1) * radius
		for s in range(segs):
			var a0 := TAU * float(s) / float(segs)
			var a1 := TAU * float(s + 1) / float(segs)
			var p00 := Vector3(sin(a0) * rad0, y0, -cos(a0) * rad0)
			var p10 := Vector3(sin(a1) * rad0, y0, -cos(a1) * rad0)
			var p11 := Vector3(sin(a1) * rad1, y1, -cos(a1) * rad1)
			var p01 := Vector3(sin(a0) * rad1, y1, -cos(a0) * rad1)
			# Outward-wound so cull_front renders the interior sky dome cleanly
			for v in [p00, p10, p11, p00, p11, p01]:
				st.set_normal(v.normalized())
				st.add_vertex(v)
			tris += 2
	return {"mesh": st.commit(), "triangles": tris}
