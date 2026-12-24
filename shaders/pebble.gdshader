shader_type spatial;
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
uniform vec2 offset = vec2(0.0);
uniform float scale = 1.0;
uniform float shade = 1.0;
varying vec3 at;
varying vec3 facing;

void vertex() { at = VERTEX; facing = NORMAL; }

vec4 wrap(float size) {
	vec3 w = pow(abs(facing), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(noise_pack, at.zy * size * scale + offset) * w.x + texture(noise_pack, at.xz * size * scale + offset) * w.y + texture(noise_pack, at.xy * size * scale + offset) * w.z;
}

void fragment() {
	vec4 broad = wrap(0.7);
	vec4 near = wrap(2.4);
	vec3 col = mix(vec3(0.52, 0.52, 0.50), vec3(0.83, 0.81, 0.76), smoothstep(0.25, 0.7, broad.r));
	float vein = 1.0 - smoothstep(0.0, 0.05, abs(broad.a - 0.47));
	col = mix(col, vec3(0.93, 0.92, 0.88), vein * 0.7);
	col = mix(col, vec3(0.20, 0.20, 0.21), smoothstep(0.64, 0.74, near.g) * 0.55);
	ALBEDO = col * shade;
	ROUGHNESS = 0.42 + 0.22 * near.a;
	SPECULAR = 0.45;
}
