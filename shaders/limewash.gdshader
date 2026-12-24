shader_type spatial;
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float broad = texture(noise_pack, world.xy * 0.04).r;
	float brush = texture(noise_pack, world.xy * vec2(0.05, 0.30)).a;
	vec3 wash = mix(vec3(0.40, 0.33, 0.21), vec3(0.56, 0.49, 0.36), broad * 0.6 + brush * 0.4);
	// The old habit: an oxide band along the foot of the wall.
	float line = world.y + (brush - 0.5) * 0.10;
	wash = mix(vec3(0.115, 0.018, 0.012), wash, smoothstep(1.62, 1.66, line));
	wash = mix(vec3(0.020, 0.012, 0.010), wash, smoothstep(0.30, 0.34, world.y));
	ALBEDO = wash;
	ROUGHNESS = 0.92;
}
