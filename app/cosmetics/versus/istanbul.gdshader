shader_type canvas_item;
#include "places.gdshaderinc"

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	float side = ratio * 0.36;
	vec3 c = mix(vec3(0.10, 0.12, 0.34), vec3(0.72, 0.34, 0.42), smoothstep(0.0, 0.5, p.y));
	c = mix(c, vec3(0.98, 0.66, 0.36), smoothstep(0.40, 0.75, p.y));
	c += stars(p) * smoothstep(0.35, 0.1, p.y);
	float moon = max(disc(p, -side, 0.15, 0.062), -disc(p, -side + 0.026, 0.142, 0.052));
	c = mix(c, vec3(1.0, 0.95, 0.80), ink(moon));
	c = mix(c, vec3(0.56, 0.28, 0.42), ink(hill(p, 0.70, 0.07, 2.0)));
	// The bridge over the Bosphorus.
	float span = 0.62 + 0.30 * p.x * p.x / (ratio * ratio * 0.09);
	float cable = max(abs(p.y - min(span, 0.715)) - 0.003, abs(p.x) - ratio * 0.3);
	float rope = max(max(abs(fract(p.x * 36.0) - 0.5) / 36.0 - 0.001, span - p.y), max(p.y - 0.715, abs(p.x) - ratio * 0.3));
	float bridge = min(min(cable, rope), box(p, 0.0, 0.717, ratio, 0.005));
	bridge = min(bridge, min(box(p, -ratio * 0.17, 0.66, 0.006, 0.12), box(p, ratio * 0.17, 0.66, 0.006, 0.12)));
	c = mix(c, vec3(0.36, 0.16, 0.34), ink(bridge));
	c = mix(c, mix(vec3(0.88, 0.50, 0.40), vec3(0.18, 0.16, 0.38), smoothstep(0.77, 1.0, p.y)), step(0.77, p.y));
	c += vec3(0.9, 0.6, 0.35) * glints(p, 0.0) * step(0.77, p.y) * 0.6;
	// A mosque with four minarets at the right, the Galata tower at the left.
	float m = side - 0.014;
	vec2 q = vec2(abs(p.x - m), p.y);
	float dome = min(max(disc(p, m, 0.62, 0.075), p.y - 0.62), box(p, m, 0.65, 0.070, 0.035));
	float mosque = min(min(dome, max(disc(q, 0.066, 0.665, 0.045), q.y - 0.67)), min(box(p, m, 0.72, 0.105, 0.06), box(p, m, 0.535, 0.002, 0.02)));
	float tall = min(min(box(q, 0.118, 0.60, 0.008, 0.18), box(q, 0.118, 0.53, 0.013, 0.005)), min(box(q, 0.118, 0.60, 0.013, 0.005), cone(q, 0.118, 0.37, 0.009, 0.055)));
	float galata = min(min(box(p, -side, 0.68, 0.042, 0.11), box(p, -side, 0.575, 0.050, 0.010)), min(box(p, -side, 0.545, 0.038, 0.022), cone(p, -side, 0.42, 0.045, 0.105)));
	vec3 dark = mix(vec3(0.30, 0.13, 0.32), vec3(0.16, 0.08, 0.24), smoothstep(0.4, 0.8, p.y));
	c = mix(c, dark, ink(min(min(mosque, tall), galata)));
	float lights = windows(p + 0.013, 32.0) * ink(min(box(p, m, 0.725, 0.095, 0.035), box(p, -side, 0.68, 0.030, 0.08)));
	c = mix(c, vec3(1.0, 0.80, 0.42), lights * 0.9);
	COLOR = vec4(c, 1.0);
}
