shader_type spatial;
// The floor of a temple hall: granite slabs worn by centuries of feet, with the
// board cut into one of them and the cuts rubbed with lime.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chalk_mask : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float chalk_extent = 8.4;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

// Distance to the nearest joint, and a number for the slab.
vec2 slab(vec2 p) {
	float row = 0.0;
	float dz = min(p.y + 4.05, 4.0 - p.y);
	if (p.y > 4.0) {
		float k = (p.y - 4.0) / 3.0;
		row = 1.0 + floor(k);
		dz = min(fract(k), 1.0 - fract(k)) * 3.0;
	} else if (p.y < -4.05) {
		float k = (-4.05 - p.y) / 2.6;
		row = -1.0 - floor(k);
		dz = min(fract(k), 1.0 - fract(k)) * 2.6;
	}
	float wide = row == 0.0 ? 8.9 : 4.7 + 1.4 * hash(row + 7.0);
	float x = (p.x + (row == 0.0 ? 4.45 : wide * hash(row + 3.0))) / wide;
	float dx = min(fract(x), 1.0 - fract(x)) * wide;
	return vec2(min(dx, dz), floor(x) * 13.0 + row * 5.0);
}

float dents(vec2 p) {
	return texture(noise_pack, p * 0.23).r * 0.30 + texture(noise_pack, p * 0.9 + 0.4).a * 0.05 + texture(noise_pack, p * 0.055 + 0.2).r * 1.1;
}

float carved(vec2 p) {
	return smoothstep(0.10, 0.62, texture(chalk_mask, p / chalk_extent + 0.5).r);
}

void fragment() {
	vec2 p = world.xz;
	vec4 broad = texture(noise_pack, p * 0.031 + 0.4);
	vec4 mid = texture(noise_pack, p * 0.13 + 0.7);
	vec4 near = texture(noise_pack, p * 0.55);
	float speck = texture(noise_pack, p * 2.9).g;
	float speck2 = texture(noise_pack, p * 3.7 + 0.31).g;

	vec2 wobble = vec2(mid.r - 0.5, mid.a - 0.5) * 0.16 + (near.r - 0.5) * 0.02;
	vec2 s = slab(p + wobble);
	float tone = hash(s.y);

	// Crystals of pink and grey, flecked with black.
	vec3 col = mix(vec3(0.150, 0.124, 0.108), vec3(0.225, 0.192, 0.166), smoothstep(0.25, 0.75, broad.r * 0.6 + mid.r * 0.4));
	col = mix(col, vec3(0.240, 0.160, 0.128), smoothstep(0.5, 0.85, mid.a) * 0.40);
	col *= 0.86 + 0.28 * tone;
	col = mix(col, vec3(0.40, 0.36, 0.32), smoothstep(0.62, 0.74, speck) * 0.60);
	col = mix(col, vec3(0.045, 0.036, 0.032), smoothstep(0.64, 0.74, speck2) * 0.80);
	// Rain and lamp oil have darkened it here and there, most of all by the joints.
	float stain = smoothstep(0.50, 0.85, broad.a + (near.r - 0.5) * 0.35) * 0.45;
	stain = max(stain, (1.0 - smoothstep(0.0, 0.55, s.x + (near.a - 0.5) * 0.5)) * 0.40);
	col *= 1.0 - stain;

	float gap = 1.0 - smoothstep(0.012, 0.034, s.x);
	col = mix(col, vec3(0.020, 0.013, 0.010), gap * 0.94);

	float worn = smoothstep(0.30, 0.80, mid.r + (broad.r - 0.5) * 0.6);
	float rough = mix(0.70, 0.38, worn) + 0.10 * near.a;

	// The cuts: dark at the bottom, with lime left in them.
	float e = chalk_extent / 2048.0 * 1.8;
	float cut = carved(p);
	vec2 fall = vec2(carved(p + vec2(e, 0.0)) - carved(p - vec2(e, 0.0)), carved(p + vec2(0.0, e)) - carved(p - vec2(0.0, e)));
	float tooth = texture(noise_pack, p * 2.1).g * 0.5 + near.a * 0.5;
	float lime = smoothstep(0.22, 0.62, cut * (0.62 + 0.55 * tooth));
	col = mix(col, vec3(0.055, 0.036, 0.026), cut * 0.75);
	col = mix(col, vec3(0.86, 0.80, 0.70), lime * 0.88);
	rough = mix(rough, 0.95, cut);
	// Turmeric and kumkum left from the morning.
	vec3 drawn = texture(chalk_mask, p / chalk_extent + 0.5).rgb;
	vec3 pinch = mix(vec3(0.78, 0.36, 0.010), vec3(0.50, 0.012, 0.05), smoothstep(0.25, 0.42, drawn.b));
	pinch = mix(pinch, vec3(0.62, 0.20, 0.02), smoothstep(0.60, 0.80, drawn.b));
	col = mix(col, pinch, smoothstep(tooth * 0.95, tooth * 0.95 + 0.35, drawn.g) * 0.80 * (1.0 - lime));

	float step_ = 0.05;
	float h = dents(p);
	vec2 slope = vec2(dents(p + vec2(step_, 0.0)) - h, dents(p + vec2(0.0, step_)) - h) / step_;
	vec2 tilt = -slope * 0.16 + fall * 0.55;
	vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.42, 0.1, max(cut, gap));
	AO = 1.0 - gap * 0.8;
}
