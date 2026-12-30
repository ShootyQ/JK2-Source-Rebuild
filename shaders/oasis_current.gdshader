shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
#include "res://shaders/oasis_noise.gdshaderinc"

uniform float run_length = 6.0;
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	vec2 p = UV2;
	float radius = length(p * vec2(0.72, 1.0));
	// Flow slows naturally as the plunge current fans out into the main oasis pool
	float flow_decay = 1.0 - smoothstep(0.0, max(run_length, 1.0), p.y);
	vec2 drift = vec2(p.x, p.y - TIME * mix(1.15, 2.25, flow_decay));
	float eddy, ripple, fine, froth;
	current_detail(drift, eddy, ripple, fine, froth);

	// Outward concentric plunge boil rings + rushing directional foam streaks
	float rings = sin(radius * 10.5 - TIME * 7.5 + eddy * 4.5);
	float churn = 1.0 - smoothstep(0.35, 3.3, radius);
	float wake = smoothstep(-0.4, 2.4, p.y) * flow_decay * (1.0 - abs(UV.x));
	float streaks = smoothstep(0.58, 0.90, froth * 0.55 + fine * 0.45) * wake;
	float foam = smoothstep(0.62, 0.94, fine * 0.30 + froth * 0.42
		+ churn * 0.56 + rings * 0.14 * churn + streaks * 0.28);

	// Perturbed PBR water normal so the plunge stream catches real shadows, sun sparkle & sky reflections!
	vec2 slope = vec2((eddy - 0.5) * 0.22 + (fine - 0.5) * 0.16, (ripple - 0.5) * 0.28 + rings * 0.10 * churn);
	vec3 n_world = normalize(vec3(-slope.x * 1.35, 1.0, -slope.y * 1.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	vec3 world_view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float fresnel = 0.03 + 0.97 * pow(1.0 - clamp(dot(n_world, world_view), 0.0, 1.0), 4.0);

	// Screen-space refraction matched to main pool's Beer-Lambert turquoise-emerald palette (zero seam!)
	vec2 distortion = slope * 0.045 * (1.0 - foam * 0.65);
	vec2 refr_uv = clamp(SCREEN_UV + distortion, vec2(0.002), vec2(0.998));
	vec3 bed = textureLod(scene_color, refr_uv, 0.0).rgb;

	vec3 shallow_tint = vec3(0.08, 0.52, 0.50);
	vec3 deep_tint = vec3(0.014, 0.14, 0.16);
	vec3 foam_color = vec3(0.90, 0.96, 0.98);

	vec3 volume_col = mix(deep_tint, shallow_tint, 0.55 + 0.30 * churn);
	ALBEDO = mix(volume_col * 0.72, foam_color, foam);
	EMISSION = bed * vec3(0.55, 0.90, 0.85) * 0.52 * (1.0 - fresnel * 0.75) * (1.0 - foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.92, 0.20, foam);
	ROUGHNESS = mix(0.05, 0.58, foam);

	float banks = 1.0 - smoothstep(0.70, 1.0, abs(UV.x) + (eddy - 0.5) * 0.14);
	float overlap = 1.0 - smoothstep(run_length * 0.55, run_length, p.y);
	ALPHA = banks * overlap * smoothstep(-3.0, -1.9, p.y) * (0.78 + 0.22 * foam);
}
