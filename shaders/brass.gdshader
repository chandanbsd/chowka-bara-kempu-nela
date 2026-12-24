shader_type spatial;
// Everyday brass: bright where hands polish it, brown where they do not.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float tarnish = texture(noise_pack, vec2(UV.y * 1.0, at.y * 0.45)).r;
	float scratch = texture(noise_pack, vec2(UV.y * 0.6, at.y * 3.0)).a;
	float dull = smoothstep(0.42, 0.78, tarnish) * 0.65;
	ALBEDO = mix(vec3(0.88, 0.61, 0.25), vec3(0.36, 0.20, 0.075), dull);
	METALLIC = 1.0;
	ROUGHNESS = 0.16 + 0.26 * dull + 0.10 * scratch;
}
