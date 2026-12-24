shader_type spatial;
render_mode specular_schlick_ggx;
// Coloured glass without real refraction: thin edges glow, the core is deep.
uniform vec3 glass : source_color = vec3(0.0, 0.50, 0.24);
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec2 along;

void vertex() { along = UV; }

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - face, 2.2);
	float ends = 1.0 - smoothstep(0.03, 0.10, min(along.x, 1.0 - along.x));
	// Light gathers at the thin edges and the broken ends.
	vec3 core = glass * 0.30;
	vec3 lit = glass * 1.25 + vec3(0.02, 0.05, 0.03);
	vec3 col = mix(core, lit, clamp(edge * 0.8 + ends * 0.9, 0.0, 1.0));
	// A thin gold line painted round the outside, half worn away.
	float worn = texture(noise_pack, along * vec2(0.9, 0.05)).a;
	float line = min(abs(along.y - 0.10), abs(along.y - 0.40));
	float band = (1.0 - smoothstep(0.012, 0.022, line)) * smoothstep(0.40, 0.50, worn);
	col = mix(col, vec3(0.95, 0.66, 0.20), band);
	ALBEDO = col;
	METALLIC = band * 0.9;
	ROUGHNESS = mix(0.05, 0.45, max(ends * 0.7, band * 0.5));
	SPECULAR = 0.7;
	EMISSION = glass * (0.06 + 0.30 * edge + 0.15 * ends) * (1.0 - band);
	BACKLIGHT = glass * 0.8;
}
