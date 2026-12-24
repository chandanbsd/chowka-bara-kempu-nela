shader_type spatial;
// The ringed trunk of a coconut palm.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float ring = fract(at.y * 2.6 + 0.12 * texture(noise_pack, vec2(UV.y * 1.0, at.y * 0.1)).r);
	float streak = texture(noise_pack, vec2(UV.y * 5.0, at.y * 0.06)).a;
	vec3 col = mix(vec3(0.135, 0.095, 0.065), vec3(0.32, 0.255, 0.19), streak);
	ALBEDO = col * (0.55 + 0.45 * smoothstep(0.0, 0.22, ring));
	ROUGHNESS = 0.9;
}
