shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// One batch of camera-facing motes per effect. Every path is local to the wearer.
uniform int mode = 0;
uniform float progress = 0.0;
uniform float intensity = 1.0;
uniform vec3 incoming = vec3(0.0, 0.0, -1.0);
varying vec4 tint;

void vertex() {
	float i = float(INSTANCE_ID);
	float u = fract(i * 0.618034);
	float v = fract(i * 0.414214 + 0.23);
	float a = u * TAU;
	float size = mix(0.038, 0.095, v);
	vec3 center;
	if (mode == 0) {
		// Healing spirals from the ground and shoulders toward the heart.
		float t = smoothstep(0.0, 1.0, progress * 1.4 - 0.39 * v);
		a += t * 2.8;
		center = vec3(cos(a), 1.65 * v - 0.92, sin(a)) * (1.0 - t) + vec3(0.0, 0.15, -0.12);
		tint = vec4(mix(vec3(0.12, 1.0, 0.45), vec3(1.0, 0.79, 0.15), v), sin(PI*t));
	} else if (mode == 1) {
		// Three streams wind around the incoming axis, then collapse inward.
		float t = clamp(progress * 1.55 - fract(i / 36.0) * 0.55, 0.0, 1.0);
		vec3 side = normalize(cross(incoming, abs(incoming.y) > 0.94 ? vec3(1,0,0) : vec3(0,1,0)));
		float b = mod(i, 3.0) * TAU / 3.0 + t * 4.4;
		center = incoming * 1.55 * (1.0-t) + (side*cos(b) + cross(incoming, side)*sin(b)) * sin(t*PI)*0.51;
		tint = vec4(0.28 + 0.62*t, 0.84, 1.0, sin(PI*t));
		size = 0.135;
	} else if (mode == 2) {
		float h = 1.85 * fract(v + TIME * 0.23) - 0.925;
		a += TIME * 2.05 + h * 2.3;
		center = vec3(cos(a), 0.0, sin(a)) * sqrt(1.13-h*h) + vec3(0,h,0);
		tint = vec4(0.23 + 0.45*u, 1.0, 0.39, 0.85 - abs(h)*0.8);
	} else if (mode == 3) {
		a -= TIME * 2.4;
		center = vec3(cos(a)*0.71, sin(a*2.0+TIME)*0.32, sin(a)*0.71);
		tint = vec4(0.22, 0.78, 1.0, 0.42 + 0.30*sin(a*3.0));
	} else {
		float t = fract(TIME*0.52 + v);
		center = vec3(cos(a)*0.39, t*1.85-0.93, sin(a)*0.39);
		tint = vec4(0.65, 0.92, 1.0, pow(sin(PI*t), 6.0));
	}
	vec4 view_pos = MODELVIEW_MATRIX * vec4(center, 1.0);
	tint.a *= intensity * smoothstep(0.16, 0.60, -view_pos.z);
	view_pos.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	vec2 p = abs(UV*2.0 - 1.0);
	float halo = max(0.0, 1.0 - length(p));
	float star = max(0.0, 1.0 - min(p.x,p.y)*9.0 - max(p.x,p.y));
	ALBEDO = tint.rgb * 1.6;
	ALPHA = (halo*halo + star*0.74) * tint.a;
}
