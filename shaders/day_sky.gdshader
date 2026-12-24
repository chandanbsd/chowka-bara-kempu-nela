shader_type sky;
// Morning over the sea, with a few soft clouds.
uniform vec3 sun_dir = vec3(-0.6, 0.7, -0.4);
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
void sky() {
	vec3 d = EYEDIR;
	vec3 col = mix(vec3(0.72, 0.86, 0.92), vec3(0.10, 0.34, 0.70), pow(clamp(d.y * 1.5, 0.0, 1.0), 0.50));
	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.16);
		float c = texture(noise_pack, p * 0.075).r * 0.65 + texture(noise_pack, p * 0.21 + 0.3).r * 0.35;
		col = mix(col, vec3(1.06, 1.03, 0.98), smoothstep(0.52, 0.76, c) * smoothstep(0.01, 0.10, d.y) * 0.85);
	}
	col += vec3(2.4, 2.0, 1.4) * pow(max(dot(d, normalize(sun_dir)), 0.0), 40.0);
	// Hazy sea, out to where it meets the sky.
	COLOR = mix(mix(vec3(0.40, 0.31, 0.21), vec3(0.10, 0.30, 0.42), smoothstep(-0.55, -0.12, d.y)), col, smoothstep(-0.012, 0.012, d.y));
}
