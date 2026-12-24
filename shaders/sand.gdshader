shader_type spatial;
// Damp sand above the tide line, with the board drawn in it by finger: soft
// furrows, with the sand pushed up along both sides.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chalk_mask : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float chalk_extent = 8.4;
uniform float shore = -9.0;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float furrow(vec2 p) {
	vec2 uv = p / chalk_extent + 0.5;
	vec2 e = vec2(chalk_extent / 2048.0 * 3.0, 0.0) / chalk_extent;
	float m = texture(chalk_mask, uv).r * 0.52;
	m += (texture(chalk_mask, uv + e.xy).r + texture(chalk_mask, uv - e.xy).r + texture(chalk_mask, uv + e.yx).r + texture(chalk_mask, uv - e.yx).r) * 0.12;
	return m;
}

float shape(vec2 p) {
	float h = texture(noise_pack, p * 0.055).r * 0.62 + texture(noise_pack, p * 0.21 + 0.3).r * 0.20 + texture(noise_pack, p * 0.8).a * 0.026;
	// Ripples left by the wind, away from where people have been sitting.
	float away = smoothstep(4.6, 8.0, length(p * vec2(0.8, 1.0)));
	h += away * 0.032 * sin(p.y * 9.0 + p.x * 1.5 + 5.0 * texture(noise_pack, p * 0.045).r);
	float f = furrow(p);
	h += 0.11 * smoothstep(0.03, 0.16, f) - 0.34 * smoothstep(0.14, 0.60, f);
	return h;
}

void fragment() {
	vec2 p = world.xz;
	vec4 broad = texture(noise_pack, p * 0.035 + 0.2);
	vec4 near = texture(noise_pack, p * 0.6);
	float grain = texture(noise_pack, p * 3.1).g;
	float grain2 = texture(noise_pack, p * 4.3 + 0.4).g;
	vec3 col = mix(vec3(0.355, 0.235, 0.128), vec3(0.500, 0.355, 0.205), smoothstep(0.25, 0.75, broad.r * 0.7 + near.r * 0.3));
	col = mix(col, vec3(0.70, 0.58, 0.42), smoothstep(0.64, 0.76, grain) * 0.45);
	col = mix(col, vec3(0.10, 0.055, 0.032), smoothstep(0.66, 0.76, grain2) * 0.60);
	float f = smoothstep(0.26, 0.56, furrow(p));
	// Damp, darker sand shows where a finger has gone through the dry top.
	col = mix(col, col * vec3(0.40, 0.35, 0.33), f);
	// Coloured powders in the corners, as on any festival morning.
	vec3 drawn = texture(chalk_mask, p / chalk_extent + 0.5).rgb;
	vec3 pinch = mix(vec3(0.86, 0.42, 0.010), vec3(0.62, 0.012, 0.10), smoothstep(0.25, 0.42, drawn.b));
	pinch = mix(pinch, vec3(0.02, 0.22, 0.26), smoothstep(0.60, 0.80, drawn.b));
	col = mix(col, pinch, smoothstep(grain * 0.8, grain * 0.8 + 0.35, drawn.g) * 0.72 * (1.0 - f));
	// Wet by the last wave.
	float wet = smoothstep(2.6, 0.6, p.y - shore + (broad.a - 0.5) * 1.6);
	col = mix(col, col * 0.42, wet);

	float e = 0.022;
	float h = shape(p);
	vec2 slope = vec2(shape(p + vec2(e, 0.0)) - h, shape(p + vec2(0.0, e)) - h) / e;
	vec3 n = normalize(vec3(-slope.x * 0.19, 1.0, -slope.y * 0.19));
	n = normalize(n + vec3(grain - 0.5, 0.0, grain2 - 0.5) * 0.20);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(n, vec3(0.0, 1.0, 0.0), wet * 0.9), 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(0.94, 0.12, wet);
	SPECULAR = mix(0.15, 0.5, wet);
	AO = 1.0 - 0.35 * f;
}
