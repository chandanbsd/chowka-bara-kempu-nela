shader_type spatial;
render_mode cull_disabled;
// Mysuru silk with a woven gold border.
uniform vec3 dye : source_color = vec3(0.42, 0.02, 0.16);
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
	// UV.x runs along the cloth and UV.y across it.
	float across = min(UV.y, 1.0 - UV.y);
	float zari = step(across, 0.105);
	float along = UV.x * 30.0;
	float peak = abs(fract(along) - 0.5) * 2.0;
	float temple = step(across, 0.105 + 0.040 * (1.0 - peak));
	zari = max(zari, temple);
	float line = step(abs(across - 0.030), 0.006) + step(abs(across - 0.085), 0.004);
	vec2 b = vec2(fract(UV.x * 15.0) - 0.5, (UV.y - 0.5) * 5.0);
	b.y = fract(b.y + 0.5 * mod(floor(UV.x * 15.0), 2.0)) - 0.5;
	float butti = step(length(b * vec2(1.0, 1.0)), 0.10 + 0.05 * abs(cos(atan(b.y, b.x) * 2.5)));
	float gold = clamp(max(zari * (1.0 - line), butti * step(0.17, across)), 0.0, 1.0);
	float thread = texture(noise_pack, vec2(UV.x * 40.0, UV.y * 6.0)).g;
	float sheen = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 cloth = dye * (0.75 + 0.45 * thread) + vec3(0.40, 0.10, 0.22) * sheen * 0.5;
	ALBEDO = mix(cloth, vec3(0.86, 0.55, 0.17) * (0.8 + 0.4 * thread), gold);
	METALLIC = gold * 0.85;
	ROUGHNESS = mix(0.42, 0.36, gold);
	SPECULAR = 0.6;
}
