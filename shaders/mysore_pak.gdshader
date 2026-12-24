shader_type spatial;
// Gram flour, sugar and far too much ghee: golden outside, toasted within.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 facing;
varying vec3 seed;
void vertex() { at = VERTEX; facing = NORMAL; seed = MODEL_MATRIX[3].xyz; }
void fragment() {
	vec2 q = abs(facing.y) > 0.6 ? at.xz : (abs(facing.x) > 0.6 ? at.zy : at.xy);
	float holes = texture(noise_pack, q * 1.9 + seed.xz).g;
	float pore = smoothstep(0.60, 0.72, holes);
	vec3 col = mix(vec3(0.72, 0.36, 0.055), vec3(0.50, 0.185, 0.030), smoothstep(0.02, -0.10, at.y) * step(abs(facing.y), 0.6));
	col *= 0.85 + 0.3 * texture(noise_pack, q * 0.8 + seed.zx).r;
	ALBEDO = mix(col, col * 0.35, pore);
	ROUGHNESS = 0.48;
	SPECULAR = 0.5;
}
