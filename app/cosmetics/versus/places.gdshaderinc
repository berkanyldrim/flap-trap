// What the backgrounds of cities and countries share. x runs from -ratio / 2 to
// ratio / 2, y from 0 at the top to 1. The player's picture covers the middle, so
// the landmarks stand at the sides. A shape is a distance: below 0 is inside.
uniform float ratio = 1.0; // width / height
uniform float time;
uniform float rival;

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

float box(vec2 p, float x, float y, float w, float h) { // centre and half sizes
	return max(abs(p.x - x) - w, abs(p.y - y) - h);
}

float disc(vec2 p, float x, float y, float r) {
	return length(p - vec2(x, y)) - r;
}

// Stands on the line y + h, with its tip at (x, y).
float cone(vec2 p, float x, float y, float w, float h) {
	float down = p.y - y;
	return max((abs(p.x - x) - w * down / h) * h / length(vec2(w, h)), down - h);
}

float ink(float d) {
	return smoothstep(0.003, 0.0, d);
}

float hill(vec2 p, float y, float high, float seed) {
	return y - high * (0.5 + 0.5 * sin(p.x * 3.1 + seed)) - high * 0.3 * sin(p.x * 7.3 + seed * 2.0) - p.y;
}

float stars(vec2 p) {
	vec2 cell = floor(p * 24.0);
	float bright = step(0.88, hash(cell)) * (0.55 + 0.45 * sin(time * 1.5 + 40.0 * hash(cell + 5.0)));
	return bright * smoothstep(0.10, 0.02, length(fract(p * 24.0) - 0.5));
}

// Glints of light on water, stronger under `x`.
float glints(vec2 p, float x) {
	float row = floor(p.y * 70.0);
	float wave = sin(p.x * 34.0 + row * 2.4 + time * (0.6 + hash(vec2(row, 3.0)))) * sin(p.x * 13.0 - row + time * 0.4);
	return smoothstep(0.45, 0.8, wave) * exp(-abs(p.x - x) * 4.0);
}

// A house front full of windows, some of them lit.
float windows(vec2 p, float many) {
	vec2 cell = floor(p * many), f = abs(fract(p * many) - 0.5);
	return step(0.45, hash(cell)) * step(f.x, 0.22) * step(f.y, 0.28);
}
