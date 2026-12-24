shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Boulder hills, palms and a temple tower against the evening sky.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(60.0, 24.0);

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

// A hill of heaped boulders. Returns cover, and how lit the stone is.
vec2 hill(vec2 p, float seed, float height, float grain) {
	vec4 lump = texture(noise_pack, vec2(p.x * grain * 0.10 + seed, seed));
	float line = height * smoothstep(0.25, 0.75, texture(noise_pack, vec2(p.x * 0.0105 + seed, 0.37)).r) + (lump.r - 0.4) * 0.5 / grain;
	vec2 q = p * vec2(0.105, 0.135) * grain + seed;
	float gaps = texture(noise_pack, q).b;
	// Boulders on the skyline stand up from it, with sky in the gaps.
	float cover = step(p.y, line + smoothstep(0.02, 0.24, gaps) * 0.42 / grain - 0.16 / grain);
	float shift = texture(noise_pack, q + vec2(0.0045, -0.0040)).b;
	float lit = clamp(0.46 + (gaps - shift) * 5.5, 0.0, 1.0) * smoothstep(0.0, 0.10, gaps);
	return vec2(cover, lit);
}

// A gopura: straight-sided tiers stepping in as they rise, a barrel roof
// across the top, and a row of finials along it.
float gopura(vec2 p, float h) {
	float up = p.y / h;
	float x = abs(p.x) / h;
	if (up < 0.0 || up > 1.0) return 0.0;
	if (up < 0.80) {
		float tier = floor(up * 10.0);
		float in_tier = fract(up * 10.0);
		float half_width = 0.300 - 0.0225 * tier + 0.016 * step(0.62, in_tier) - 0.010 * step(0.86, in_tier);
		// Little shrines stand along every ledge.
		half_width += 0.010 * step(in_tier, 0.30) * step(0.5, fract(in_tier * 7.0));
		return step(x, half_width);
	}
	float roof = (up - 0.80) / 0.13;
	float barrel = step(roof, 1.0) * step(x, 0.128 + 0.022 * pow(abs(roof - 0.35), 1.5));
	float horns = step(up, 0.955) * step(abs(x - 0.137), 0.012);
	float pots = step(up, 0.99 - 0.02 * step(0.02, x)) * step(abs(fract(x / 0.044 + 0.5) - 0.5), 0.13) * step(x, 0.112);
	return max(max(barrel, horns), pots);
}

float palm(vec2 p, float h, float lean) {
	p.x -= lean * p.y * p.y / h * 0.16;
	float found = step(abs(p.x), 0.045 + 0.02 * (1.0 - p.y / h)) * step(0.0, p.y) * step(p.y, h);
	vec2 q = p - vec2(0.0, h);
	for (int i = 0; i < 5; i++) {
		float rise = 1.25 - 0.48 * float(i);
		float reach = 1.18 - 0.08 * abs(float(i) - 1.5);
		float x = abs(q.x + (q.x > 0.0 ? 0.03 : -0.02) * float(i));
		float bow = rise * x - (0.95 + 0.10 * float(i)) * x * x;
		float comb = 0.60 + 0.40 * step(0.5, fract(x * 13.0));
		found = max(found, step(x, reach) * step(q.y - bow, 0.035) * step(bow - q.y, 0.20 * comb * (1.0 - x / reach) + 0.02));
	}
	return found;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y) - vec2(0.0, size.y * 0.30);
	float cloud = texture(noise_pack, vec2(p.x * 0.012, p.y * 0.075)).r * 0.6 + texture(noise_pack, vec2(p.x * 0.03, p.y * 0.19) + 0.3).a * 0.4;
	float sun_side = smoothstep(34.0, -20.0, p.x);
	vec3 low = mix(vec3(0.72, 0.38, 0.30), vec3(1.60, 0.80, 0.27), sun_side);
	vec3 high = mix(vec3(0.20, 0.20, 0.36), vec3(0.48, 0.30, 0.34), sun_side);
	vec3 col = mix(low, high, smoothstep(-0.5, 11.0, p.y));
	col = mix(col, mix(vec3(0.62, 0.26, 0.24), vec3(1.75, 0.92, 0.42), sun_side), smoothstep(0.52, 0.76, cloud) * smoothstep(0.6, 4.0, p.y) * 0.75);
	col += vec3(1.5, 0.75, 0.25) * exp(-dot(p - vec2(-13.0, 2.6), p - vec2(-13.0, 2.6)) * 0.022);

	vec3 haze = mix(vec3(0.62, 0.34, 0.27), vec3(1.25, 0.64, 0.27), sun_side);
	vec2 far = hill(p + vec2(0.0, 0.7), 0.13, 5.2, 0.8);
	col = mix(col, mix(vec3(0.24, 0.13, 0.13), vec3(0.95, 0.48, 0.25), far.y) * 0.45 + haze * 0.42, far.x);
	vec2 at = p - vec2(5.6, -0.9);
	float tall = 7.8;
	float gate = gopura(at, tall);
	float tier = fract(at.y / tall * 10.0);
	float rows = step(at.y / tall, 0.80);
	float niches = rows * step(0.16, tier) * step(tier, 0.58) * step(0.52, fract(at.x * 3.1 + 0.26));
	float corner = at.x + tall * (0.17 - 0.12 * at.y / tall);
	vec3 gate_col = mix(vec3(1.35, 0.76, 0.36), vec3(0.42, 0.22, 0.155), smoothstep(-0.03, 0.03, corner));
	gate_col *= (1.0 - 0.42 * niches) * (1.0 - 0.30 * rows * step(0.86, tier));
	gate_col = mix(gate_col, vec3(0.05, 0.025, 0.02), step(at.y, 1.05) * step(abs(at.x - 0.35), 0.42));
	col = mix(col, gate_col * 0.88 + haze * 0.09, gate);
	vec2 mid = hill(p + vec2(4.0, 1.5), 0.71, 3.6, 0.62);
	col = mix(col, mix(vec3(0.085, 0.048, 0.045), vec3(1.05, 0.50, 0.21), mid.y) * 0.86 + haze * 0.07, mid.x);
	float trees = 0.0;
	for (int i = 0; i < 7; i++) {
		float x = -12.0 + float(i) * 3.9 + hash(float(i) + 3.0) * 2.6;
		trees = max(trees, palm(p - vec2(x, -1.4), 2.4 + 1.5 * hash(float(i)), hash(float(i) + 9.0) - 0.5));
	}
	col = mix(col, vec3(0.055, 0.038, 0.028) + haze * 0.03, trees);
	vec3 ground = mix(vec3(0.30, 0.16, 0.095), vec3(0.66, 0.34, 0.16), texture(noise_pack, vec2(p.x * 0.03, p.y * 0.4)).r);
	ground = mix(haze * 0.7, ground, smoothstep(-0.9, -4.0, p.y));
	col = mix(col, ground, smoothstep(-0.80, -1.05, p.y + (texture(noise_pack, vec2(p.x * 0.06, 0.2)).r - 0.5) * 0.6));
	ALBEDO = col * 0.74;
}
