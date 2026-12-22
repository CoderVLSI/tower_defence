shader_type spatial;
// Placement grid over the player half of the board, with one highlighted cell.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec2 cells = vec2(6.0, 4.0);
uniform vec2 hover = vec2(-1.0);
uniform vec2 origin = vec2(-1.0);
uniform float valid = 1.0;
uniform float alpha = 1.0;
uniform vec3 color : source_color = vec3(1.0, 0.97, 0.85);
float rbox(vec2 p, float b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 g = UV * cells;
	vec2 id = floor(g); vec2 f = fract(g) - 0.5;
	float d = rbox(f, 0.45, 0.09); float aa = fwidth(g.x) + 0.004;
	float line = smoothstep(0.024 + aa, 0.024, abs(d));
	float inside = smoothstep(aa, -aa, d);
	float a = line * 0.8 + inside * 0.12; vec3 c = color;
	if (distance(id, origin) < 0.1) { a = max(a, inside * 0.16 + line * 0.5); }
	if (distance(id, hover) < 0.1) {
		c = mix(vec3(0.95, 0.12, 0.06), vec3(0.35, 1.0, 0.45), valid);
		float pulse = 0.85 + 0.15 * sin(TIME * 7.0);
		a = (line + inside * (0.26 + 0.35 * smoothstep(-0.2, 0.0, d))) * pulse;
	}
	ALBEDO = c; ALPHA = clamp(a, 0.0, 1.0) * alpha;
}
