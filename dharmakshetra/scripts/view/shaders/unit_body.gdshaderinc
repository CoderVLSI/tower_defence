// Shared body for merged characters and props. One draw call per character:
// COLOR = albedo (sRGB), UV = (metallic, roughness), UV2 = (emission energy, unused).
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 glow : source_color = vec4(1.0, 0.8, 0.4, 0.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 rim : source_color = vec3(0.0);
#ifdef DISSOLVE
uniform float dissolve = 0.0;
uniform float body_height = 1.2;
uniform float ash = 0.0;
uniform vec3 edge : source_color = vec3(1.0, 0.75, 0.3);
varying vec3 opos;

float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
#endif

void vertex() {
#ifdef DISSOLVE
	opos = VERTEX;
#endif
}

void fragment() {
	vec3 c = COLOR.rgb;
	float fr = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	fr *= fr;
	vec3 e = c * UV2.x + rim * fr * fr;
	c = mix(c, tint.rgb * (0.35 + c), tint.a);
	e += glow.rgb * glow.a * (0.07 + 1.0 * fr);
	e += flash.rgb * flash.a;
#ifdef DISSOLVE
	float n = vnoise(opos * 13.0) * 0.55 + clamp(opos.y / body_height, 0.0, 1.0) * 0.45;
	float k = dissolve * 1.15;
	if (n < k) discard;
	float hot = smoothstep(k + 0.16, k, n) * smoothstep(0.0, 0.08, dissolve);
	c = mix(c, vec3(0.015), ash * smoothstep(0.0, 0.35, dissolve));
	e = mix(e, vec3(0.0), ash * smoothstep(0.0, 0.35, dissolve));
	e += edge * hot * mix(2.2, 1.1, ash);
	e += edge * (1.0 - ash) * dissolve * 0.7;
#endif
	ALBEDO = c;
	METALLIC = UV.x;
	ROUGHNESS = UV.y;
	EMISSION = e;
}
