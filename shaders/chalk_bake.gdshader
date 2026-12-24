shader_type canvas_item;
render_mode unshaded;
// Draws the chalk board into a greyscale pressure mask. Run by tools/bake.gd.
uniform float extent = 8.4;
uniform int count = 0;
uniform vec4 strokes[80];
uniform int corners = 1;
uniform float corner_at = 3.35;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}
float stroke(vec2 p, vec2 a, vec2 b, float id, float width) {
	vec2 d = b - a;
	float len = length(d);
	d /= len;
	float t = dot(p - a, d);
	float side = dot(p - a, vec2(-d.y, d.x));
	side += (noise(t * 0.8 + id * 17.0) - 0.5) * 0.07 + (noise(t * 5.0 + id * 31.0) - 0.5) * 0.012;
	float w = width * (0.75 + 0.5 * noise(t * 1.7 + id * 7.0));
	float over = max(max(-t, t - len), 0.0);
	float dist = length(vec2(side, over));
	float press = 0.62 + 0.38 * noise(t * 2.3 + id * 3.0);
	press *= 0.80 + 0.20 * noise(t * 13.0 + id * 5.0);
	// Chalk bites at the start of a stroke and lifts at the end.
	press *= 1.0 + 0.22 * exp(-abs(t) * 9.0) - 0.25 * smoothstep(len - 0.5, len, t);
	float body = 1.0 - smoothstep(w * 0.55, w, dist);
	float dust = exp(-dist * dist / 0.018) * 0.13;
	return max(body * press, dust);
}
float petals(vec2 p, float r0, float r1, float n, float turn, float width) {
	float a = atan(p.y, p.x) + turn;
	float r = length(p);
	float f = r0 + (r1 - r0) * pow(abs(cos(a * n * 0.5)), 1.3);
	float slope = (r1 - r0) * n * 0.55 * abs(sin(a * n));
	float dist = abs(r - f) / sqrt(1.0 + slope * slope / max(r * r, 0.0004));
	float press = 0.6 + 0.4 * noise(a * 4.0 + n * 9.0);
	return max((1.0 - smoothstep(width * 0.5, width, dist)) * press, exp(-dist * dist / 0.004) * 0.08);
}
float dot_at(vec2 p, vec2 at, float r) {
	return (1.0 - smoothstep(r * 0.6, r, length(p - at))) * 0.95;
}
// Returns chalk pressure, powder amount and powder colour.
vec3 rangoli(vec2 p) {
	float a = atan(p.y, p.x);
	float r = length(p);
	float m = petals(p, 0.20, 0.50, 8.0, 0.0, 0.021);
	m = max(m, petals(p, 0.20, 0.38, 8.0, 0.3927, 0.017));
	float ring = abs(r - 0.165) ;
	m = max(m, (1.0 - smoothstep(0.009, 0.018, ring)) * (0.65 + 0.35 * noise(a * 4.0)));
	for (int i = 0; i < 8; i++) {
		float t = 0.7854 * float(i);
		m = max(m, dot_at(p, vec2(cos(t), sin(t)) * 0.585, 0.028));
		m = max(m, dot_at(p, vec2(cos(t + 0.3927), sin(t + 0.3927)) * 0.475, 0.021));
	}
	m = max(m, dot_at(p, vec2(0.0), 0.040));
	float outer = 0.20 + 0.30 * pow(abs(cos(a * 4.0)), 1.3);
	float inner = 0.20 + 0.18 * pow(abs(cos((a + 0.3927) * 4.0)), 1.3);
	float fill = 1.0 - smoothstep(outer - 0.075, outer - 0.020, r);
	float fill2 = 1.0 - smoothstep(inner - 0.070, inner - 0.020, r);
	float hub = 1.0 - smoothstep(0.115, 0.150, r);
	float gap = smoothstep(0.180, 0.205, r);
	float amount = max(max(fill, fill2) * gap, hub);
	float hue = r < 0.17 ? 0.0 : (outer > inner ? 0.5 : 1.0);
	return vec3(m, amount, hue);
}
void fragment() {
	vec2 p = (UV - 0.5) * extent;
	vec3 drawn = vec3(0.0);
	for (int i = 0; i < count; i++) {
		drawn.r = max(drawn.r, stroke(p, strokes[i].xy, strokes[i].zw, float(i) + 1.0, 0.034));
	}
	if (corners == 1) {
		vec3 flower = rangoli(abs(p) - vec2(corner_at));
		drawn = vec3(max(drawn.r, flower.x), flower.yz);
	}
	COLOR = vec4(clamp(drawn, 0.0, 1.0), 1.0);
}
