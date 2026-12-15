shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://shaders/oasis_noise.gdshaderinc"

uniform float run_length;
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	vec2 p = UV2;
	float radius = length(p * vec2(0.72, 1.0));
	vec2 drift = vec2(p.x, p.y - TIME * 1.9);
	float eddy = water_noise(drift * 1.4);
	float ripples = water_noise(drift * vec2(5.0, 2.0) + eddy * 2.4);
	float fine = water_noise(drift * vec2(9.0, 21.0) + ripples * 2.0);
	float froth = water_noise(drift * 28.0 + fine * 1.5);
	float rings = sin(radius * 11.0 - TIME * 8.0 + eddy * 5.0);
	float churn = 1.0 - smoothstep(0.4, 3.2, radius);
	float wake = smoothstep(0.0, 1.7, p.y) * (1.0 - abs(UV.x));
	float foam = smoothstep(0.66, 0.95, fine * 0.34 + froth * 0.45
		+ churn * 0.52 + rings * 0.13 * churn + wake * 0.14);
	float fresnel = pow(1.0 - abs(dot(VIEW, (VIEW_MATRIX * vec4(0, 1, 0, 0)).xyz)), 3.0);
	vec2 distortion = vec2(ripples - 0.5, fine - 0.5) * 0.018;
	vec3 bed = texture(scene_color, SCREEN_UV + distortion).rgb;
	vec3 water = mix(bed * vec3(0.28, 0.79, 0.82), vec3(0.035, 0.34, 0.37), 0.58);
	water += vec3(0.44, 0.56, 0.62) * smoothstep(0.65, 0.98, fine * 0.68 + ripples * 0.32);
	water += vec3(0.36, 0.44, 0.53) * fresnel * (0.35 + eddy);
	ALBEDO = mix(water, vec3(0.91, 0.98, 1.0), foam);
	float banks = 1.0 - smoothstep(0.72, 1.0, abs(UV.x) + (eddy - 0.5) * 0.12);
	float overlap = 1.0 - smoothstep(run_length * 0.68, run_length, p.y);
	ALPHA = banks * overlap * smoothstep(-3.0, -2.0, p.y) * (0.82 + 0.18 * foam);
}
