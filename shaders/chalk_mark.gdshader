shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Marks drawn on the floor during play. They are redrawn a few times a
// second, so they shimmer like hand-drawn animation.
uniform sampler2D noise_pack : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0, 0.84, 0.30, 1.0);
uniform int kind = 0; // 0 ring, 1 dot, 2 text
uniform float strength = 1.0;
uniform sampler2D text : repeat_disable, filter_linear_mipmap;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float beat = floor(TIME * 5.0);
	vec2 p = UV * 2.0 - 1.0;
	float tooth = texture(noise_pack, world.xz * 3.3).g * 0.62 + texture(noise_pack, world.xz * 1.15 + 0.3).a * 0.38;
	float press = 0.0;
	if (kind == 2) {
		press = texture(text, UV).a * 0.98;
	} else {
		vec2 jig = vec2(beat * 0.37, beat * 0.21);
		float a = atan(p.y, p.x);
		float bend = texture(noise_pack, vec2(cos(a), sin(a)) * 0.12 + jig).r - 0.5;
		float r = length(p) + bend * 0.16;
		float grain = texture(noise_pack, vec2(a * 0.10, 0.3) + jig).a;
		press = kind == 0 ? (1.0 - smoothstep(0.045, 0.105, abs(r - 0.80))) * (0.70 + 0.5 * grain) : 1.0 - smoothstep(0.55, 0.85, r);
	}
	float cover = smoothstep(tooth * 0.85 - 0.12, tooth * 0.85 + 0.20, press) * step(0.02, press);
	ALBEDO = tint.rgb;
	EMISSION = tint.rgb * 0.22;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = cover * tint.a * strength;
}
