shader_type canvas_item;

uniform float ratio = 1.0; // width / height
uniform float time;
uniform float rival; // 1 on the rival's half: free backgrounds then change colour

float hill(float x, float at, float high, float seed) {
	return at - high * (0.5 + 0.5 * sin(x * 2.3 + seed)) - high * 0.35 * sin(x * 5.1 + seed * 2.0);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ratio, UV.y);
	vec3 c = mix(vec3(0.24, 0.13, 0.36), vec3(0.80, 0.30, 0.30), smoothstep(0.0, 0.45, p.y));
	c = mix(c, vec3(0.97, 0.62, 0.28), smoothstep(0.35, 0.68, p.y));
	vec2 sun = vec2(0.0, 0.55);
	float d = length(p - sun);
	c += vec3(0.45, 0.22, 0.05) * exp(-d * 5.0);
	c = mix(c, vec3(1.0, 0.86, 0.52), smoothstep(0.125, 0.12, d));
	for (int i = 0; i < 3; i++) { // long thin clouds drift by
		float n = float(i);
		float x = fract(p.x * 0.45 + n * 0.37 + time * (0.008 + 0.004 * n)) - 0.5;
		float y = p.y - 0.16 - 0.12 * n;
		c = mix(c, vec3(1.0, 0.62, 0.48), 0.55 * smoothstep(0.025, 0.0, abs(y + 0.008 * sin(x * 30.0)) + 0.12 * x * x * 4.0 - 0.012));
	}
	c = mix(c, vec3(0.55, 0.24, 0.30), smoothstep(0.0, 0.004, p.y - hill(p.x, 0.66, 0.05, 1.0)));
	// A windmill turns on the middle hill.
	vec2 m = p - vec2(0.24 * ratio, 0.53);
	float post = max(abs(m.x) - 0.018 - 0.07 * m.y, max(-m.y - 0.02, m.y - 0.24));
	float turn = mod(atan(m.y, m.x) + time * 0.4 + 0.5, 1.5708) - 0.7854; // one of four sails
	vec2 q = length(m) * vec2(cos(turn), sin(turn));
	float sail = min(max(abs(q.x - 0.075) - 0.045, abs(q.y - 0.014) - 0.014), max(abs(q.x - 0.06) - 0.06, abs(q.y) - 0.003));
	c = mix(c, vec3(0.26, 0.10, 0.20), smoothstep(0.003, 0.0, min(post, sail)));
	c = mix(c, vec3(0.38, 0.15, 0.24), smoothstep(0.0, 0.004, p.y - hill(p.x, 0.76, 0.06, 3.4)));
	float ears = 0.035 * abs(sin(p.x * 60.0 + 0.5 * sin(time + p.x * 6.0))); // wheat in front
	c = mix(c, mix(vec3(0.30, 0.12, 0.14), vec3(0.16, 0.06, 0.12), smoothstep(0.85, 1.0, p.y)), smoothstep(0.0, 0.006, p.y - hill(p.x, 0.90, 0.04, 5.0) + ears));
	COLOR = vec4(c, 1.0);
}
