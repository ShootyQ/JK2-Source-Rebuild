shader_type spatial;
varying vec3 local_pos;
void vertex() {
	local_pos = VERTEX;
}
void fragment() {
	float x = local_pos.x;
	float z = abs(local_pos.z);
	float band = abs(x + 0.106);
	float trim = step(0.335,z) + step(0.065,local_pos.y) + step(0.28,x);
	float brush = 0.018 * sin(x * 1930.0 + local_pos.y * 637.0);
	ALBEDO = mix(vec3(0.065,0.082,0.105),vec3(0.20,0.235,0.26),min(1.0,trim)) + brush;
	if (band < 0.008 || abs(z - 0.324) < 0.007 || abs(x - 0.159) < 0.005) {
		ALBEDO = vec3(0.46,0.235,0.086);
	}
	if (abs(z - 0.342) < 0.003 || band < 0.002 || x < -0.411) {
		EMISSION = vec3(0.1,1.9,0.5);
	}
	METALLIC = 0.67;
	ROUGHNESS = 0.36 + brush;
}
