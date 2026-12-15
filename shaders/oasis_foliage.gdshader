shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Natural wind-swaying desert oasis foliage shader (reeds, ferns, palm fronds).
// Gradient from deep olive-green at the root to warm sunlit desert-sage at the tips!

uniform vec3 root_color : source_color = vec3(0.14, 0.24, 0.10);
uniform vec3 tip_color : source_color = vec3(0.36, 0.48, 0.20);
uniform float sway_speed = 1.6;
uniform float sway_amount = 0.08;

varying float v_height_t;

void vertex() {
	// UV.y goes 0 at base -> 1 at leaf tip
	v_height_t = clamp(UV.y, 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wind = sin(TIME * sway_speed + wp.x * 0.7 + wp.z * 0.5) * 0.65
		+ cos(TIME * sway_speed * 1.7 + wp.z * 1.1) * 0.35;
	VERTEX.x += wind * sway_amount * v_height_t * v_height_t;
	VERTEX.z += wind * sway_amount * 0.6 * v_height_t * v_height_t;
}

void fragment() {
	vec3 col = mix(root_color, tip_color, pow(v_height_t, 0.85));
	ALBEDO = col;
	// Subtle translucent sunlit glow through thin desert leaves
	EMISSION = col * 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.12;
	ROUGHNESS = 0.78;
}
