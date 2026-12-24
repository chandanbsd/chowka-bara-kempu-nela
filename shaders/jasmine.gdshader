shader_type spatial;
varying float up;
void vertex() { up = VERTEX.y / 0.23; }
void fragment() {
	vec3 petal = mix(vec3(0.80, 0.80, 0.66), vec3(0.92, 0.90, 0.84), smoothstep(0.4, 0.9, up));
	ALBEDO = mix(vec3(0.20, 0.32, 0.10), petal, smoothstep(0.10, 0.34, up));
	ROUGHNESS = 0.6;
	BACKLIGHT = vec3(0.32, 0.32, 0.22);
}
