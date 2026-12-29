shader_type canvas_item;
#include "places.gdshaderinc"

// `at` is the middle of the envelope. Each one bobs at its own pace.
vec3 balloon(vec3 c, vec2 p, vec2 at, float r, vec3 one, vec3 two) {
	at += vec2(0.012 * sin(time * 0.23 + r * 90.0), 0.014 * sin(time * 0.4 + r * 60.0));
	vec2 q = (p - at) / r;
	float skirt = max(abs(q.x) - mix(0.80, 0.20, smoothstep(0.55, 1.35, q.y)), max(0.55 - q.y, q.y - 1.35));
	float bag = min(length(q) - 1.0, skirt);
	float wide = sqrt(max(1.0 - q.y * q.y * step(q.y, 0.0), 0.05)) * mix(1.0, 0.24, smoothstep(0.2, 1.35, q.y));
	float gore = asin(clamp(q.x / wide, -1.0, 1.0)) * 8.0 / 3.1416;
	vec3 cloth = mix(one, two, step(0.5, fract(gore * 0.5 + 0.25))) * (1.05 - 0.30 * smoothstep(-0.6, 1.0, q.x + 0.4 * q.y));
	c = mix(c, vec3(0.42, 0.26, 0.16), smoothstep(0.03, 0.0, min(max(abs(q.x) - 0.16, abs(q.y - 1.72) - 0.12), max(abs(abs(q.x) - 0.15) - 0.015, abs(q.y - 1.48) - 0.16))));
	return mix(c, cloth, smoothstep(0.03, 0.0, bag));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	float side = ratio * 0.36;
	vec3 c = mix(vec3(0.36, 0.55, 0.82), vec3(0.98, 0.74, 0.62), smoothstep(0.0, 0.55, p.y));
	c = mix(c, vec3(1.0, 0.86, 0.62), smoothstep(0.45, 0.8, p.y));
	c += vec3(0.30, 0.20, 0.05) * exp(-length(p - vec2(-side * 0.6, 0.66)) * 5.0);
	c = mix(c, vec3(0.86, 0.60, 0.54), ink(hill(p, 0.78, 0.09, 0.6)));
	c = balloon(c, p, vec2(side, 0.17), 0.115, vec3(0.88, 0.24, 0.24), vec3(1.0, 0.86, 0.55));
	c = balloon(c, p, vec2(-side, 0.30), 0.100, vec3(0.16, 0.52, 0.72), vec3(0.98, 0.94, 0.86));
	c = balloon(c, p, vec2(-side * 0.42, 0.09), 0.055, vec3(0.95, 0.60, 0.18), vec3(0.70, 0.22, 0.34));
	c = balloon(c, p, vec2(side * 0.95, 0.50), 0.060, vec3(0.50, 0.30, 0.62), vec3(1.0, 0.80, 0.40));
	c = balloon(c, p, vec2(side * 0.40, 0.05), 0.038, vec3(0.20, 0.60, 0.50), vec3(1.0, 0.94, 0.80));
	for (int i = 0; i < 7; i++) { // fairy chimneys with their stone caps
		float n = float(i);
		float x = (n / 6.0 - 0.5) * ratio * 1.02 + 0.03 * sin(n * 5.0);
		float high = 0.17 + 0.07 * hash(vec2(n, 2.0));
		float top = 0.97 - high;
		float rock = min(cone(p, x, top - 0.06, 0.085, high + 0.12), max(cone(p, x, top - 0.075, 0.060, 0.07), -1.0));
		vec3 stone = mix(vec3(0.94, 0.72, 0.54), vec3(0.70, 0.42, 0.36), smoothstep(-0.03, 0.05, p.x - x));
		stone *= mix(0.62, 1.0, step(top - 0.005, p.y)) * (0.96 + 0.04 * sin(p.y * 160.0));
		c = mix(c, stone, ink(rock));
		c = mix(c, vec3(0.38, 0.20, 0.22), ink(disc(p, x + 0.004, top + 0.09, 0.011)));
	}
	c = mix(c, vec3(0.72, 0.44, 0.36), ink(hill(p, 0.985, 0.03, 4.0)));
	COLOR = vec4(c, 1.0);
}
