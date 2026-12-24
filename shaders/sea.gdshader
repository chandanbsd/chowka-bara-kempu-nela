shader_type spatial;
// The Arabian Sea on a calm morning, turquoise over the sand and deep blue
// beyond, with small waves running up the beach.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float shore = -9.0;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float swell(vec2 p) {
	return texture(noise_pack, p * vec2(0.035, 0.11) + vec2(0.0, TIME * 0.012)).r + texture(noise_pack, p * vec2(0.09, 0.27) + vec2(TIME * 0.006, TIME * 0.021)).r * 0.5;
}

void fragment() {
	vec2 p = world.xz;
	float out_ = shore - p.y;
	float line = 0.55 * sin(TIME * 0.55) + 0.9 * (texture(noise_pack, vec2(p.x * 0.028, TIME * 0.006)).r - 0.5);
	float depth = out_ + line;
	vec3 shallow = vec3(0.13, 0.42, 0.40);
	vec3 deep = vec3(0.008, 0.115, 0.215);
	vec3 col = mix(shallow, deep, smoothstep(0.5, 13.0, depth));
	float lace = texture(noise_pack, p * vec2(0.16, 0.22) + vec2(0.0, TIME * 0.015)).b;
	float foam = smoothstep(0.55, 0.0, abs(depth - 0.35)) * (0.55 + 0.45 * smoothstep(0.30, 0.05, lace));
	foam = max(foam, smoothstep(2.4, 0.2, depth) * smoothstep(0.085, 0.02, lace) * 0.8);
	// Two lines of breaking waves further out.
	for (int i = 0; i < 2; i++) {
		float at = 3.6 + 4.2 * float(i) - 1.5 * fract(TIME * 0.05 + 0.5 * float(i)) + 1.6 * (texture(noise_pack, vec2(p.x * 0.013 + 0.3 * float(i), 0.6)).r - 0.5);
		float crest = smoothstep(0.42, 0.0, abs(depth - at));
		foam = max(foam, crest * smoothstep(0.34, 0.62, texture(noise_pack, vec2(p.x * 0.03, TIME * 0.02 + float(i))).a) * 0.9);
	}
	col = mix(col, vec3(0.92, 0.95, 0.93), foam);
	float e = 0.12;
	float h = swell(p);
	vec2 slope = vec2(swell(p + vec2(e, 0.0)) - h, swell(p + vec2(0.0, e)) - h) / e;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x * 0.35, 1.0, -slope.y * 0.35)), 0.0)).xyz);
	// Out by the horizon it melts into the haze.
	float haze = smoothstep(40.0, 140.0, out_);
	ALBEDO = mix(col, vec3(0.10, 0.30, 0.42), haze);
	ROUGHNESS = mix(mix(0.10, 0.8, foam), 0.9, haze);
	SPECULAR = 0.5;
	ALPHA = smoothstep(-0.05, 0.45, depth);
}
