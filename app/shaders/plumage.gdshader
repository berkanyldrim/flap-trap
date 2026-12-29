shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
// The painted look of the chickens: a warm shadow, a wide soft edge to the
// light and a rim, all chosen as colours instead of computed from the lamps.
// Vertex colours hold the baked shade; their alpha is the gloss.
// The Compatibility renderer adds shadowed light after the colours were turned
// into sRGB, so light() works out what is missing from shade to lit there.

global uniform vec4 plumage_shade : source_color;
global uniform vec4 plumage_lit : source_color;
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D paint : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // half is neutral
uniform float depth = 0.0; // of the paint
uniform vec3 spot : source_color = vec3(0.0); // of a spotted coat
uniform float spotted = 0.0;
uniform float shine = 0.0; // glows by itself, for golden feathers

varying vec3 base;
varying vec3 at;
varying float gloss;

vec3 to_srgb(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL; // a feather is lit like the body it lies on
	}
	vec3 q = at * 21.0 + 1.3 * sin(at.yzx * 13.0); // uneven, so that no two spots are alike
	vec3 coat = mix(tint, spot, spotted * smoothstep(0.30, 0.36, sin(q.x) * sin(q.y) * sin(q.z)));
	base = coat * pow(COLOR.rgb, vec3(2.2)) * (1.0 + depth * (texture(paint, UV).rgb * 2.0 - 1.0)) * 0.95 + 0.035; // no colour is quite pure
	base = mix(vec3(dot(base, vec3(0.3, 0.59, 0.11))), base, 0.96);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float sky = dot(NORMAL, up) * 0.5 + 0.5;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	gloss = COLOR.a;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = base * plumage_shade.rgb * mix(0.72, 1.16, sky) + (base * 0.6 + 0.12) * plumage_lit.rgb * edge * sky * 0.45 + base * shine;
}

void light() {
	float ramp = smoothstep(-0.35, 0.6, dot(NORMAL, LIGHT));
	vec3 warm = mix(vec3(1.0, 0.86, 0.74), vec3(1.0), smoothstep(0.0, 0.6, ramp)); // the edge of the light
	vec3 gap = max(to_srgb(base * plumage_lit.rgb * 1.25) - to_srgb(base * plumage_shade.rgb), 0.0);
	float glint = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 48.0);
	vec3 add = gap * ramp * warm + gloss * smoothstep(0.25, 0.7, glint) * 0.45;
	DIFFUSE_LIGHT += pow(add * ATTENUATION, vec3(2.2));
}
