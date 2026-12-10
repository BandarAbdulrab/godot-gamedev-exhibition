shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_back;

// Brief emissive hit-flash overlay applied to enemy MeshInstance3D.material_overlay.
// Removed when flash_amount == 0.0 so idle enemies incur zero extra draw calls.
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float fresnel_power : hint_range(0.5, 5.0) = 2.0;
uniform float emission_boost : hint_range(1.0, 4.0) = 2.2;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), fresnel_power);
	float intensity = clamp(flash_amount * (0.72 + 0.55 * fresnel), 0.0, 1.0);
	ALBEDO = flash_color.rgb * emission_boost;
	ALPHA = intensity * flash_color.a;
}
