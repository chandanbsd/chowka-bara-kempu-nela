shader_type spatial;
// Mysuru inlay: rosewood, polished for generations, with the board, a creeper
// and lotuses let into it in pale wood and bone.
#include "res://shaders/board.gdshaderinc"
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec3 timber(vec2 p, float turned, float seed, vec3 dark, vec3 light) {
	vec2 g = turned > 0.5 ? p.yx : p;
	g += seed * vec2(3.7, 1.3);
	float bend = texture(noise_pack, g * vec2(0.03, 0.06)).r;
	float grain = texture(noise_pack, vec2(g.x * 0.035, g.y * 0.75 + bend * 0.35)).a;
	float fine = texture(noise_pack, vec2(g.x * 0.12, g.y * 3.2)).a;
	float line = smoothstep(0.42, 0.72, grain);
	return mix(light, dark, line * 0.75 + fine * 0.25) * (0.86 + 0.28 * fract(seed * 0.618));
}

void fragment() {
	vec2 p = world.xz;
	vec2 q = p / square;
	float px = pixel(q);
	float h = squares * 0.5;
	float reach = max(abs(q.x), abs(q.y));
	float edge = h + 1.30;
	vec3 col;
	float gloss = texture(noise_pack, p * 0.30).a;

	if (reach > edge) {
		// The palace floor: squares of teak, their grain turned this way and that.
		vec2 t = p / 1.9;
		vec2 id = floor(t);
		float turned = mod(id.x + id.y, 2.0);
		col = timber(p, turned, id.x * 1.7 + id.y * 2.9, vec3(0.060, 0.022, 0.009), vec3(0.155, 0.064, 0.026));
		vec2 f = abs(fract(t) - 0.5);
		float seam = 0.5 - max(f.x, f.y);
		float strip = inside(abs(seam - 0.045) - 0.008, px);
		col = mix(col, vec3(0.34, 0.20, 0.085), strip * 0.8);
		col *= 1.0 - 0.75 * inside(seam - 0.004, px);
	} else {
		vec2 id = floor(q + h);
		bool on = reach < h;
		float turned = on ? mod(id.x + id.y, 2.0) : (abs(q.x) > abs(q.y) ? 1.0 : 0.0);
		vec3 dark = vec3(0.020, 0.0055, 0.0040);
		vec3 light = turned > 0.5 && on ? vec3(0.112, 0.031, 0.016) : vec3(0.082, 0.021, 0.0125);
		col = timber(p, turned, on ? id.x * 1.3 + id.y * 2.1 : 5.0, dark, light);
	}
	float bone = 0.0;
	float pale = 0.0;
	float leaf = 0.0;
	// The board.
	float d = grid(q);
	bone = inside(d - 0.021, px);
	bone = max(bone, inside(abs(reach - h - 0.085) - 0.010, px));
	if (safe(q) > 0.5 && reach < h) {
		vec2 c = within(q);
		float lotus = flower(c, 8.0, 0.105, 0.205, 0.0);
		bone = max(bone, inside(cross_in(c, 0.56) - 0.017, px));
		pale = max(pale, inside(flower(c, 8.0, 0.13, 0.245, 0.3927), px));
		bone = max(bone, inside(lotus, px));
		bone *= 1.0 - inside(abs(lotus + 0.030) - 0.006, px);
		leaf = max(leaf, inside(length(c) - 0.055, px));
	}
	// The border round it.
	vec3 b = band(q, h + 0.98);
	bone = max(bone, inside(abs(abs(b.y) - 0.275) - 0.011, px));
	if (abs(b.y) < 0.26 && b.z < 0.5) {
		vec2 vine = creeper(vec2(b.x + 0.25, b.y), px);
		pale = max(pale, vine.x);
		bone = max(bone, vine.y);
	}
	if (b.z > 0.5) {
		vec2 c = abs(q) - vec2(h + 0.98);
		bone = max(bone, inside(abs(max(abs(c.x), abs(c.y)) - 0.275) - 0.011, px) * step(max(abs(c.x), abs(c.y)), 0.29));
		pale = max(pale, inside(flower(c, 8.0, 0.11, 0.235, 0.3927), px));
		bone = max(bone, inside(flower(c, 8.0, 0.085, 0.180, 0.0), px));
		leaf = max(leaf, inside(length(c) - 0.050, px));
	}
	float wear = 0.80 + 0.30 * texture(noise_pack, p * 0.9).r;
	col = mix(col, vec3(0.60, 0.36, 0.13) * wear, pale);
	col = mix(col, vec3(0.86, 0.77, 0.60) * wear, bone);
	col = mix(col, vec3(0.36, 0.035, 0.025) * wear, leaf);
	float let_in = max(max(bone, pale), leaf);

	ALBEDO = col;
	ROUGHNESS = 0.17 + 0.13 * gloss + 0.10 * let_in;
	SPECULAR = 0.46;
	// Old polish is never quite flat.
	float e = 0.10;
	float a0 = texture(noise_pack, p * 0.045).r;
	vec2 slope = vec2(texture(noise_pack, (p + vec2(e, 0.0)) * 0.045).r - a0, texture(noise_pack, (p + vec2(0.0, e)) * 0.045).r - a0) / e;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x * 0.09, 1.0, -slope.y * 0.09)), 0.0)).xyz);
}
