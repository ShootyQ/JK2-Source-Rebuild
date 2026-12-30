shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float energy = 1.0;

void fragment() {
	// Rounded caps overlap at the joints, fading away from the ion core.
	float d = length(vec2(max(abs(UV.x) - UV2.x, 0.0), UV.y));
	float halo = 1.0 - smoothstep(0.0, 1.0, d);
	ALBEDO = COLOR.rgb;
	ALPHA = halo * halo * COLOR.a * energy;
}
