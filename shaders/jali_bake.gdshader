shader_type canvas_item;
render_mode unshaded;
// Moonlight through a jali, a stone screen cut into stars. Run by tools/bake.gd.
void fragment() {
	vec2 p = (UV - 0.5) * 8.0;
	vec2 c = abs(fract(p) - 0.5);
	float star = min(max(c.x, c.y), (c.x + c.y) * 0.70710678) - 0.270;
	// Small diamonds between the stars.
	vec2 k = abs(fract(p + 0.5) - 0.5);
	float gem = (k.x + k.y) * 0.70710678 - 0.085;
	float open = 1.0 - smoothstep(-0.015, 0.015, min(star, gem));
	vec2 frame = abs(UV - 0.5);
	open *= step(max(frame.x, frame.y), 0.455);
	// Thick bars between the panels of the screen.
	vec2 panel = abs(fract(p / 4.0 + 0.5) - 0.5) * 4.0;
	open *= step(0.10, min(panel.x, panel.y));
	COLOR = vec4(vec3(open), 1.0);
}
