shader_type spatial;

// The OBJ exports have no texture maps. Paint in normalized model space.
uniform int pack_type;
uniform vec3 box_min;
uniform vec3 box_size;
varying vec3 p;

void vertex() {
	p = (VERTEX - box_min) / box_size;
}

void fragment() {
	vec3 steel = vec3(0.42, 0.48, 0.52);
	vec3 rubber = vec3(0.024, 0.031, 0.045);
	vec3 gold = vec3(0.94, 0.43, 0.035);
	vec3 paint = steel;
	vec3 light = vec3(0.0);
	if (pack_type == 0) {
		// Tall energy magazine, amber spine and green charge gauge.
		if (p.y < 0.07 || p.y > 0.94) {
			paint = rubber;
		} else if (abs(p.z - 0.5) < 0.075 && abs(p.y - 0.5) < 0.32) {
			paint = gold;
		} else if (abs(p.x - 0.5) < 0.31 && abs(p.y - 0.79) < 0.055) {
			paint = rubber;
			if (abs(p.y - 0.79) < 0.027 && abs(p.x - 0.5) < 0.23) {
				light = vec3(0.04, 1.7, 0.48);
			}
		}
	} else if (pack_type == 1) {
		// Four exposed power cells in a red carrier.
		if (abs(p.x - 0.5) > 0.407 || p.y < 0.1) {
			paint = vec3(0.50, 0.026, 0.014);
		} else if (p.y > 0.58) {
			paint = p.y > 0.95 ? rubber : gold;
			if (abs(p.y - 0.86) < 0.025) {
				light = gold;
			}
		}
	} else {
		// Rail pack with dark end caps and retaining bands.
		float end = abs(p.z - 0.5);
		paint = end > 0.45 || abs(end - 0.30) < 0.04 ? rubber : vec3(0.96, 0.59, 0.026);
		if (abs(end - 0.416) < 0.014) {
			light = gold;
		}
	}
	ALBEDO = paint;
	METALLIC = 0.46;
	ROUGHNESS = 0.38;
	EMISSION = light + paint * 0.09;
}
