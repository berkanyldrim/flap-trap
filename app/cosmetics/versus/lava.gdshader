shader_type canvas_item;

uniform float ratio = 1.0; // width / height
uniform float time;
uniform float rival; // 1 on the rival's half: free backgrounds then change colour

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * vec2(ratio, 1.0) * 4.0;
	p += 0.18 * vec2(sin(p.y * 1.7 + time * 0.3), cos(p.x * 1.9 + time * 0.25));
	p.y -= time * 0.06;
	vec2 cell = floor(p), f = fract(p);
	float near = 9.0, next = 9.0, tone = 0.0;
	for (int y = -1; y <= 1; y++) { // plates of crust; the cracks lie between two centres
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y)), id = cell + o;
			float d = length(o + 0.5 + 0.38 * sin(time * 0.25 + 6.28 * vec2(hash(id), hash(id + 7.0))) - f);
			if (d < near) {
				next = near;
				near = d;
				tone = hash(id + 3.0);
			} else {
				next = min(next, d);
			}
		}
	}
	float crack = next - near;
	float pulse = 0.85 + 0.15 * sin(time * 0.9 + p.x + p.y * 1.3);
	vec3 rock = mix(vec3(0.13, 0.05, 0.07), vec3(0.24, 0.10, 0.10), tone) * (0.75 + 0.5 * smoothstep(0.05, 0.6, crack));
	vec3 hot = mix(vec3(0.90, 0.20, 0.04), vec3(1.0, 0.78, 0.28), smoothstep(0.09, 0.0, crack));
	vec3 c = mix(rock, hot, smoothstep(0.13, 0.05, crack) * pulse);
	c += vec3(0.50, 0.11, 0.02) * exp(-crack * 7.0) * pulse;
	vec2 q = UV * vec2(ratio, 1.0) * 9.0 + vec2(0.4 * sin(time * 0.6 + UV.y * 9.0), time * 0.7); // sparks rise
	float h = hash(floor(q));
	c += vec3(1.0, 0.55, 0.15) * step(0.80, h) * smoothstep(0.10, 0.02, length(fract(q) - 0.5)) * (0.5 + 0.5 * sin(time * 3.0 + h * 50.0));
	COLOR = vec4(c, 1.0);
}
