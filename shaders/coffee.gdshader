shader_type spatial;
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float r = length(at.xz) / 0.345;
	float cells = texture(noise_pack, at.xz * 1.9).b;
	float swirl = texture(noise_pack, at.xz * 0.6 + r * 0.1).r;
	float foam = smoothstep(0.30, 0.62, swirl + r * r * 0.45);
	vec3 col = mix(vec3(0.17, 0.058, 0.018), vec3(0.56, 0.32, 0.15), foam);
	col *= 0.80 + 0.30 * smoothstep(0.02, 0.20, cells);
	ALBEDO = col;
	ROUGHNESS = mix(0.14, 0.60, foam);
}
