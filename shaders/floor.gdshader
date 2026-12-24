shader_type spatial;
// Red-oxide cement, polished by years of bare feet, with chalk on top.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chalk_mask : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float chalk_extent = 8.4;
uniform vec3 chalk_color : source_color = vec3(0.95, 0.93, 0.88);
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float height(vec2 p) {
	return texture(noise_pack, p * 0.050).r * 0.7 + texture(noise_pack, p * 0.16 + 0.37).r * 0.3;
}

void fragment() {
	vec2 p = world.xz;
	vec4 broad = texture(noise_pack, p * 0.028 + 0.11);
	vec4 mid = texture(noise_pack, p * 0.115 + 0.53);
	vec4 near = texture(noise_pack, p * 0.47);
	float grain = texture(noise_pack, p * 1.9).g;

	// Pigment was trowelled in by hand, so it pools dark and light.
	vec3 deep = vec3(0.092, 0.0100, 0.0070);
	vec3 rich = vec3(0.158, 0.0175, 0.0105);
	vec3 worn = vec3(0.205, 0.0330, 0.0200);
	float pool = broad.r * 0.55 + mid.r * 0.45;
	vec3 col = mix(deep, rich, smoothstep(0.22, 0.74, pool));
	col = mix(col, worn, smoothstep(0.55, 0.90, pool) * 0.55);
	col *= 0.90 + 0.12 * near.a + 0.10 * grain;

	// Fine crazing, only in places.
	float crack = 1.0 - smoothstep(0.002, 0.010, texture(noise_pack, p * 0.060 + 0.21).b);
	crack *= smoothstep(0.56, 0.72, broad.a + (near.r - 0.5) * 0.3);
	col *= 1.0 - 0.14 * crack;

	// Pale scuffs from feet and vessels.
	float scuff = smoothstep(0.50, 0.95, near.a) * smoothstep(0.45, 0.80, mid.a);
	col = mix(col, col * 1.5 + vec3(0.02, 0.012, 0.010), scuff * 0.35);

	float rough = 0.20 + 0.10 * (1.0 - pool) + 0.05 * near.a + 0.05 * scuff + 0.05 * crack;

	vec2 uv = p / chalk_extent + 0.5;
	vec3 drawn = texture(chalk_mask, uv).rgb;
	float press = drawn.r;
	float tooth = texture(noise_pack, p * 3.3).g * 0.62 + texture(noise_pack, p * 1.15 + 0.3).a * 0.38;
	float chalk = smoothstep(tooth * 0.95 - 0.10, tooth * 0.95 + 0.22, press) * smoothstep(0.10, 0.30, press);
	float dust = press * 0.16;
	float cover = clamp(chalk * 0.90 + dust, 0.0, 1.0);
	// Turmeric and kumkum powder pinched into the rangoli.
	float powder = smoothstep(tooth * 0.75, tooth * 0.75 + 0.30, drawn.g) * 0.92;
	vec3 pinch = mix(vec3(0.86, 0.42, 0.010), vec3(0.62, 0.012, 0.10), smoothstep(0.25, 0.42, drawn.b));
	pinch = mix(pinch, vec3(0.035, 0.26, 0.07), smoothstep(0.60, 0.80, drawn.b));
	col = mix(col, pinch, powder);
	col = mix(col, chalk_color, cover);
	cover = max(cover, powder);
	rough = mix(rough, 0.95, clamp(cover * 1.2, 0.0, 1.0));

	// A hand-trowelled surface is never quite flat: bend the reflections.
	float e = 0.10;
	float h0 = height(p);
	vec2 slope = vec2(height(p + vec2(e, 0.0)) - h0, height(p + vec2(0.0, e)) - h0) / e;
	vec3 n = normalize(vec3(-slope.x * 0.075, 1.0, -slope.y * 0.075));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.30, 0.1, cover);
}
