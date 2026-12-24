shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// The long hall behind: cusped arches in peacock blue and gold, lamps beyond.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(50.0, 15.0);

float edge(float d, float w) { return 1.0 - smoothstep(-w, w, d); }

// Distance outside a cusped arch, whose middle is at x = 0.
float arch(vec2 p, float wide, float spring) {
	if (p.y < spring) return abs(p.x) - wide;
	vec2 q = vec2(abs(p.x), p.y - spring);
	float a = atan(q.y, q.x);
	float r = length(q * vec2(1.0, 0.86));
	float lobes = wide * (1.0 + 0.16 * sin(a) ) - 0.17 * abs(sin(a * 4.5));
	return r - lobes - 0.05;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y);
	float soft = 0.02;
	float bay = 5.2;
	float id = floor(p.x / bay);
	vec2 c = vec2(p.x - (id + 0.5) * bay, p.y);
	float grime = 0.75 + 0.45 * texture(noise_pack, p * 0.05).r;
	vec3 teal = vec3(0.012, 0.115, 0.135) * grime;
	vec3 gold = vec3(0.62, 0.36, 0.085) * grime;
	vec3 cream = vec3(0.36, 0.28, 0.17) * grime;
	vec3 col = teal;
	// Flowers in gold over the arches.
	vec2 g = c;
	g.x = abs(g.x) - 1.95;
	g.y -= 6.05;
	float fr = length(g);
	float fa = atan(g.y, g.x);
	col = mix(col, gold, edge(fr - 0.30 - 0.18 * abs(cos(fa * 3.0)), soft) * 0.9);
	col = mix(col, vec3(0.35, 0.03, 0.04) * grime, edge(fr - 0.20, soft));
	float scroll = abs(length(g + vec2(0.55, 0.55)) - 0.35) - 0.03;
	col = mix(col, gold, edge(scroll, soft) * 0.8);
	// The opening, with a deep hall behind it.
	float d = arch(c, 1.72, 3.6);
	col = mix(col, gold, edge(abs(d - 0.16) - 0.07, soft));
	col = mix(col, cream, edge(abs(d - 0.32) - 0.035, soft));
	float in_ = edge(d, soft);
	float back = smoothstep(0.0, 6.0, p.y);
	vec3 hall = mix(vec3(0.235, 0.105, 0.040), vec3(0.060, 0.035, 0.030), back);
	// Another row of arches further in, and lamps hanging in it.
	vec2 far = vec2(fract((p.x + 1.1) / 2.1) * 2.1 - 1.05, p.y);
	float inner = arch(far, 0.72, 2.3);
	hall = mix(vec3(0.020, 0.052, 0.056), hall * 0.62, edge(inner, soft * 2.0));
	hall = mix(hall, gold * 0.6, edge(abs(inner - 0.07) - 0.03, soft));
	vec2 lamp = vec2(c.x, p.y - 4.15);
	float glow = exp(-dot(lamp, lamp) * 1.1);
	hall += vec3(1.30, 0.62, 0.20) * glow * 0.65;
	for (int i = -2; i <= 2; i++) {
		vec2 bulb = lamp - vec2(float(i) * 0.24, 0.07 * abs(float(i)));
		hall += vec3(3.2, 1.9, 0.8) * exp(-dot(bulb, bulb) * 260.0);
	}
	hall = mix(hall, gold, edge(abs(lamp.x) - 0.018, 0.01) * step(0.25, lamp.y) * 0.8);
	col = mix(col, hall, in_);
	// Cornice and the painted ceiling band.
	float band = p.y - 6.95;
	col = mix(col, gold, edge(abs(band) - 0.12, soft));
	col = mix(col, vec3(0.20, 0.025, 0.03) * grime, step(0.12, band) * step(band, 0.95));
	vec2 row = vec2(fract(p.x / 0.62) * 0.62 - 0.31, band - 0.54);
	float bead = length(row) - 0.13 - 0.06 * abs(cos(atan(row.y, row.x) * 4.0));
	col = mix(col, gold * 1.2, edge(bead, soft));
	col = mix(col, gold, edge(abs(band - 1.05) - 0.10, soft));
	col = mix(col, teal * 0.6, step(1.15, band));
	// A plinth.
	col = mix(col, vec3(0.045, 0.030, 0.024), step(p.y, 0.40) * (1.0 - in_));
	col = mix(col, gold * 0.7, edge(abs(p.y - 0.43) - 0.03, soft) * (1.0 - in_));
	ALBEDO = col * 1.25;
}
