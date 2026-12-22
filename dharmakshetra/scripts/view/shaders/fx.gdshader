shader_type spatial;
// Effects atlas in maths: one shader, `kind` picks the shape. Alpha-blended, because added light turns plain white on pale stone. t runs 0..1 over the effect.
// 0 soft glow (billboard)  1 star flash (billboard)  2 shock ring (ground)  3 ground glow disc  4 streak
// 5 pillar (cylinder)  6 bubble (sphere)  7 stun stars (ground plane quad)  8 flame strip (ground)  9 water ring  10 steady cast circle
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform int kind = 0;
uniform vec4 color : source_color = vec4(1.0);
uniform float t = 0.0;
uniform float energy = 1.0;

void vertex() {
	if (kind <= 1) {
		float sx = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		VERTEX *= sx;
	}
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 0.0; float hot = 0.0; float fade = 1.0 - t;
	if (kind == 0) { a = pow(clamp(1.0 - r, 0.0, 1.0), 2.2) * fade; hot = pow(clamp(1.0 - r * 2.2, 0.0, 1.0), 1.5) * fade; }
	else if (kind == 1) {
		float ang = atan(p.y, p.x);
		float rays = pow(abs(cos(ang * 3.0 + 0.6)), 14.0) + 0.6 * pow(abs(cos(ang * 4.0 + 2.0)), 22.0);
		a = (rays * clamp(1.0 - r, 0.0, 1.0) + pow(clamp(1.0 - r * 1.5, 0.0, 1.0), 2.0) * 1.4) * fade * fade;
		hot = pow(clamp(1.0 - r * 2.6, 0.0, 1.0), 1.2) * fade;
	}
	else if (kind == 2) {
		float k = 1.0 - pow(1.0 - t, 2.6);
		float d = r - k * 0.93;
		a = smoothstep(-0.34 * (1.0 - 0.5 * t), 0.0, d) * smoothstep(0.045, 0.0, d);
		a = a * a * fade * 1.5; hot = smoothstep(0.05, 0.0, abs(d + 0.02)) * fade * 0.8;
	}
	else if (kind == 3) { a = pow(clamp(1.0 - r, 0.0, 1.0), 1.4) * fade; hot = 0.25 * a; }
	else if (kind == 4) {
		float w = 1.0 - abs(p.x) / mix(0.12, 1.0, pow(clamp(1.0 - UV.y, 0.0, 1.0), 0.8));
		a = clamp(w, 0.0, 1.0) * pow(1.0 - UV.y, 1.6) * fade; hot = pow(clamp(w, 0.0, 1.0), 3.0) * pow(1.0 - UV.y, 4.0) * fade;
	}
	else if (kind == 5) {
		float v = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);     // cylinder sides use the top half of the UV space
		float n = 0.65 + 0.35 * noise(vec2(UV.x * 26.0, v * 3.0 - t * 5.0));
		a = pow(1.0 - v, 1.7) * n * smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.45, t) * 0.85; hot = 0.25 * a;
	}
	else if (kind == 6) {
		float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		a = (pow(f, 2.6) * 1.1 + 0.05) * smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.5, t);
		a += smoothstep(0.08, 0.0, abs(UV.y - (1.0 - t * 1.4))) * 0.35 * fade; hot = 0.3 * a;
	}
	else if (kind == 7) {
		for (int i = 0; i < 4; i++) {
			float an = TIME * 3.4 + float(i) * 1.5708;
			vec2 q = p - vec2(cos(an), sin(an)) * 0.7;
			float s = clamp(1.0 - (abs(q.x) + abs(q.y)) * 4.2 + abs(abs(q.x) - abs(q.y)) * 1.6, 0.0, 1.0);
			a += smoothstep(0.0, 0.3, s); hot += smoothstep(0.35, 0.8, s);
		}
		a += smoothstep(0.05, 0.0, abs(r - 0.7)) * 0.18;
	}
	else if (kind == 8) {
		float n = noise(vec2(p.x * 3.0, UV.y * 14.0 + t * 9.0)) * 0.6 + noise(vec2(p.x * 7.0, UV.y * 30.0 + t * 16.0)) * 0.4;
		float front = smoothstep(0.0, 0.06, t * 3.2 - (1.0 - UV.y));
		float body = clamp(1.0 - abs(p.x) * 1.15, 0.0, 1.0);
		a = body * smoothstep(0.25, 0.8, n + body * 0.45) * front * smoothstep(1.0, 0.4, t) * 1.2; hot = pow(body, 5.0) * a * 0.8;
	}
	else if (kind == 9) {
		float k = 1.0 - pow(1.0 - t, 2.0);
		float w = noise(vec2(atan(p.y, p.x) * 4.0, r * 9.0 - t * 6.0));
		float crest = smoothstep(0.22, 0.0, abs(r - k * 0.86 + (w - 0.5) * 0.09));
		a = (crest * 1.1 + smoothstep(k * 0.95, 0.0, r) * 0.45 * w) * smoothstep(1.0, 0.45, t) * step(r, 0.98); hot = pow(crest, 4.0) * fade * 0.7;
	}
	else if (kind == 10) {
		float an = atan(p.y, p.x) + TIME * 0.9;
		float dash = smoothstep(0.35, 0.5, abs(fract(an * 12.0 / 6.28318) - 0.5) * 1.4);
		a = smoothstep(0.03, 0.0, abs(r - 0.9)) + smoothstep(0.05, 0.0, abs(r - 0.74)) * dash * 0.9 + smoothstep(0.2, 0.9, r) * step(r, 0.9) * 0.3;
		a *= smoothstep(0.0, 0.15, t) * smoothstep(1.0, 0.7, t);
	}
	a = max(a, 0.0); hot = max(hot, 0.0);
	ALBEDO = mix(color.rgb, vec3(1.0), 0.85 * hot / (a + hot + 0.001));
	ALPHA = clamp((a + hot) * energy, 0.0, 1.0) * color.a;
}
