shader_type canvas_item;
#include "places.gdshaderinc"

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	float side = ratio * 0.36;
	vec3 c = mix(vec3(0.34, 0.42, 0.56), vec3(0.82, 0.74, 0.70), smoothstep(0.0, 0.8, p.y));
	for (int i = 0; i < 4; i++) { // clouds
		float n = float(i);
		float x = (fract(n * 0.31 + time * 0.006 * (1.0 + 0.3 * n)) - 0.5) * (ratio + 0.6);
		float y = 0.08 + 0.09 * n;
		float puff = min(min(disc(p, x, y, 0.050), disc(p, x + 0.055, y + 0.012, 0.038)), min(disc(p, x - 0.055, y + 0.014, 0.034), box(p, x, y + 0.036, 0.085, 0.012)));
		c = mix(c, vec3(0.90, 0.90, 0.93), smoothstep(0.012, 0.0, puff) * 0.65);
	}
	float block = 0.70 + 0.07 * hash(vec2(floor(p.x * 15.0), 6.0));
	c = mix(c, vec3(0.50, 0.46, 0.54), step(block, p.y));
	// The great wheel at the left.
	vec2 w = p - vec2(-side, 0.56);
	float turn = atan(w.y, w.x) + time * 0.06;
	float r = length(w);
	float wheel = min(abs(r - 0.135) - 0.004, max(abs(sin(turn * 8.0)) * r / 8.0 - 0.0012, r - 0.135));
	wheel = min(wheel, max(abs(abs(w.x) - 0.42 * w.y) - 0.004, max(-w.y, w.y - 0.25)));
	vec2 pod = vec2(abs(fract(turn * 16.0 / 6.2832) - 0.5) * 6.2832 / 16.0 * r, r - 0.147);
	c = mix(c, vec3(0.94, 0.94, 0.98), ink(wheel));
	c = mix(c, vec3(0.28, 0.44, 0.66), ink(length(pod) - 0.0095));
	// Big Ben.
	vec2 q = vec2(p.x - side, p.y);
	float stone = min(min(box(q, 0.0, 0.66, 0.048, 0.20), box(q, 0.0, 0.42, 0.058, 0.062)), min(cone(q, 0.0, 0.17, 0.052, 0.19), box(q, 0.0, 0.365, 0.064, 0.008)));
	vec3 sand = mix(vec3(0.82, 0.62, 0.38), vec3(0.58, 0.40, 0.28), smoothstep(-0.03, 0.05, q.x));
	sand *= 0.84 + 0.16 * step(0.3, abs(fract(q.x * 52.0) - 0.5) * 2.0);
	sand = mix(sand, vec3(0.26, 0.34, 0.40), step(q.y, 0.355));
	c = mix(c, sand, ink(stone));
	c = mix(c, vec3(0.86, 0.66, 0.30), ink(disc(q, 0.0, 0.42, 0.049)));
	c = mix(c, vec3(1.0, 0.98, 0.88), ink(disc(q, 0.0, 0.42, 0.043)));
	c = mix(c, vec3(0.12, 0.12, 0.18), ink(min(box(q, 0.0, 0.403, 0.0025, 0.018), max(abs(q.y - 0.42 - q.x * 0.5) - 0.003, abs(q.x - 0.012) - 0.013))));
	c = mix(c, vec3(0.30, 0.31, 0.38), step(0.86, p.y));
	c = mix(c, vec3(0.90, 0.88, 0.84), ink(max(abs(p.y - 0.965) - 0.004, 0.25 - abs(fract(p.x * 6.0) - 0.5))));
	// A red bus drives by.
	vec2 b = vec2(p.x - (fract(time * 0.045 + 0.32) - 0.5) * (ratio + 0.45), p.y);
	c = mix(c, vec3(0.86, 0.13, 0.14), ink(box(b, 0.0, 0.858, 0.125, 0.062)));
	float glass = min(box(b, 0.0, 0.825, 0.113, 0.015), box(b, 0.0, 0.873, 0.113, 0.015));
	c = mix(c, vec3(0.98, 0.90, 0.66), ink(max(glass, 0.06 - abs(fract(b.x * 22.0) - 0.5) * 0.5)));
	c = mix(c, vec3(0.08, 0.08, 0.11), ink(disc(vec2(abs(b.x), b.y), 0.075, 0.922, 0.019)));
	COLOR = vec4(c, 1.0);
}
