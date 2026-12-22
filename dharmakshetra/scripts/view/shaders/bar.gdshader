shader_type spatial;
// Star pips + health (with shield segment and trailing damage) + mana, on one billboarded quad.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec2 size = vec2(1.0, 0.36);
uniform float hp = 1.0;
uniform float ghost = 1.0;
uniform float shield = 0.0;
uniform float mana = 0.0;
uniform float ticks = 4.0;
uniform float stars = 1.0;
uniform float bars = 1.0;     // 0 hides the bars and leaves the pips
uniform vec3 team : source_color = vec3(0.3, 0.85, 0.4);
uniform vec3 pip : source_color = vec3(1.0, 0.8, 0.25);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.xy *= size;
}

float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float star5(vec2 p, float r) {
	const vec2 k1 = vec2(0.809016994375, -0.587785252292); const vec2 k2 = vec2(-0.809016994375, -0.587785252292);
	p.x = abs(p.x); p -= 2.0 * max(dot(k1, p), 0.0) * k1; p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x); p.y -= r;
	vec2 ba = 0.45 * vec2(0.587785252292, 0.809016994375) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(size.x, -size.y);
	float aa = max(fwidth(p.x), 0.0005);
	vec4 o = vec4(0.0);
	float hw = size.x * 0.5 - 0.02;
	if (bars > 0.0) {
		vec2 q = p - vec2(0.0, -size.y * 0.5 + 0.115);
		float d = box(q, vec2(hw, 0.095), 0.045);
		o = vec4(vec3(0.045, 0.03, 0.05), smoothstep(aa, -aa, d) * 0.88);
		float x = (q.x + hw - 0.025) / (2.0 * hw - 0.05);
		float total = max(1.0, hp + shield);
		float dh = box(q - vec2(0.0, 0.028), vec2(hw - 0.022, 0.05), 0.028);
		float dm = box(q - vec2(0.0, -0.057), vec2(hw - 0.022, 0.024), 0.02);
		float ih = smoothstep(aa, -aa, dh); float im = smoothstep(aa, -aa, dm);
		float ax = max(fwidth(x), 0.0005);
		vec3 c = vec3(0.13, 0.09, 0.12);
		float a = hp / total; float b = (hp + shield) / total;
		c = mix(c, vec3(1.0, 0.93, 0.75), smoothstep(ax, -ax, x - ghost / total));
		c = mix(c, vec3(0.86, 0.93, 1.0), smoothstep(ax, -ax, x - b) * step(0.001, shield));
		vec3 hc = team * (0.82 + 0.35 * smoothstep(-0.04, 0.05, q.y));
		c = mix(c, hc, smoothstep(ax, -ax, x - a));
		float tx = x * total * ticks;
		float line = (1.0 - smoothstep(0.0, 1.3, abs(fract(tx + 0.5) - 0.5) / max(fwidth(tx), 0.0001))) * step(0.5, tx) * step(x, b - 0.01) * step(0.0, q.y);
		c = mix(c, vec3(0.03), line * 0.55);
		o.rgb = mix(o.rgb, c, ih); o.a = max(o.a, ih);
		vec3 mc = mix(vec3(0.09, 0.1, 0.17), mana >= 0.995 ? vec3(0.75, 0.92, 1.0) : vec3(0.3, 0.62, 1.0), smoothstep(ax, -ax, x - mana));
		o.rgb = mix(o.rgb, mc, im); o.a = max(o.a, im);
	}
	if (stars > 0.5) {
		float s = 0.19;
		float y0 = bars > 0.0 ? size.y * 0.5 - 0.092 : 0.0;
		float i = clamp(floor(p.x / s + stars * 0.5), 0.0, stars - 1.0);
		vec2 q = vec2(p.x - (i + 0.5 - stars * 0.5) * s, p.y - y0);
		float d = star5(q, 0.07);
		float ou = smoothstep(aa, -aa, d - 0.018); float inn = smoothstep(aa, -aa, d);
		vec3 sc = mix(vec3(0.12, 0.05, 0.02), pip * (1.0 + 4.0 * q.y), inn);
		o.rgb = mix(o.rgb, sc, ou); o.a = max(o.a, ou);
	}
	ALBEDO = pow(o.rgb, vec3(1.0));
	ALPHA = o.a;
}
