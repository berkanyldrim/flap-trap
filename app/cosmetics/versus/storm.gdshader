shader_type canvas_item;

uniform float ratio = 1.0; // width / height
uniform float time;
uniform float rival; // 1 on the rival's half: free backgrounds then change colour

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * vec2(ratio, 1.0);
	float cloud = 0.6 * noise(p * 3.0 + vec2(time * 0.12, 0.0)) + 0.3 * noise(p * 7.0 + vec2(time * 0.2, 4.0)) + 0.1 * noise(p * 15.0 - time * 0.1);
	vec3 c = mix(vec3(0.05, 0.08, 0.20), vec3(0.25, 0.32, 0.50), cloud * (1.15 - 0.5 * UV.y));
	for (int i = 0; i < 2; i++) { // each bolt glows softly and moves on; no hard flashes
		float n = float(i);
		float beat = time * 0.28 + n * 0.5;
		float turn = floor(beat), age = fract(beat);
		float on = smoothstep(0.0, 0.12, age) * smoothstep(0.75, 0.2, age);
		float x = ratio * (0.15 + 0.7 * hash(vec2(turn, n)));
		x += 0.22 * (noise(vec2(p.y * 5.0, turn + n * 9.0)) - 0.5) + 0.07 * (noise(vec2(p.y * 19.0, turn + n * 5.0)) - 0.5);
		float d = abs(p.x - x);
		c += on * (vec3(0.75, 0.85, 1.0) * smoothstep(0.008, 0.002, d) + vec3(0.22, 0.32, 0.75) * exp(-d * 16.0) + 0.10 * cloud);
	}
	vec2 q = vec2(p.x + p.y * 0.18, p.y) * vec2(46.0, 3.0); // rain
	float drop = hash(vec2(floor(q.x), 1.0));
	float fall = fract(q.y - time * (1.6 + drop) + drop * 9.0);
	c += vec3(0.30, 0.38, 0.52) * step(0.45, drop) * smoothstep(0.75, 1.0, fall) * smoothstep(0.35, 0.1, abs(fract(q.x) - 0.5)) * 0.5;
	COLOR = vec4(c, 1.0);
}
