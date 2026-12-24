shader_type spatial;
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
uniform vec2 offset = vec2(0.0);
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	float mottle = texture(noise_pack, at.xz * 0.9 + offset).r;
	float fine = texture(noise_pack, at.xz * 2.3 + offset).a;
	vec3 col = mix(vec3(0.030, 0.0070, 0.0035), vec3(0.085, 0.022, 0.008), mottle * 0.8 + fine * 0.3);
	// The paler, duller patch on each face, edged by a fine line.
	vec2 q = at.xz / vec2(0.125, 0.100);
	float r = pow(pow(abs(q.x), 2.6) + pow(abs(q.y), 2.6), 1.0 / 2.6);
	float patch_ = 1.0 - smoothstep(0.90, 1.0, r);
	float line = 1.0 - smoothstep(0.0, 0.07, abs(r - 0.97));
	col = mix(col, vec3(0.115, 0.036, 0.013), patch_ * 0.6);
	col = mix(col, vec3(0.012, 0.003, 0.002), line * 0.7);
	ALBEDO = col;
	ROUGHNESS = mix(0.24, 0.46, patch_) + 0.12 * fine;
	SPECULAR = 0.6;
	CLEARCOAT = 0.55 * (1.0 - patch_ * 0.6);
	CLEARCOAT_ROUGHNESS = 0.12;
}
