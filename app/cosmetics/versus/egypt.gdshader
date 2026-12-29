shader_type canvas_item;
#include "places.gdshaderinc"

// One side lies in the light, the other in the shade.
vec3 pyramid(vec3 c, vec2 p, float x, float top, float wide, float foot) {
	float d = cone(p, x, top, wide * 0.5, foot - top);
	float edge = x + 0.14 * wide * (p.y - top) / (foot - top);
	vec3 stone = mix(vec3(0.95, 0.72, 0.42), vec3(0.66, 0.42, 0.28), step(edge, p.x));
	stone *= 0.93 + 0.07 * step(0.25, fract(p.y * 46.0));
	return mix(c, stone, ink(d));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	float side = ratio * 0.36;
	vec3 c = mix(vec3(0.30, 0.52, 0.74), vec3(0.99, 0.80, 0.50), smoothstep(0.0, 0.6, p.y));
	c += vec3(0.35, 0.22, 0.05) * exp(-length(p - vec2(-side * 0.75, 0.20)) * 4.5);
	c = mix(c, vec3(1.0, 0.95, 0.72), ink(disc(p, -side * 0.75, 0.20, 0.075)));
	c = pyramid(c, p, -side * 0.95, 0.46, 0.30, 0.80);
	c = pyramid(c, p, side, 0.33, 0.44, 0.84);
	c = mix(c, vec3(0.90, 0.66, 0.38), ink(hill(p, 0.83, 0.05, 2.2)));
	// Two palms at the left.
	for (int i = 0; i < 2; i++) {
		float n = float(i);
		vec2 q = p - vec2(-side + 0.10 * n - 0.03, 0.62 + 0.05 * n);
		float trunk = max(abs(q.x - 0.10 * q.y * q.y * 4.0) - 0.007 - 0.012 * q.y, max(-q.y, q.y - 0.24));
		c = mix(c, vec3(0.42, 0.26, 0.17) * (0.8 + 0.2 * step(0.5, fract(q.y * 60.0))), ink(trunk));
		float a = atan(q.y, q.x) + 0.04 * sin(time * 0.8 + n);
		float r = length(q);
		float frond = r - 0.105 * (0.35 + 0.65 * pow(abs(cos(a * 3.5 + 0.4)), 0.7)) * (1.0 - 0.35 * step(0.9, sin(a)));
		c = mix(c, vec3(0.20, 0.42, 0.24) * (0.8 + 2.5 * r), ink(frond));
	}
	float dune = hill(p, 0.94, 0.05, 5.0);
	vec3 sand = mix(vec3(0.96, 0.74, 0.44), vec3(0.78, 0.50, 0.28), smoothstep(0.88, 1.0, p.y));
	c = mix(c, sand * (0.97 + 0.03 * sin(dune * 380.0)), ink(dune));
	COLOR = vec4(c, 1.0);
}
