shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// A thin dark line around a closed shape, in a deep tone of its own colour.
// It is about as wide on the board as in the menu.

global uniform vec4 plumage_lit : source_color;
uniform vec3 tint : source_color = vec3(1.0);
uniform float width = 0.0013;

void vertex() {
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 way = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	seen.xyz += way * width * min(-seen.z, 12.0);
	POSITION = PROJECTION_MATRIX * seen;
}

void fragment() {
	ALBEDO = mix(vec3(0.2, 0.075, 0.03), tint * pow(COLOR.rgb, vec3(2.2)) * vec3(0.32, 0.2, 0.16), 0.55) * plumage_lit.rgb;
}
