shader_type spatial;
render_mode unshaded, shadows_disabled;
// A whole eye painted on a unit ball that looks along +Z: white, iris, pupil and
// two lights. `side` is -1 or 1, so that both eyes turn a little to the beak.

global uniform vec4 plumage_lit : source_color;
uniform float side = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xy;
}

float disc(vec2 p, float r) {
	float d = length(p) - r;
	float w = fwidth(d);
	return 1.0 - smoothstep(-w, w, d);
}

void fragment() {
	vec2 c = at - vec2(-0.16 * side, -0.04);
	vec3 col = mix(vec3(0.62, 0.6, 0.62), vec3(0.9, 0.89, 0.86), smoothstep(0.75, 0.0, at.y)); // the lid's shade
	vec3 iris = mix(vec3(0.55, 0.26, 0.07), vec3(0.12, 0.045, 0.015), smoothstep(-0.45, 0.4, c.y));
	col = mix(col, vec3(0.03, 0.01, 0.004), disc(c, 0.55));
	col = mix(col, iris, disc(c, 0.49));
	col = mix(col, vec3(0.008, 0.004, 0.003), disc(c, 0.3));
	col = mix(col, vec3(1.0), disc(c - vec2(0.18, 0.23), 0.16));
	col = mix(col, vec3(0.8, 0.7, 0.6), disc(c - vec2(-0.2, -0.28), 0.075));
	col = mix(vec3(0.09, 0.025, 0.008), col, disc(at, 0.95));
	ALBEDO = col * plumage_lit.rgb;
}
