shader_type spatial;
render_mode cull_disabled;
// A coconut palm's leaf. UV.x runs out along it, UV.y from edge to edge.
uniform float dry = 0.0;
varying float along;
void vertex() {
	along = UV.x;
	float sway = sin(TIME * 0.9 + MODEL_MATRIX[3].x) * 0.6 + sin(TIME * 1.7 + UV.x * 3.0) * 0.4;
	VERTEX.y += 0.14 * sway * UV.x * UV.x * (1.0 - dry);
	VERTEX.z += 0.16 * sway * UV.x * UV.x * (1.0 - dry);
}
void fragment() {
	float side = abs(UV.y - 0.5) * 2.0;
	// Leaflets slant towards the tip.
	float blade = fract(UV.x * 26.0 - side * 1.5);
	float width = sin(3.14159 * pow(clamp(UV.x, 0.0, 1.0), 0.55));
	if (side > 0.05 && (side > width || blade > 0.62 - 0.25 * side)) discard;
	vec3 col = mix(vec3(0.045, 0.145, 0.022), vec3(0.17, 0.27, 0.045), side * 0.6 + 0.4 * UV.x);
	col = mix(col, vec3(0.34, 0.25, 0.08), 1.0 - smoothstep(0.03, 0.07, side));
	ALBEDO = mix(col, vec3(0.17, 0.105, 0.045) + col * 0.35, dry);
	ROUGHNESS = mix(0.45, 0.85, dry);
	BACKLIGHT = vec3(0.10, 0.22, 0.02) * (1.0 - dry);
}
