shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(0.47, 0.72, 1.0);
uniform float power = 1.0;
uniform int mode = 0;

void fragment() {
	float edge = abs(dot(normalize(NORMAL), VIEW));
	float gain;
	if (mode == 0) {
		// Ribbon cross section, from the narrow white core to the corona.
		float x = abs(UV.x * 2.0 - 1.0);
		gain = pow(1.0-x, 3.0) + 0.12*(1.0-x);
		ALBEDO = tint + vec3(0.80) * (1.0-smoothstep(0.0,0.16,x));
	} else if (mode == 1) {
		float curl = sin(11.0*NORMAL.y + TIME*6.0 + 2.0*sin(NORMAL.x*9.0-TIME*5.0));
		gain = 0.25 + edge*edge + 0.25*curl;
		ALBEDO = tint + vec3(0.9)*pow(edge, 6.0);
	} else {
		gain = pow(1.0-edge, 4.0);
		ALBEDO = tint;
	}
	ALPHA = gain * power;
}
