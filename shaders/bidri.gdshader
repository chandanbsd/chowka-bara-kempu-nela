shader_type spatial;
// Bidri: zinc turned black with earth from the old fort, inlaid with silver.
#include "res://shaders/board.gdshaderinc"
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// Distance to an eight-pointed star.
float star(vec2 c, float size) {
	vec2 a = abs(c);
	return min(max(a.x, a.y), (a.x + a.y) * 0.70710678) - size;
}

void fragment() {
	vec2 p = world.xz;
	vec2 q = p / square;
	float px = pixel(q);
	float h = squares * 0.5;
	float reach = max(abs(q.x), abs(q.y));
	float edge = h + 1.30;
	float silver = 0.0;
	if (reach > edge) {
		// Stars and crosses, as on the walls of the Rangeen Mahal.
		vec2 c = fract(p / 1.7 + 0.5) - 0.5;
		float s = star(c, 0.3536);
		silver = inside(abs(s) - 0.0075, px);
		silver = max(silver, 0.8 * inside(abs(s + 0.045) - 0.0035, px));
		silver = max(silver, 0.75 * inside(abs(flower(c, 8.0, 0.075, 0.150, 0.0)) - 0.0045, px));
		silver = max(silver, 0.75 * inside(length(c) - 0.028, px));
		vec2 k = abs(fract(p / 1.7) - 0.5);
		silver = max(silver, 0.7 * inside(flower(k, 4.0, 0.012, 0.085, 0.0), px));
		silver *= 0.78;
	} else if (reach < h) {
		vec2 id = floor(q + h);
		vec2 c = within(q);
		if (safe(q) > 0.5) {
			float s = star(c, 0.255);
			silver = inside(cross_in(c, 0.62) - 0.017, px) * (1.0 - inside(s, px));
			silver = max(silver, inside(abs(s) - 0.014, px));
			silver = max(silver, inside(abs(flower(c, 8.0, 0.115, 0.205, 0.0)) - 0.009, px));
			silver = max(silver, inside(cross_in(c, 0.105) - 0.013, px));
		} else if (mod(id.x + id.y, 2.0) > 0.5) {
			// Fine beading, only enough to catch the light.
			vec2 d = fract(c * 7.0) - 0.5;
			silver = 0.30 * inside(length(d) / 7.0 - 0.0085, px) * step(max(abs(c.x), abs(c.y)), 0.43);
		}
	}
	float d = grid(q);
	silver = max(silver, inside(d - 0.021, px));
	silver = max(silver, inside(abs(reach - h - 0.085) - 0.010, px));
	vec3 b = band(q, h + 0.98);
	silver = max(silver, inside(abs(abs(b.y) - 0.275) - 0.012, px));
	silver = max(silver, inside(abs(abs(b.y) - 0.310) - 0.005, px));
	if (abs(b.y) < 0.26 && b.z < 0.5) {
		vec2 vine = creeper(vec2(b.x + 0.25, b.y), px);
		silver = max(silver, max(vine.x * 0.9, vine.y));
	}
	if (b.z > 0.5) {
		vec2 c = abs(q) - vec2(h + 0.98);
		float box = max(abs(c.x), abs(c.y));
		silver = max(silver, inside(abs(box - 0.275) - 0.012, px) * step(box, 0.29));
		silver = max(silver, inside(abs(star(c, 0.165)) - 0.011, px));
		silver = max(silver, inside(flower(c, 8.0, 0.045, 0.115, 0.0), px));
	}
	vec4 near = texture(noise_pack, p * 0.34);
	float rub = texture(noise_pack, p * 0.09 + 0.3).r;
	// Silver darkens in the corners nobody polishes.
	float tarnish = smoothstep(0.35, 0.75, texture(noise_pack, p * 0.13).r) * 0.35;
	vec3 metal = mix(vec3(0.95, 0.93, 0.88), vec3(0.42, 0.36, 0.30), tarnish);
	vec3 black = mix(vec3(0.012, 0.012, 0.0145), vec3(0.027, 0.026, 0.030), rub * 0.6 + near.a * 0.4);
	ALBEDO = mix(black, metal, silver);
	METALLIC = silver * 0.55;
	ROUGHNESS = mix(0.34 + 0.16 * near.a, 0.30 + 0.12 * near.a, silver);
	SPECULAR = 0.5;
	float e = 0.08;
	float a0 = texture(noise_pack, p * 0.06).r;
	vec2 slope = vec2(texture(noise_pack, (p + vec2(e, 0.0)) * 0.06).r - a0, texture(noise_pack, (p + vec2(0.0, e)) * 0.06).r - a0) / e;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x * 0.10, 1.0, -slope.y * 0.10)), 0.0)).xyz);
}
