shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// The flame of an oil lamp, leaning and stretching in the draught.
varying float up;
void vertex() {
	up = VERTEX.y;
	vec2 at = MODEL_MATRIX[3].xz;
	float sway = sin(TIME * 5.1 + at.x * 3.0) * 0.6 + sin(TIME * 9.7 + at.y * 5.0) * 0.4;
	VERTEX.xz += vec2(0.09, 0.04) * sway * up * up;
	VERTEX.y *= 1.0 + 0.07 * sin(TIME * 11.0 + at.x);
}
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.4);
	vec3 col = mix(vec3(1.0, 0.50, 0.10), vec3(1.0, 0.20, 0.02), smoothstep(0.35, 1.0, up));
	col = mix(vec3(0.20, 0.28, 0.9) * 0.5, col, smoothstep(0.02, 0.22, up));
	ALBEDO = col * 1.5 * edge;
}
