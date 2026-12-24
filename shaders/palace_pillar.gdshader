shader_type spatial;
// Fluted cast iron, painted peacock blue and picked out in gold leaf.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float grime = 0.8 + 0.4 * texture(noise_pack, vec2(UV.y * 2.0, at.y * 0.2)).r;
	float gold = step(at.y, 1.45);
	gold = max(gold, step(abs(at.y - 2.55), 0.16));
	gold = max(gold, step(abs(at.y - 5.6), 0.14));
	gold = max(gold, step(6.6, at.y));
	float diaper = step(abs(fract(UV.y * 12.0 + at.y * 1.6) - 0.5) + abs(fract(UV.y * 12.0 - at.y * 1.6) - 0.5), 0.34);
	gold = max(gold, diaper * step(1.45, at.y) * step(at.y, 2.40));
	float flute = cos(UV.y * 6.28318 * 18.0);
	float fluted = step(2.75, at.y) * step(at.y, 5.4);
	gold = max(gold, fluted * smoothstep(0.90, 0.97, flute));
	ALBEDO = mix(vec3(0.010, 0.135, 0.155), vec3(0.80, 0.47, 0.13), gold) * grime * mix(1.0, 0.70 + 0.30 * flute, fluted);
	METALLIC = gold;
	ROUGHNESS = mix(0.30, 0.34, gold);
}
