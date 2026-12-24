shader_type spatial;
// A vessel of the same black metal and silver.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }

float inside(float d) {
	float w = max(fwidth(d), 0.001);
	return 1.0 - smoothstep(-w, w, d);
}

void fragment() {
	float n = 10.0;
	vec2 c = vec2(fract(UV.y * n) - 0.5, (at.y - 0.62) / 0.42);
	float silver = 0.0;
	if (abs(c.y) < 0.95) {
		// A row of tall poppies round the belly.
		float r = length(c * vec2(1.0, 0.8) - vec2(0.0, 0.28));
		float a = atan(c.y * 0.8 - 0.28, c.x);
		silver = inside(r - 0.17 - 0.09 * abs(cos(a * 2.5)));
		silver *= 1.0 - inside(abs(r - 0.09) - 0.018);
		silver = max(silver, inside(abs(c.x - 0.05 * sin(c.y * 4.0)) - 0.022) * step(c.y, 0.2));
		vec2 leaf = vec2(abs(c.x) - 0.19, c.y + 0.42 - abs(c.x) * 0.9);
		silver = max(silver, inside(length(leaf * vec2(1.0, 2.6)) - 0.15));
	}
	for (int i = 0; i < 5; i++) {
		float y = i == 0 ? 0.16 : i == 1 ? 1.06 : i == 2 ? 1.22 : i == 3 ? 1.92 : 2.32;
		silver = max(silver, inside(abs(at.y - y) - 0.014));
		silver = max(silver, inside(abs(at.y - y - 0.055) - 0.006));
	}
	vec2 z = vec2(abs(fract(UV.y * 16.0) - 0.5), fract(at.y * 5.0));
	silver = max(silver, inside(abs(z.x - z.y * 0.5) - 0.05) * step(1.28, at.y) * step(at.y, 1.90));
	float near = texture(noise_pack, vec2(UV.y * 2.0, at.y * 0.5)).a;
	ALBEDO = mix(vec3(0.012, 0.012, 0.014), vec3(0.92, 0.90, 0.85), silver);
	METALLIC = silver * 0.6;
	ROUGHNESS = 0.26 + 0.12 * near;
	SPECULAR = 0.55;
}
