shader_type canvas_item;

uniform float ratio = 1.0; // width / height
uniform float time;
uniform float rival; // 1 on the rival's half: free backgrounds then change colour

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(ratio, 1.0);
	float r = length(p), a = atan(p.y, p.x);
	float swirl = sin(a * 7.0 + r * 9.0 - time * 0.35); // a lollipop
	vec3 c = mix(vec3(0.93, 0.42, 0.62), vec3(0.97, 0.72, 0.78), smoothstep(-0.12, 0.12, swirl));
	c *= 1.0 - 0.25 * smoothstep(0.2, 0.9, r);
	for (int i = 0; i < 2; i++) { // sweets fall in two layers
		float n = float(i);
		float size = 5.0 - 1.5 * n;
		vec2 q = p * size + vec2(n * 3.7, -time * (0.22 + 0.12 * n));
		vec2 cell = floor(q);
		float h = hash(cell + n * 17.0);
		vec2 f = fract(q) - 0.5 - 0.18 * vec2(hash(cell + 3.0) - 0.5, hash(cell + 8.0) - 0.5);
		float t = h * 40.0 + time * (h - 0.5);
		f = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * f;
		if (h > 0.45) {
			vec3 hue = 0.55 + 0.38 * cos(6.28 * (h * 7.0 + vec3(0.0, 0.33, 0.67)));
			float ball = length(f) - 0.17;
			float wrap = max(abs(f.y) - 0.35 * (abs(f.x) - 0.1), max(0.15 - abs(f.x), abs(f.x) - 0.33)); // twisted paper on both sides
			c = mix(c, mix(hue, vec3(1.0), 0.45), smoothstep(0.02, 0.0, wrap));
			c = mix(c, mix(hue, vec3(1.0), 0.55 * step(0.0, sin(f.x * 38.0 + f.y * 20.0))), smoothstep(0.02, 0.0, ball));
			c += 0.4 * smoothstep(0.06, 0.0, length(f - vec2(-0.05, -0.07)));
		}
	}
	COLOR = vec4(c * 0.94, 1.0);
}
