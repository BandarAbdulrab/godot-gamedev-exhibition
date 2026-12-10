shader_type sky;

// Grades the bright overcast Poly Haven HDRI (night_overcast.hdr) into a cohesive
// stormy midnight blue-slate sky that blends seamlessly into the arena's night fog.

uniform sampler2D panorama : filter_linear, source_color, hint_default_black;
uniform vec3 sky_tint : source_color = vec3(0.14, 0.24, 0.42);
uniform vec3 horizon_color : source_color = vec3(0.03, 0.06, 0.11);
uniform float sky_exposure : hint_range(0.01, 0.5) = 0.055;
uniform float cloud_contrast : hint_range(0.5, 2.5) = 1.35;
uniform float horizon_blend_height : hint_range(0.02, 0.6) = 0.24;

void sky() {
	vec3 hdr = texture(panorama, SKY_COORDS).rgb;

	// Compress very bright afternoon HDR clouds into moody nocturnal storm clouds
	vec3 graded = pow(max(hdr * sky_exposure, vec3(0.0)), vec3(cloud_contrast));
	vec3 night_clouds = graded * sky_tint * 2.2;

	// Blend smoothly into dark misty horizon near the perimeter walls
	float horizon_mask = smoothstep(-0.02, horizon_blend_height, EYEDIR.y);
	vec3 final_sky = mix(horizon_color, night_clouds, horizon_mask);

	// Keep lower hemisphere dark so ground reflections stay grounded
	float upper_mask = smoothstep(-0.15, 0.02, EYEDIR.y);
	COLOR = mix(horizon_color * 0.45, final_sky, upper_mask);
}
