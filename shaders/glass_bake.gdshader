shader_type canvas_item;
render_mode unshaded;
// A stained-glass ceiling, after the wedding hall of the Mysuru palace: clear
// gold in the middle, a ring of peacock feathers, then flowers. Run by tools/bake.gd.
const float TURN = 6.28318530718;

float lead(float d, float w) { return smoothstep(w * 0.6, w * 1.4, abs(d)); }

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	vec3 col = vec3(0.0);
	float bar = 1.0;
	// Clear honey-coloured panes over the board, so that it stays easy to read.
	col = mix(vec3(1.0, 0.90, 0.72), vec3(1.0, 0.80, 0.52), smoothstep(0.0, 0.46, r));
	float swag = 0.470 + 0.030 * abs(cos(a * 8.0));
	bar = min(bar, lead(r - swag, 0.007));
	// Peacock feathers.
	if (r > swag) {
		float n = 16.0;
		float k = (floor(a / TURN * n) + 0.5) / n * TURN;
		vec2 c = vec2(cos(k), sin(k));
		vec2 f = vec2(dot(p, vec2(-c.y, c.x)), dot(p, c));
		vec2 eye = (f - vec2(0.0, 0.590)) / vec2(0.086, 0.118);
		float e = length(eye + vec2(0.0, 0.0));
		vec3 plume = vec3(0.05, 0.62, 0.36);
		plume = mix(plume, vec3(0.92, 0.62, 0.10), 1.0 - step(0.80, e));
		plume = mix(plume, vec3(0.02, 0.50, 0.62), 1.0 - step(0.60, e));
		plume = mix(plume, vec3(0.05, 0.10, 0.72), 1.0 - step(0.36, length(eye - vec2(0.0, 0.10))));
		col = plume;
		bar = min(bar, lead((e - 1.0) * 0.09, 0.0045));
		bar = min(bar, lead((e - 0.60) * 0.09, 0.0035));
		bar = min(bar, lead(abs(f.x) - r * tan(TURN / n * 0.5), 0.0045));
	}
	// Flowers on ruby.
	if (r > 0.735) {
		float n = 24.0;
		float k = (floor(a / TURN * n) + 0.5) / n * TURN;
		vec2 c = vec2(cos(k), sin(k));
		vec2 f = vec2(dot(p, vec2(-c.y, c.x)), dot(p, c) - 0.845);
		float fr = length(f);
		float fa = atan(f.y, f.x);
		float petal = 0.052 + 0.026 * abs(cos(fa * 3.0));
		col = vec3(0.62, 0.03, 0.06);
		col = mix(col, vec3(1.0, 0.55, 0.62), 1.0 - step(petal, fr));
		col = mix(col, vec3(1.0, 0.78, 0.20), 1.0 - step(0.022, fr));
		bar = min(bar, lead(fr - petal, 0.0045));
		bar = min(bar, lead(r - 0.735, 0.007));
	}
	if (r > 0.950) {
		col = vec3(0.95, 0.66, 0.16) * step(r, 0.985);
		bar = min(bar, lead(r - 0.950, 0.005));
	}
	// The colours only tint what lies around the board.
	col *= mix(1.0, 0.88, smoothstep(0.44, 0.52, r)) * mix(1.0, 0.95, smoothstep(0.72, 0.76, r));
	COLOR = vec4(col * bar, 1.0);
}
