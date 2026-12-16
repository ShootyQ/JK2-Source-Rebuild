shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;

uniform vec3 root_color : source_color = vec3(0.09, 0.20, 0.12);
uniform vec3 tip_color : source_color = vec3(0.55, 0.64, 0.24);
uniform float sway_speed = 1.6;
uniform float sway_amount = 0.10;

varying float sun_bleach;

void vertex() {
	// Wind travels across the whole bank, independent of each plant's rotation.
	// UV.y is attachment weight, including on downward-growing vines.
	vec2 p = VERTEX.xz;
	float phase = dot(p, vec2(0.67, 0.31));
	float gust = sin(phase - TIME * 1.45) * 0.58 + sin(phase * 0.43 - TIME * 0.72) * 0.42;
	float flutter = sin(dot(VERTEX, vec3(3.7, 1.4, -2.1)) - TIME * sway_speed * 2.7);
	float flex = UV.y * UV.y * sway_amount;
	VERTEX.xz += (vec2(0.90, 0.43) * gust + vec2(-0.08, 0.17) * flutter) * flex;
	sun_bleach = 0.5 + 0.5 * sin(phase * 2.3 + MODEL_MATRIX[3].x);
}

void fragment() {
	vec3 col = mix(root_color, tip_color, pow(clamp(UV.y, 0.0, 1.0), 0.85));
	col *= mix(vec3(0.74, 0.94, 1.08), vec3(1.18, 1.04, 0.74), sun_bleach);
	float rib = 1.0 - smoothstep(0.0, 0.08, abs(UV.x - 0.5));
	ALBEDO = col * (0.93 + 0.18 * rib);
	EMISSION = col * 0.11;
	SPECULAR = 0.12;
	ROUGHNESS = 0.78;
}
