shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float opacity = 1.0;

void fragment() {
	float r = length(UV - .5) * 2.6;
	float pressure = exp(-abs(r-.97)*11.0);
	float echo = exp(-abs(r-.76)*48.0);
	ALBEDO = vec3(.06,.49,1.0);
	ALPHA = opacity * (pressure*.65 + echo*.28) * (1.0-smoothstep(1.1,1.3,r));
}
