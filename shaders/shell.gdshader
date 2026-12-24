shader_type spatial;
// Small shells washed up on the beach.
uniform vec3 pale : source_color = vec3(0.86, 0.74, 0.62);
uniform vec3 mark : source_color = vec3(0.55, 0.25, 0.14);
void fragment() {
	float ridge = 0.5 + 0.5 * cos(UV.y * 6.28318 * 22.0);
	float zone = 0.5 + 0.5 * sin(UV.x * 34.0);
	ALBEDO = mix(pale, mark, zone * 0.55) * (0.82 + 0.18 * ridge);
	ROUGHNESS = 0.35;
}
