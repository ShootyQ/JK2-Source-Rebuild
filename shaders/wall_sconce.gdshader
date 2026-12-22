shader_type spatial;

// A constant per-piece vertex mask keeps the grille and lamp in one draw.
void fragment() {
	float lit = COLOR.r;
	ALBEDO = mix(vec3(0.24, 0.23, 0.22), vec3(1.0, 0.90, 0.70), lit);
	EMISSION = vec3(1.0, 0.76, 0.42) * (1.25 * lit);
	METALLIC = 0.72 * (1.0 - lit);
	ROUGHNESS = mix(0.46, 0.25, lit);
}
