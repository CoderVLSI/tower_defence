shader_type spatial;
// Steady ground ring under a unit: crisp edge plus soft inner glow. Purely geometric.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float aa = fwidth(r) + 0.01;
	float edge = smoothstep(0.80 - aa, 0.80, r) * smoothstep(0.94 + aa, 0.94, r);
	float inner = smoothstep(0.25, 0.85, r) * step(r, 0.85) * 0.38;
	ALBEDO = color.rgb * energy;
	ALPHA = color.a * clamp(edge + inner, 0.0, 1.0);
}
