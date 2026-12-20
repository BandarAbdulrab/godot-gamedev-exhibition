shader_type spatial;
render_mode specular_schlick_ggx, diffuse_burley;

// ============================================================
//  FAST MOBILE OCEAN SHADER - Godot 4.x (Zero SCREEN_TEXTURE copy)
//  Keeps Gerstner waves, animated ripples, crest foam, SSS & sky
//  reflections at a fraction of the fragment cost for Android GPUs.
// ============================================================

group_uniforms colors;
uniform vec4 DEEP_COL : source_color = vec4(0.01, 0.09, 0.20, 1.0);
uniform vec4 SHALLOW_COL : source_color = vec4(0.06, 0.52, 0.58, 1.0);
uniform vec4 FOAM_COL : source_color = vec4(0.93, 0.97, 0.98, 1.0);
uniform vec4 SSS_COL : source_color = vec4(0.10, 0.75, 0.55, 1.0);

group_uniforms waves;
uniform vec4 wave_a = vec4(1.0, 0.25, 0.15, 50.0);
uniform vec4 wave_b = vec4(0.6, 1.0, 0.12, 28.0);
uniform vec4 wave_c = vec4(-0.4, 0.9, 0.10, 15.0);
uniform float wave_speed = 1.0;
uniform float choppiness : hint_range(0.0, 2.0) = 1.0;

group_uniforms detail;
uniform float normal_scale = 0.35;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.25;
uniform float detail_fade_start = 45.0;
uniform float detail_fade_end = 150.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.05;

group_uniforms foam;
uniform float foam_scale = 0.6;
uniform float crest_foam_threshold : hint_range(0.0, 1.0) = 0.55;
uniform float crest_foam_strength : hint_range(0.0, 1.0) = 0.8;

group_uniforms sss;
uniform vec2 sss_height_range = vec2(0.2, 1.2);
uniform float sss_strength = 0.6;

varying vec3 v_world_pos;
varying vec3 v_normal;
varying float v_jacobian;
varying float v_height;

void gerstner(vec4 w, vec2 p, float t, inout vec3 disp, inout vec3 tang, inout vec3 binorm) {
	vec2 d = normalize(w.xy);
	float steep = w.z * choppiness;
	float k = TAU / w.w;
	float c = sqrt(9.81 / k);
	float f = k * (dot(d, p) - c * t);
	float a = steep / k;
	float s = sin(f);
	float co = cos(f);

	disp.x += d.x * a * co;
	disp.z += d.y * a * co;
	disp.y += a * s;

	tang += vec3(-d.x * d.x * steep * s, d.x * steep * co, -d.x * d.y * steep * s);
	binorm += vec3(-d.x * d.y * steep * s, d.y * steep * co, -d.y * d.y * steep * s);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 disp = vec3(0.0);
	vec3 tang = vec3(1.0, 0.0, 0.0);
	vec3 binorm = vec3(0.0, 0.0, 1.0);
	float t = TIME * wave_speed;

	gerstner(wave_a, wp.xz, t, disp, tang, binorm);
	gerstner(wave_b, wp.xz, t, disp, tang, binorm);
	gerstner(wave_c, wp.xz, t, disp, tang, binorm);

	VERTEX += disp;
	v_world_pos = wp + disp;
	v_normal = normalize(cross(binorm, tang));
	v_jacobian = tang.x * binorm.z - tang.z * binorm.x;
	v_height = disp.y;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y);
}

void fragment() {
	float t = TIME;
	float dist = length(VERTEX);
	float detail_fade = 1.0 - smoothstep(detail_fade_start, detail_fade_end, dist);
	vec2 p = v_world_pos.xz;

	// Fast analytic dual-wave ripples (replaces 24 procedural fbm calls)
	vec3 n = v_normal;
	if (detail_fade > 0.01) {
		vec2 p1 = p * (normal_scale * 2.1) + vec2(t * 0.55, t * 0.35);
		vec2 p2 = p * (normal_scale * 3.8) + vec2(-t * 0.72, t * 0.48);
		vec2 g = vec2(
			cos(p1.x + sin(p1.y)) * 0.65 + cos(p2.x - sin(p2.y)) * 0.35,
			cos(p1.y + sin(p1.x)) * 0.65 + cos(p2.y + sin(p2.x)) * 0.35
		);
		n = normalize(v_normal + vec3(-g.x, 0.0, -g.y) * normal_strength * 0.45 * detail_fade);
	}

	vec3 view_n = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float ndv = clamp(dot(view_n, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);

	// Water body color using wave elevation + view angle
	float shallow_mix = clamp(0.28 + v_height * 0.35 + fresnel * 0.25, 0.0, 1.0);
	vec3 col = mix(DEEP_COL.rgb, SHALLOW_COL.rgb, shallow_mix);

	// Subsurface scattering on wave crests
	float sss = smoothstep(sss_height_range.x, sss_height_range.y, v_height) * (1.0 - ndv);
	col += SSS_COL.rgb * sss * sss_strength;

	// Lightweight crest foam (single vnoise evaluation)
	float crest = 1.0 - smoothstep(crest_foam_threshold - 0.16, crest_foam_threshold, v_jacobian);
	float foam = 0.0;
	if (crest > 0.01) {
		float fn = vnoise(p * foam_scale * 1.4 + vec2(t * 0.12, -t * 0.09));
		foam = clamp(crest * smoothstep(0.32, 0.72, fn) * crest_foam_strength, 0.0, 1.0);
	}

	ALBEDO = FOAM_COL.rgb * foam;
	EMISSION = col * (1.0 - foam);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ROUGHNESS = mix(mix(roughness, 0.22, 1.0 - detail_fade), 0.9, foam);
	NORMAL = view_n;
}
