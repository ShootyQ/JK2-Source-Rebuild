shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform float intensity = 1.0;
uniform bool revealed = false;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL,VIEW), 0.0, 1.0), 2.0);
	float wave = sin(20.0 * VERTEX.y + TIME*3.0);
	if (revealed) {
		ALBEDO = vec3(0.32, 0.92, 1.0);
		ALPHA = (0.14 + 0.85 * edge) * intensity;
	} else {
		vec2 shift = NORMAL.xy * (0.009 + 0.003*wave) * intensity;
		ALBEDO = textureLod(scene, SCREEN_UV + shift, 0.0).rgb + vec3(0.22,0.63,0.77)*edge*intensity;
		ALPHA = 0.82;
	}
}
