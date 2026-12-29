shader_type canvas_item;
#include "places.gdshaderinc"

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	float side = ratio * 0.36;
	vec3 c = mix(vec3(0.52, 0.72, 0.86), vec3(0.99, 0.84, 0.78), smoothstep(0.0, 0.6, p.y));
	c = mix(c, vec3(0.90, 0.22, 0.22), ink(disc(p, -side * 0.8, 0.20, 0.095)));
	float slope = 0.24 + 0.52 * pow(abs(p.x - side * 0.15) / (ratio * 0.62), 0.72); // the mountain
	slope = max(slope, 0.335 + 0.006 * sin(p.x * 60.0));
	c = mix(c, mix(vec3(0.32, 0.42, 0.62), vec3(0.60, 0.66, 0.80), smoothstep(0.35, 0.8, p.y)), ink(slope - p.y));
	float snow = 0.45 + 0.030 * sin(p.x * 42.0) + 0.018 * sin(p.x * 91.0 + 1.0);
	c = mix(c, vec3(0.97, 0.97, 1.0), ink(max(slope - p.y, p.y - snow)));
	c = mix(c, vec3(0.98, 0.90, 0.90), 0.8 * smoothstep(0.05, 0.0, abs(p.y - 0.70 - 0.02 * sin(p.x * 5.0 + time * 0.15))));
	c = mix(c, mix(vec3(0.50, 0.68, 0.80), vec3(0.24, 0.42, 0.62), smoothstep(0.76, 1.0, p.y)), step(0.76, p.y));
	c += 0.22 * glints(p, side) * step(0.76, p.y) + 0.22 * glints(p, -side) * step(0.76, p.y);
	// A red gate stands in the water.
	vec2 q = vec2(abs(p.x - side), p.y);
	float curve = 0.555 - 2.2 * q.x * q.x;
	float gate = min(max(abs(q.y - curve) - 0.012, q.x - 0.135), box(q, 0.0, 0.625, 0.115, 0.009));
	gate = min(gate, min(max(abs(q.x - 0.078 - 0.05 * (q.y - 0.56)) - 0.010, max(0.56 - q.y, q.y - 0.86)), box(q, 0.0, 0.59, 0.010, 0.03)));
	c = mix(c, vec3(0.84, 0.20, 0.16), ink(gate));
	c = mix(c, vec3(0.20, 0.12, 0.18), ink(min(max(abs(q.y - curve + 0.016) - 0.006, q.x - 0.145), box(q, 0.090, 0.85, 0.014, 0.012))));
	for (int i = 0; i < 2; i++) { // cherry petals
		float n = float(i);
		vec2 g = p * (8.0 - 2.5 * n) + vec2(time * 0.25 + 0.4 * sin(p.y * 5.0 + time * 0.5), -time * (0.45 + 0.15 * n));
		vec2 cell = floor(g);
		float h = hash(cell + n * 9.0), t = h * 30.0 + time * (h - 0.3);
		vec2 f = fract(g) - 0.5 - 0.3 * vec2(h - 0.5, hash(cell + 4.0) - 0.5);
		f = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * f;
		c = mix(c, vec3(0.98, 0.62, 0.74), step(0.62, h) * smoothstep(0.02, 0.0, length(f * vec2(1.0, 1.9)) - 0.12));
	}
	COLOR = vec4(c, 1.0);
}
