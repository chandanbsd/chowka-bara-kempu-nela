shader_type spatial;
// A chaape: flattened reeds over cotton warp, dyed bands near the edge.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float reed = at.z * 24.0;
	float id = floor(reed);
	float across = fract(reed) - 0.5;
	float detail = 1.0 - smoothstep(0.25, 0.8, fwidth(reed));
	float warp = at.x * 3.2;
	float over = sin(3.14159 * (warp + mod(id, 2.0)));
	float tone = fract(sin(id * 12.9898) * 43758.5453);
	float streak = texture(noise_pack, vec2(at.x * 0.06 + tone, id * 0.137)).a;
	vec3 straw = mix(vec3(0.30, 0.185, 0.062), vec3(0.52, 0.36, 0.145), tone * 0.5 + streak * 0.6);
	float edge = min(3.0 - abs(at.x), 5.25 - abs(at.z));
	vec3 maroon = vec3(0.17, 0.014, 0.018);
	vec3 green = vec3(0.022, 0.095, 0.038);
	float cloth = 1.0 - smoothstep(0.16, 0.17, edge);
	vec3 col = straw * mix(0.86, (0.62 + 0.38 * (1.0 - 4.0 * across * across)) * (0.88 + 0.12 * over), detail);
	float band1 = step(0.40, edge) * step(edge, 0.70);
	float band2 = step(0.80, edge) * step(edge, 0.90);
	col = mix(col, maroon * (0.7 + 0.5 * streak), band1 * 0.88);
	col = mix(col, green * (0.7 + 0.5 * streak), band2 * 0.88);
	col = mix(col, maroon * (0.8 + 0.4 * texture(noise_pack, at.xz * 2.0).g), cloth);
	ALBEDO = col;
	ROUGHNESS = mix(0.52, 0.95, cloth);
	SPECULAR = 0.3;
	vec3 n = normalize(vec3(0.0, 1.0, across * 1.1 * detail * (1.0 - cloth)));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
}
