shader_type spatial;
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float grain = texture(noise_pack, vec2(UV.y * 1.5, at.y * 0.025)).a;
	float fine = texture(noise_pack, vec2(UV.y * 7.0, at.y * 0.08)).a;
	ALBEDO = mix(vec3(0.028, 0.010, 0.005), vec3(0.120, 0.048, 0.020), grain * 0.7 + fine * 0.3);
	ROUGHNESS = 0.36 + 0.25 * fine;
}
