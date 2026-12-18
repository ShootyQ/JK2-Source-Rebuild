shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float launch = 0.0;
uniform float seeing = 0.0;

void fragment() {
	vec2 p = SCREEN_UV - 0.5;
	float radius = length(p);
	float front = radius - (0.06 + 0.6 * (1.0 - launch));
	float wave = launch * (1.0 - smoothstep(0.0, 0.14, abs(front)));
	vec3 col = textureLod(scene, SCREEN_UV - p * wave * 0.065, 0.0).rgb;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	float shadow = 1.0 - smoothstep(0.0, 0.72, luma);
	vec3 vision = mix(col, vec3(luma), 0.40) + vec3(0.06, 0.19, 0.24) * shadow;
	vision *= 1.0 - smoothstep(0.26, 0.72, radius) * 0.26;
	COLOR = vec4(mix(col, vision, seeing) + wave * vec3(0.04, 0.085, 0.10), 1.0);
}
