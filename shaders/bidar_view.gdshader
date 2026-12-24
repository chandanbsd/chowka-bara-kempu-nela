shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Tiled arches of the old fort, open to the night, with domes in the moonlight.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(52.0, 15.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float edge(float d, float w) { return 1.0 - smoothstep(-w, w, d); }

// Distance outside a pointed arch standing at x = 0.
float pointed(vec2 p, float wide, float spring) {
	if (p.y < spring) return abs(p.x) - wide;
	vec2 q = vec2(abs(p.x) + wide * 0.62, p.y - spring);
	return length(q * vec2(1.0, 0.92)) - wide * 1.62;
}

// A bulbous Bahmani dome on its drum.
float dome(vec2 p, float r) {
	float body = max(abs(p.x) - r * 1.02, max(-p.y, p.y - r * 0.85));
	vec2 q = p - vec2(0.0, r * 1.45);
	float ball = length(q * vec2(0.93, 1.0)) - r;
	float tip = max(abs(p.x) - r * 0.05 * (1.0 - (p.y - r * 2.4) / (r * 0.6)), max(r * 2.3 - p.y, p.y - r * 3.0));
	return min(min(body, max(ball, r * 0.75 - p.y)), tip);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y);
	float soft = 0.02;
	float bay = 6.4;
	float id = floor((p.x + 0.6) / bay);
	vec2 c = vec2(p.x + 0.6 - (id + 0.5) * bay, p.y);
	float grime = 0.70 + 0.55 * texture(noise_pack, p * 0.05).r;
	// Warm from the lamps below, blue with moonlight above.
	vec3 lamp = mix(vec3(1.25, 0.72, 0.36), vec3(0.42, 0.44, 0.62), smoothstep(0.5, 7.0, p.y));
	vec3 cobalt = vec3(0.010, 0.040, 0.190);
	vec3 turquoise = vec3(0.020, 0.215, 0.235);
	vec3 yellow = vec3(0.460, 0.270, 0.045);
	vec3 white = vec3(0.420, 0.400, 0.340);
	vec3 basalt = vec3(0.050, 0.044, 0.044);
	// Star tiles over the whole wall.
	vec2 t = fract(p / 0.86) - 0.5;
	vec2 ta = abs(t);
	float star = min(max(ta.x, ta.y), (ta.x + ta.y) * 0.7071) - 0.3536;
	vec3 col = mix(turquoise, cobalt, edge(star, 0.012));
	col = mix(col, white, edge(abs(star) - 0.022, 0.012));
	col = mix(col, yellow, edge(min(max(ta.x, ta.y), (ta.x + ta.y) * 0.7071) - 0.13, 0.012));
	float d = pointed(c, 2.05, 3.3);
	// Bands of tile and stone that follow the arch.
	col = mix(col, basalt * 1.5, edge(abs(d - 0.62) - 0.12, soft));
	col = mix(col, cobalt, edge(abs(d - 0.32) - 0.18, soft));
	float bead = fract((abs(c.x) > 2.0 ? p.y : atan(c.y - 3.3, c.x) * 2.6) * 2.4);
	col = mix(col, yellow, edge(abs(d - 0.32) - 0.07, soft) * step(0.25, bead));
	col = mix(col, turquoise, edge(abs(d - 0.32) - 0.03, soft));
	col = mix(col, white, edge(abs(d - 0.07) - 0.035, soft) + edge(abs(d - 0.53) - 0.02, soft));
	col *= grime * lamp;
	// Outside: stars, a moon, and the tombs at Ashtur.
	vec2 s = p;
	vec3 night = mix(vec3(0.075, 0.115, 0.235), vec3(0.008, 0.016, 0.055), smoothstep(0.0, 8.0, s.y));
	vec2 cell = floor(s * 5.0);
	vec2 spot = fract(s * 5.0) - 0.2 - 0.6 * vec2(hash(cell), hash(cell + 7.0));
	night += vec3(0.75, 0.82, 1.0) * step(0.90, hash(cell + 3.0)) * exp(-dot(spot, spot) * 420.0) * (0.6 + 0.4 * sin(TIME * 1.5 + hash(cell) * 30.0));
	vec2 m = s - vec2(3.25, 4.55);
	night += vec3(0.30, 0.38, 0.55) * exp(-dot(m, m) * 0.55);
	night = mix(night, vec3(1.45, 1.42, 1.25) * (0.80 + 0.35 * texture(noise_pack, m * 0.35).r), edge(length(m) - 0.52, 0.02));
	for (int i = -5; i < 7; i++) {
		float k = float(i);
		vec2 at = s - vec2(-19.0 + k * 5.9 + 1.4 * sin(k * 2.4), 1.35);
		float r = 0.82 + 0.35 * fract(k * 0.618);
		float body = dome(at, r);
		vec3 stone = mix(vec3(0.030, 0.042, 0.088), vec3(0.145, 0.185, 0.300), smoothstep(-0.6, 0.9, dot(vec2(at.x, at.y - r * 1.45) / r, vec2(sign(3.2 - s.x) * 0.75, 0.55))));
		night = mix(night, stone, edge(body, 0.02));
	}
	float ground = s.y - 1.45 - 0.35 * texture(noise_pack, vec2(s.x * 0.05, 0.4)).r;
	night = mix(night, vec3(0.012, 0.018, 0.034), edge(ground, 0.04));
	col = mix(col, night, edge(d, soft));
	// A lamp in a niche on every pier.
	vec2 n = vec2(abs(c.x) - bay * 0.5, c.y - 2.05);
	float niche = pointed(n + vec2(0.0, 0.62), 0.26, 0.55);
	col = mix(col, white * lamp * 0.8, edge(niche - 0.06, soft));
	vec3 inner = vec3(0.95, 0.42, 0.11) * (0.25 + 1.5 * exp(-dot(n + vec2(0.0, 0.25), n + vec2(0.0, 0.25)) * 9.0));
	col = mix(col, inner, edge(niche, soft));
	vec2 fl = n + vec2(0.0, 0.32);
	col += vec3(3.4, 2.0, 0.75) * exp(-dot(fl * vec2(2.4, 1.0), fl * vec2(2.4, 1.0)) * 110.0);
	col += vec3(0.34, 0.15, 0.045) * exp(-dot(n, n) * 0.55) * (1.0 - edge(d, soft));
	// Basalt at the foot of the wall.
	col = mix(col, basalt * lamp * grime, step(p.y, 0.62) * (1.0 - edge(d, soft)));
	ALBEDO = col;
}
