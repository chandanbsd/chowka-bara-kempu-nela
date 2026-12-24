shader_type spatial;
// The edge of a wool carpet.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 half_size = vec2(3.0, 5.25);
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	// Knots make every curve a little stepped.
	vec2 p = (floor(at.xz * 26.0) + 0.5) / 26.0;
	float edge = min(half_size.x - abs(p.x), half_size.y - abs(p.y));
	vec3 madder = vec3(0.185, 0.016, 0.016);
	vec3 indigo = vec3(0.012, 0.022, 0.078);
	vec3 ivory = vec3(0.42, 0.34, 0.22);
	vec3 gold = vec3(0.34, 0.17, 0.035);
	vec3 col = madder;
	vec2 c = fract(p * vec2(0.9, 0.9)) - 0.5;
	float a = atan(c.y, c.x);
	float r = length(c);
	col = mix(col, gold, step(r, 0.25 + 0.10 * cos(a * 8.0)) * 0.9);
	col = mix(col, indigo, step(r, 0.18 + 0.06 * cos(a * 8.0)));
	col = mix(col, ivory, step(r, 0.07));
	if (edge < 1.10) {
		col = indigo;
		float along = half_size.x - abs(p.x) < half_size.y - abs(p.y) ? p.y : p.x;
		vec2 b = vec2(fract(along * 1.15) - 0.5, (edge - 0.62) * 1.5);
		float br = length(b);
		float ba = atan(b.y, b.x);
		col = mix(col, madder * 1.5, step(br, 0.30 + 0.07 * cos(ba * 6.0)));
		col = mix(col, ivory, step(br, 0.15 + 0.05 * cos(ba * 6.0)));
		col = mix(col, ivory, step(abs(edge - 1.06), 0.03) + step(abs(edge - 0.22), 0.03));
		col = mix(col, gold, step(edge, 0.17) * step(0.5, fract(along * 4.0)));
	}
	float pile = texture(noise_pack, at.xz * 2.7).g;
	ALBEDO = col * (0.72 + 0.5 * pile);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
