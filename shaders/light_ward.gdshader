shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 hits[4];
uniform float intensity = 1.0;
varying vec3 local_dir;

void vertex() {
	local_dir = normalize(VERTEX);
}

void fragment() {
	vec3 p = normalize(local_dir);
	float rim = pow(1.0 - clamp(abs(dot(VIEW, NORMAL)), 0.0, 1.0), 2.8);
	float crest = 0.0;
	for (int i=0; i<4; i++) {
		float t = hits[i].w;
		if (t < 1.0) {
			float d = distance(p, hits[i].xyz);
			float ring = 1.0 - smoothstep(0.0, 0.082, abs(d - t * 1.22));
			float spark = (1.0 - smoothstep(0.0, 0.28, d)) * (1.0-smoothstep(0.0, 0.4, t));
			crest += (ring + spark) * (1.0-t);
		}
	}
	ALBEDO = mix(vec3(0.08, 1.0, 0.42), vec3(0.92,1.0,0.54), min(crest, 1.0));
	ALPHA = (0.012 + rim*0.25 + min(crest, 1.0)*0.86) * intensity;
}
