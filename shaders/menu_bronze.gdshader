shader_type canvas_item;
render_mode unshaded;

uniform float line_height = 64.0;
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// Keep the dark outline intact. Tint only the face of the glyphs.
	if (COLOR.r > 0.45) {
		float y = clamp(local_pos.y / line_height, 0.0, 1.0);
		vec2 p = floor(local_pos * 0.75);
		float grain = fract(52.982 * fract(dot(p, vec2(0.06711, 0.00584))));
		float glint = 0.17 * exp(-abs(y - 0.29) * 25.0);
		COLOR.rgb *= 1.14 - 0.36 * y + glint + (grain - 0.5) * 0.16;
	}
}
