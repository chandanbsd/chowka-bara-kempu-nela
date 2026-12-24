shader_type sky;
// What the glossy things reflect: a dim lime-washed room, a bright barred
// window on the sunny side and an open door to the courtyard behind you.
uniform vec3 window_dir = vec3(-0.62, 0.50, -0.60);
uniform float window_light = 1.0;

float box(vec2 p, vec2 b, float soft) {
	vec2 d = abs(p) - b;
	return (1.0 - smoothstep(-soft, soft, d.x)) * (1.0 - smoothstep(-soft, soft, d.y));
}
void sky() {
	vec3 d = EYEDIR;
	vec3 ceiling = vec3(0.17, 0.125, 0.085);
	vec3 wall = vec3(0.19, 0.145, 0.10);
	vec3 floor_ = vec3(0.17, 0.045, 0.028);
	vec3 col = mix(wall, ceiling, smoothstep(0.15, 0.75, d.y));
	col = mix(floor_, col, smoothstep(-0.08, 0.04, d.y));
	vec3 n = normalize(window_dir);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 up = cross(n, right);
	float f = dot(d, n);
	if (f > 0.05) {
		vec2 p = vec2(dot(d, right), dot(d, up)) / f;
		float pane = box(p, vec2(0.46, 0.36), 0.015);
		float bars = smoothstep(0.012, 0.022, abs(fract(p.x * 5.4 + 0.5) - 0.5) / 5.4);
		bars *= smoothstep(0.014, 0.024, abs(p.y));
		col += vec3(7.0, 5.7, 4.0) * pane * bars * window_light;
		col += vec3(0.13, 0.09, 0.05) * exp(-dot(p, p) * 1.6);
	}
	vec3 dn = normalize(vec3(0.55, 0.22, 0.80));
	float df = dot(d, dn);
	if (df > 0.05) {
		vec3 dr = normalize(cross(vec3(0.0, 1.0, 0.0), dn));
		vec2 q = vec2(dot(d, dr), dot(d, cross(dn, dr))) / df;
		col += vec3(1.5, 1.85, 2.2) * box(q, vec2(0.30, 0.55), 0.05);
	}
	COLOR = col;
}
