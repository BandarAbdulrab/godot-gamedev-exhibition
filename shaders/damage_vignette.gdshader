shader_type canvas_item;
// Lightweight radial screen-edge damage vignette for BREACHPOINT: SAIZU (Milestone 4).
// Zero texture fetches — keeps 1080p60 locked on RTX 3050.

uniform vec4 vignette_color : source_color = vec4(0.76, 0.04, 0.04, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float inner_radius : hint_range(0.1, 0.9) = 0.36;
uniform float outer_radius : hint_range(0.4, 1.4) = 1.04;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(1.18, 1.0);
	float dist = length(centered) * 1.42;
	float edge = smoothstep(inner_radius, outer_radius, dist);
	float alpha = clamp(edge * (intensity * 0.72 + flash_amount * 0.58), 0.0, 0.88);
	vec3 col = mix(vignette_color.rgb, vec3(1.0, 0.14, 0.1), flash_amount * 0.45);
	COLOR = vec4(col, alpha);
}
