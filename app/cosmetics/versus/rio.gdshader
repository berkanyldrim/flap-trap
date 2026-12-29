shader_type canvas_item;
#include "places.gdshaderinc"

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	float side = ratio * 0.36;
	vec3 c = mix(vec3(0.16, 0.50, 0.76), vec3(0.99, 0.80, 0.52), smoothstep(0.0, 0.62, p.y));
	c = mix(c, vec3(1.0, 0.94, 0.66), ink(disc(p, -side * 0.55, 0.42, 0.070)));
	c += vec3(0.30, 0.18, 0.04) * exp(-length(p - vec2(-side * 0.55, 0.42)) * 5.0);
	c = mix(c, vec3(0.44, 0.58, 0.66), ink(hill(p, 0.70, 0.12, 0.4)));
	// The Sugarloaf, with a cable car on its way up.
	vec2 q = (p - vec2(side * 0.95, 0.72)) / vec2(0.125, 0.36);
	float loaf = (pow(pow(abs(q.x), 2.4) + pow(abs(min(q.y, 0.0)), 2.4), 1.0 / 2.4) - 1.0) * 0.12;
	vec3 rock = mix(vec3(0.42, 0.44, 0.40), vec3(0.24, 0.30, 0.32), smoothstep(-0.5, 0.8, q.x));
	c = mix(c, mix(rock, vec3(0.16, 0.42, 0.26), smoothstep(-0.55, -0.1, q.y + 0.12 * sin(p.x * 70.0))), ink(loaf));
	vec2 h = (p - vec2(side * 0.10, 0.74)) / vec2(0.16, 0.17);
	c = mix(c, vec3(0.18, 0.44, 0.28), ink((length(h) - 1.0) * 0.15));
	float line = 0.37 + (side * 0.93 - p.x) * 0.62;
	c = mix(c, vec3(0.20, 0.22, 0.28), ink(max(abs(p.y - line) - 0.0015, max(p.x - side * 0.93, side * 0.10 - p.x))));
	float cx = mix(side * 0.18, side * 0.82, 0.5 - 0.5 * cos(time * 0.12 + 2.0));
	float cy = 0.37 + (side * 0.93 - cx) * 0.62 + 0.022;
	c = mix(c, vec3(0.96, 0.78, 0.18), ink(box(p, cx, cy, 0.020, 0.012)));
	c = mix(c, vec3(0.20, 0.34, 0.48), ink(box(p, cx, cy - 0.002, 0.015, 0.005)));
	c = mix(c, mix(vec3(0.20, 0.66, 0.72), vec3(0.08, 0.42, 0.60), smoothstep(0.74, 0.9, p.y)), step(0.74, p.y));
	c += vec3(1.0, 0.92, 0.70) * glints(p, -side * 0.55) * step(0.74, p.y) * 0.5;
	// The beach and its pavement of black and white waves.
	float shore = 0.86 + 0.012 * sin(p.x * 9.0 + time * 0.5);
	c = mix(c, vec3(1.0, 1.0, 1.0), ink(shore - 0.008 - p.y));
	c = mix(c, vec3(0.98, 0.86, 0.62), ink(shore - p.y));
	float wave = fract((p.y + 0.012 * sin(p.x * 36.0)) * 26.0);
	c = mix(c, mix(vec3(0.94, 0.92, 0.88), vec3(0.18, 0.18, 0.22), step(0.5, wave)), step(0.925, p.y));
	vec2 t = p - vec2(-side * 1.02, 0.50); // a palm at the left
	float trunk = max(abs(t.x - 0.9 * t.y * t.y) - 0.008 - 0.012 * t.y, max(-t.y, t.y - 0.40));
	c = mix(c, vec3(0.46, 0.30, 0.20) * (0.8 + 0.2 * step(0.5, fract(t.y * 45.0))), ink(trunk));
	float a = atan(t.y, t.x) + 0.05 * sin(time * 0.9);
	float frond = length(t) - 0.15 * (0.30 + 0.70 * pow(abs(cos(a * 3.5 + 0.4)), 0.7)) * (1.0 - 0.35 * step(0.9, sin(a)));
	c = mix(c, vec3(0.12, 0.46, 0.24) * (0.8 + 2.0 * length(t)), ink(frond));
	COLOR = vec4(c, 1.0);
}
