shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float progress = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p), t = fract(p);
	t = t*t*(3.0-2.0*t);
	return mix(mix(hash(i), hash(i+vec2(1,0)), t.x),
		mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), t.x), t.y);
}

uniform float terrain_radius = 0.0;
varying vec3 view_offset;

void vertex() {
	view_offset = mat3(MODELVIEW_MATRIX) * VERTEX;
	mat4 transform = MODELVIEW_MATRIX;
	if (terrain_radius <= 0.0) {
		transform = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
	vec4 pos = transform * vec4(VERTEX, 1.0);
	if (terrain_radius > 0.0) {
		pos.xyz *= 0.998;
	}
	POSITION = PROJECTION_MATRIX * pos;
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float r = length(p);
	if (terrain_radius > 0.0) {
		// Measure the blast in 3D, preserving radial spikes across sloped faces.
		r = length(view_offset) / terrain_radius;
		p = view_offset.xy * r / max(length(view_offset.xy), .001);
	}
	vec2 dir = p / max(r, .001);
	float t = progress;
	float front = .13 + .66*(1.0-pow(1.0-t, 3.0));
	// Move the turbulent filaments outward with the pressure front.
	vec2 flow = p * 5.0 - dir * (2.3*t) + seed;
	float clouds = .65*noise2(flow) + .35*noise2(flow*3.3);
	float radius = r + (clouds-.5)*.32;
	float gas = (1.0-smoothstep(front-.32, front+.1, radius)) * clouds;
	float rim = exp(-abs(radius-front)*24.0);
	float flare = pow(noise2(dir*24.0+seed), 5.0) * (1.0-smoothstep(.1,.98,r));
	float core = exp(-r*r*16.0 - 6.0*t);
	vec3 color = vec3(.012,.13,1.0)*(gas*2.6+rim*.6)
		+ vec3(.06,.65,1.0)*(flare*3.0+rim*.6+gas*gas)
		+ vec3(.75,.95,1.0)*core*2.8;
	ALBEDO = color;
	ALPHA = (1.0-smoothstep(.7,1.0,r))*(1.0-smoothstep(.09,1.0,t));
}
