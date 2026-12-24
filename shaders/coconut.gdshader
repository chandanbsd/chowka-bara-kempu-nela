shader_type spatial;
// A tender coconut with its top sliced off: green rind, pale husk, white cup.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying float up;
void vertex() { at = VERTEX; up = NORMAL.y; }
void fragment() {
	float r = length(at.xz);
	float fibre = texture(noise_pack, vec2(UV.y * 5.0, at.y * 0.25)).a;
	vec3 rind = mix(vec3(0.085, 0.215, 0.025), vec3(0.24, 0.36, 0.05), fibre * 0.6 + 0.4 * texture(noise_pack, vec2(UV.y, at.y)).r);
	rind = mix(rind, vec3(0.36, 0.27, 0.10), smoothstep(0.62, 0.80, texture(noise_pack, vec2(UV.y * 1.4, at.y * 0.5)).a) * 0.6);
	vec3 husk = mix(vec3(0.66, 0.55, 0.36), vec3(0.82, 0.74, 0.56), fibre);
	float cut = step(0.965, at.y) * step(r, 0.47);
	vec3 col = mix(rind, husk, max(cut, step(0.80, at.y) * smoothstep(0.35, 0.55, fract(UV.y * 9.0) * fibre * 1.6)));
	col = mix(col, vec3(0.93, 0.92, 0.86), step(r, 0.245) * step(0.70, at.y));
	ALBEDO = col;
	ROUGHNESS = mix(0.42, 0.85, cut);
}
