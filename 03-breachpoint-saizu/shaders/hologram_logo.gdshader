shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Diegetic sci-fi holographic projection shader for the UIN Saizu logo.
// Uses animated scanlines, subtle glitch bands, power flicker, and Fresnel rim glow.

uniform sampler2D logo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 hologram_tint : source_color = vec4(0.18, 0.98, 0.78, 1.0);
uniform float logo_color_preserve : hint_range(0.0, 1.0) = 0.65;
uniform float emission_strength : hint_range(0.2, 5.0) = 1.85;
uniform float base_opacity : hint_range(0.1, 1.0) = 0.88;

uniform float scanline_density : hint_range(10.0, 260.0) = 120.0;
uniform float scanline_speed : hint_range(-10.0, 10.0) = 2.8;
uniform float scanline_strength : hint_range(0.0, 0.8) = 0.26;

uniform float glitch_intensity : hint_range(0.0, 0.05) = 0.008;
uniform float glitch_speed : hint_range(0.0, 12.0) = 3.0;
uniform float flicker_strength : hint_range(0.0, 0.4) = 0.07;

uniform float fresnel_power : hint_range(0.5, 6.0) = 2.0;
uniform float fresnel_boost : hint_range(0.0, 2.0) = 0.55;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = UV;

	// Periodic thin horizontal hologram interference band
	float time_step = floor(TIME * glitch_speed);
	float glitch_trigger = step(0.82, hash11(time_step * 17.3));
	float band_center = hash11(time_step * 5.7);
	float band_mask = smoothstep(0.06, 0.0, abs(uv.y - band_center));
	float glitch_shift = (hash11(floor(uv.y * 28.0) + time_step) - 0.5) * 2.0;
	uv.x += glitch_shift * glitch_intensity * band_mask * glitch_trigger;

	// Sample logo cleanly inside [0, 1] bounds
	float in_bounds = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec4 tex = texture(logo_texture, clamp(uv, vec2(0.0), vec2(1.0)));
	float logo_alpha = tex.a * in_bounds;

	// Animated horizontal scanlines + rising energy sweep
	float scan = 0.5 + 0.5 * sin(uv.y * scanline_density + TIME * scanline_speed);
	float scan_factor = mix(1.0, 0.65 + 0.35 * scan, scanline_strength);

	float sweep_pos = fract(TIME * 0.28);
	float sweep_glow = smoothstep(0.14, 0.0, abs(uv.y - sweep_pos)) * 0.45;

	// Subtle facility-lockdown power flicker
	float flicker = 1.0 - flicker_strength * (0.5 + 0.5 * sin(TIME * 23.0) * sin(TIME * 7.3));

	// Fresnel edge glow (double-sided friendly via abs)
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), fresnel_power);

	// Blend original UIN Saizu crest colors with sci-fi cyan-emerald holo tint
	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 mono_holo = hologram_tint.rgb * (0.45 + 0.9 * luma);
	vec3 preserved = tex.rgb * mix(vec3(1.0), hologram_tint.rgb * 1.15, 0.18);
	vec3 base_col = mix(mono_holo, preserved, logo_color_preserve);

	vec3 final_col = (base_col + hologram_tint.rgb * (sweep_glow + fresnel * fresnel_boost)) * scan_factor * flicker;

	ALBEDO = final_col * emission_strength;
	ALPHA = clamp(logo_alpha * base_opacity * (0.85 + 0.15 * scan) * flicker, 0.0, 1.0);
}
