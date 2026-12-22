shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform float progress = 0.0;
uniform float seed = 0.0;
uniform bool shell = false;
varying vec3 sphere_dir;

float turbulence(vec3 p) {
	return sin(3.0*p.x + 1.5*sin(p.z*4.0)) * sin(3.7*p.y + p.z)
		+ 0.45*cos(p.z*6.1 - p.x*4.8) * sin(p.y*6.5);
}

void vertex() {
	sphere_dir = normalize(VERTEX);
	float bubble = turbulence(sphere_dir*1.6 + vec3(seed, progress*2.0, -progress));
	VERTEX *= 1.0 + (shell ? 0.035 : 0.20)*bubble;
}

void fragment() {
	vec3 p = normalize(sphere_dir) * (2.0 + progress) + vec3(seed, -progress*2.0, progress);
	float vapor = turbulence(p) + 0.45*turbulence(p*2.3 + 1.7) + 0.22*turbulence(p*5.1);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW),0.0,1.0), 2.0);
	float heat = smoothstep(-0.75,1.35,vapor + 0.48 - progress);
	float decay = 1.0 - smoothstep(0.11,1.0,progress);
	if (shell) {
		ALBEDO = vec3(.03,.29,1.0) * (1.0 + heat);
		ALPHA = decay * (rim * .5 + heat * .09);
	} else {
		vec3 flame = mix(vec3(.015,.07,.9),vec3(.05,.65,1.0),heat);
		ALBEDO = flame + vec3(.55,.8,1.0)*pow(heat,3.0) + rim*vec3(.05,.36,.8);
		ALPHA = decay * (.16 + .64*heat + .18*rim);
	}
}
