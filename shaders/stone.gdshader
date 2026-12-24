shader_type spatial;
// Carved granite pillars. Lotus medallions on the square blocks.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
uniform vec2 block = vec2(0.0); // half width and half height, for a carved face
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 at;
varying vec3 world;
varying vec3 facing;

void vertex() { at = VERTEX; facing = NORMAL; world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float relief(vec2 q) {
	float r = length(q);
	float a = atan(q.y, q.x);
	float petals = 0.62 + 0.20 * abs(cos(a * 4.0));
	float h = 1.0 - smoothstep(petals - 0.06, petals, r);
	h -= 0.5 * (1.0 - smoothstep(0.0, 0.05, abs(r - 0.36)));
	h += 0.4 * (1.0 - smoothstep(0.16, 0.22, r));
	float rim = max(abs(q.x), abs(q.y));
	h += 1.0 - smoothstep(0.0, 0.05, abs(rim - 0.93));
	return h;
}

void fragment() {
	vec3 w = pow(abs(facing), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 broad = texture(noise_pack, world.zy * 0.11) * w.x + texture(noise_pack, world.xz * 0.11) * w.y + texture(noise_pack, world.xy * 0.11) * w.z;
	vec4 near = texture(noise_pack, world.zy * 0.7) * w.x + texture(noise_pack, world.xz * 0.7) * w.y + texture(noise_pack, world.xy * 0.7) * w.z;
	vec3 col = mix(vec3(0.17, 0.125, 0.098), vec3(0.31, 0.24, 0.19), broad.r * 0.7 + near.r * 0.3);
	col = mix(col, vec3(0.045, 0.036, 0.032), smoothstep(0.62, 0.80, near.g) * 0.55);
	// Black runs where the rain comes down.
	col *= 1.0 - 0.5 * smoothstep(0.55, 0.80, texture(noise_pack, vec2((world.x + world.z) * 0.35, world.y * 0.02)).a);
	if (block.x > 0.0 && w.y < 0.5) {
		vec2 q = vec2(w.x > w.z ? at.z : at.x, at.y) / block;
		float e = 0.02;
		float h = relief(q);
		vec2 slope = vec2(relief(q + vec2(e, 0.0)) - h, relief(q + vec2(0.0, e)) - h) / e;
		vec3 side = w.x > w.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 n = normalize(facing - (side * slope.x + vec3(0.0, 1.0, 0.0) * slope.y) * 0.05);
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
		col *= 0.62 + 0.38 * clamp(h, 0.0, 1.0);
	}
	ALBEDO = col * tint;
	ROUGHNESS = 0.80;
	SPECULAR = 0.3;
}
