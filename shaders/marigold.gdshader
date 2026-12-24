shader_type spatial;
varying float out_from_middle;
varying float tone;
void vertex() {
	out_from_middle = length(VERTEX - vec3(0.0, 0.075, 0.0)) / 0.135;
	tone = INSTANCE_CUSTOM.r;
}
void fragment() {
	vec3 deep = mix(vec3(0.62, 0.10, 0.004), vec3(0.72, 0.26, 0.006), tone);
	vec3 tip = mix(vec3(0.95, 0.34, 0.015), vec3(0.98, 0.58, 0.03), tone);
	ALBEDO = mix(deep * 0.55, tip, smoothstep(0.78, 1.16, out_from_middle));
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.25, 0.10, 0.01);
}
