shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
uniform float tint = 0.5;
uniform vec2 offset = vec2(0.0);
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 uv = at.xz * 0.55 + offset + at.y * vec2(0.23, 0.31);
	float mottle = texture(noise_pack, uv).r;
	float fine = texture(noise_pack, uv * 3.1).a;
	float dome = smoothstep(-0.02, 0.10, at.y);
	vec3 porcelain = vec3(0.86, 0.79, 0.65);
	vec3 honey = mix(vec3(0.80, 0.56, 0.22), vec3(0.74, 0.62, 0.36), tint);
	vec3 col = mix(porcelain, honey, dome * (0.55 + 0.45 * mottle));
	// Three soft grey-green bands across the back.
	float bands = smoothstep(0.45, 1.0, cos((at.x + 0.02 + (mottle - 0.5) * 0.06) * 19.0));
	col = mix(col, vec3(0.47, 0.47, 0.38), bands * dome * smoothstep(0.06, 0.15, at.y) * 0.60);
	// The orange ring where the mantle met the shell.
	float ring = 1.0 - smoothstep(0.0, 0.016, abs(at.y - 0.105 - (mottle - 0.5) * 0.05 - 0.02 * sin(at.x * 7.0)));
	col = mix(col, vec3(0.72, 0.30, 0.06), ring * 0.60);
	col *= 0.93 + 0.14 * fine;
	// Teeth stay white, the gaps and the mouth fall away into brown.
	float mouth = COLOR.r;
	float lip = COLOR.g;
	float gap = 0.5 - 0.5 * sign(cos(at.x * 82.0 + sign(at.z) * 0.6)) * pow(abs(cos(at.x * 82.0 + sign(at.z) * 0.6)), 0.6);
	col = mix(col, vec3(0.42, 0.20, 0.08), lip * gap * 0.80);
	col = mix(col, vec3(0.035, 0.010, 0.006), smoothstep(0.02, 0.45, mouth));
	ALBEDO = col;
	ROUGHNESS = mix(0.20 + 0.12 * fine, 0.75, mouth);
	SPECULAR = 0.55;
	CLEARCOAT = 0.7 * (1.0 - mouth);
	CLEARCOAT_ROUGHNESS = 0.08;
	AO = 1.0 - 0.95 * smoothstep(0.0, 0.5, mouth);
	AO_LIGHT_AFFECT = 0.8;
	BACKLIGHT = vec3(0.10, 0.06, 0.03) * (1.0 - mouth);
}
