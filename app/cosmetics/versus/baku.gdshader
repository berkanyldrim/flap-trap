shader_type canvas_item;
#include "places.gdshaderinc"

// One of the Flame Towers; its screen of lights burns.
vec3 tower(vec3 c, vec2 p, float x, float top, float lean) {
	float k = clamp((p.y - top) / (0.80 - top), 0.0, 1.0);
	float wide = 0.050 * pow(k, 0.55) * (1.12 - 0.22 * k);
	float d = max(abs(p.x - x - lean * (1.0 - k) * (1.0 - k) * 2.0) - wide, max(top - p.y, p.y - 0.80));
	float lick = 0.5 + 0.25 * sin(p.x * 90.0 + time * 1.3) + 0.25 * sin(p.x * 47.0 - time * 0.9 + p.y * 30.0);
	vec3 fire = mix(vec3(1.0, 0.80, 0.30), vec3(0.90, 0.22, 0.08), smoothstep(1.0, 0.25, k + 0.25 * lick));
	vec2 grid = abs(fract(p * vec2(110.0, 80.0)) - 0.5);
	return mix(c, fire * (0.72 + 0.28 * step(max(grid.x, grid.y), 0.38)), ink(d));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	float side = ratio * 0.36;
	vec3 c = mix(vec3(0.03, 0.05, 0.18), vec3(0.16, 0.20, 0.44), smoothstep(0.0, 0.75, p.y));
	c += stars(p) * smoothstep(0.6, 0.3, p.y);
	c += vec3(0.42, 0.14, 0.05) * exp(-length(p - vec2(side, 0.55)) * 5.0);
	c = mix(c, vec3(0.08, 0.10, 0.24), ink(hill(p, 0.74, 0.06, 1.0)));
	float block = 0.70 + 0.09 * hash(vec2(floor(p.x * 17.0), 1.0)); // the city along the bay
	c = mix(c, vec3(0.10, 0.12, 0.28), step(block, p.y));
	c = mix(c, vec3(1.0, 0.82, 0.48), 0.75 * windows(p, 46.0) * step(block + 0.012, p.y));
	c = tower(c, p, side - 0.088, 0.32, -0.018);
	c = tower(c, p, side + 0.050, 0.36, 0.014);
	c = tower(c, p, side - 0.018, 0.24, 0.012);
	// The Maiden Tower at the left.
	float maiden = min(box(p, -side, 0.70, 0.050, 0.12), box(p, -side + 0.055, 0.73, 0.022, 0.09));
	vec3 brick = vec3(0.62, 0.42, 0.28) * (0.75 + 0.25 * step(0.35, fract(p.y * 42.0))) * (1.0 - 5.0 * abs(p.x + side) * 0.9);
	c = mix(c, brick, ink(maiden));
	c = mix(c, vec3(1.0, 0.80, 0.40), ink(min(box(p, -side, 0.64, 0.006, 0.014), box(p, -side, 0.71, 0.006, 0.014))));
	vec3 sea = mix(vec3(0.10, 0.13, 0.32), vec3(0.03, 0.05, 0.16), smoothstep(0.82, 1.0, p.y));
	sea += vec3(1.0, 0.42, 0.14) * glints(p, side) * 0.8 + vec3(0.8, 0.6, 0.35) * glints(p, -side) * 0.4;
	c = mix(c, sea, step(0.82, p.y));
	COLOR = vec4(c, 1.0);
}
