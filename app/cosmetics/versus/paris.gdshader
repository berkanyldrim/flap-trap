shader_type canvas_item;
#include "places.gdshaderinc"

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	float side = ratio * 0.36;
	vec3 c = mix(vec3(0.08, 0.07, 0.26), vec3(0.42, 0.24, 0.52), smoothstep(0.0, 0.55, p.y));
	c = mix(c, vec3(0.92, 0.52, 0.56), smoothstep(0.45, 0.85, p.y));
	c += stars(p) * smoothstep(0.55, 0.2, p.y);
	c = mix(c, vec3(1.0, 0.96, 0.84), ink(disc(p, -side * 0.9, 0.17, 0.055)));
	c += vec3(0.30, 0.22, 0.12) * exp(-length(p - vec2(-side * 0.9, 0.17)) * 8.0);
	float roof = 0.80 - 0.045 * hash(vec2(floor(p.x * 13.0), 4.0)) + 0.05 * abs(fract(p.x * 13.0) - 0.5);
	c = mix(c, vec3(0.30, 0.19, 0.42), step(roof, p.y));
	c = mix(c, vec3(1.0, 0.80, 0.45), 0.8 * windows(p, 38.0) * step(roof + 0.03, p.y));
	// The Eiffel Tower.
	vec2 q = vec2(p.x - side, p.y);
	float k = clamp((q.y - 0.24) / 0.62, 0.0, 1.0);
	float wide = 0.006 + 0.034 * k + 0.095 * pow(k, 4.0);
	float iron = max(abs(q.x) - wide, max(0.24 - q.y, q.y - 0.86));
	float gate = max(length((q - vec2(0.0, 0.86)) / vec2(0.075, 0.105)) - 1.0, 0.0);
	float gap = max(abs(q.x) - wide * 0.42, max(0.62 - q.y, q.y - 0.725));
	float lace = abs(fract((q.x + q.y) * 34.0) - 0.5) + abs(fract((q.x - q.y) * 34.0) - 0.5);
	vec3 gold = mix(vec3(0.98, 0.70, 0.32), vec3(0.62, 0.34, 0.24), smoothstep(0.55, 0.75, lace));
	float on = ink(iron) * step(0.0001, gate) * (1.0 - ink(gap));
	on = max(on, ink(min(min(box(q, 0.0, 0.735, 0.060, 0.010), box(q, 0.0, 0.61, 0.034, 0.008)), min(box(q, 0.0, 0.225, 0.002, 0.03), box(q, 0.0, 0.275, 0.012, 0.006)))));
	c += vec3(0.32, 0.18, 0.06) * exp(-max(iron, 0.0) * 22.0) * step(q.y, 0.9);
	c = mix(c, gold, on);
	vec2 cell = floor(q * 70.0); // it sparkles
	c += on * vec3(1.0, 0.95, 0.80) * step(0.86, hash(cell + floor(time * 1.6 + 7.0 * hash(cell)))) * 0.7;
	c = mix(c, vec3(0.16, 0.11, 0.28), ink(hill(p, 0.93, 0.05, 2.0)));
	COLOR = vec4(c, 1.0);
}
