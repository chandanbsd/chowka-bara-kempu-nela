shader_type sky;
// An open evening: gold where the sun is, violet overhead, warm stone below.
uniform vec3 sun_dir = vec3(-0.78, 0.45, -0.42);
void sky() {
	vec3 d = EYEDIR;
	vec3 n = normalize(sun_dir);
	float near = max(dot(normalize(vec3(d.x, 0.0, d.z) + 0.0001), normalize(vec3(n.x, 0.0, n.z))), 0.0);
	vec3 low = mix(vec3(0.30, 0.20, 0.24), vec3(1.25, 0.58, 0.20), pow(near, 1.6));
	vec3 high = vec3(0.15, 0.16, 0.27);
	vec3 col = mix(low, high, smoothstep(0.0, 0.62, d.y));
	col += vec3(2.6, 1.35, 0.50) * pow(max(dot(d, n), 0.0), 18.0);
	vec3 stone = vec3(0.17, 0.105, 0.075);
	COLOR = mix(stone, col, smoothstep(-0.10, 0.03, d.y));
}
