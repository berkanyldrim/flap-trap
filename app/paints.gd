class_name Paints
## The few kinds of paint that everything 3D is made of. Godot builds a shader
## for every combination of a material's features, and an old phone needs a
## second or two for each: so a material takes the features of its whole kind.
## Those it does not use are left at nothing, and it looks the same.

const KINDS := [ ## features of a StandardMaterial3D, or a shader
	{}, {"cull_mode": 2}, {"normal_enabled": true}, {"normal_enabled": true, "uv1_triplanar": true}, {"shading_mode": 0},
	{"cull_mode": 2, "vertex_color_use_as_albedo": true, "emission_enabled": true, "normal_enabled": true, "rim_enabled": true, "backlight_enabled": true}, # golden wings
	"res://shaders/plumage.gdshader", "res://shaders/outline.gdshader", "res://shaders/eye.gdshader",
	# from here on nothing casts a shadow
	{"transparency": 1}, # egg white
	{"transparency": 1, "blend_mode": 1, "cull_mode": 2, "shading_mode": 0, "disable_fog": true, "vertex_color_use_as_albedo": true}, # lights of the stage
	"res://shaders/grass.gdshader", "res://shaders/shafts.gdshader", "res://shaders/wave.gdshader", "res://shaders/mark.gdshader",
	"res://addons/nojoule-energy-shield/shield_web_front.gdshader",
]
const LATE := [5, 9, 10, 13, 14, 15] ## of these, what only a match shows
const PATCHES := 5 ## so many kinds are also painted on MultiMeshes and particles
const CASTERS := 9
const FEATURES := ["shading_mode", "transparency", "blend_mode", "cull_mode", "no_depth_test", "vertex_color_use_as_albedo", "vertex_color_is_srgb",
	"normal_enabled", "backlight_enabled", "rim_enabled", "emission_enabled", "uv1_triplanar", "disable_fog", "billboard_mode"]
static var _made := {} ## kept, so that what is ready stays ready


static func settle(m: BaseMaterial3D) -> void:
	if m.transparency or m.emission_enabled: # one of a kind
		return
	if m.uv1_triplanar:
		m.backlight_enabled = true
		return
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	m.backlight_enabled = true
	if not m.rim_enabled:
		m.rim_enabled = true
		m.rim = 0


static func kind(m: Material) -> String:
	return m.shader.resource_path if m is ShaderMaterial else str(FEATURES.map(func(f: String) -> int: return int(m.get(f))))


## A material of a kind. Godot builds its shader when it is first drawn.
static func one(i: int) -> Material:
	if _made.has(i):
		return _made[i]
	var m: Material
	if KINDS[i] is String:
		m = ShaderMaterial.new()
		m.shader = load(KINDS[i])
	else:
		m = StandardMaterial3D.new()
		for f: String in KINDS[i]:
			m.set(f, KINDS[i][f])
		settle(m)
	_made[i] = m
	return m


## How many kinds to prepare in the next frame: more while the phone is quick, as
## it is once it has kept the results, and one again when a frame took long.
static func pace(many: int, since: int) -> int:
	return many * 2 if Time.get_ticks_msec() - since < 50 else 1


## A scrap with a kind of paint, to be drawn once before it is needed.
static func scrap(i: int) -> Node3D:
	var quad := QuadMesh.new()
	quad.material = one(i)
	var all := Node3D.new()
	var plain := MeshInstance3D.new()
	plain.mesh = quad
	all.add_child(plain)
	if i < PATCHES:
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = MultiMesh.new()
		patch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		patch.multimesh.use_colors = true
		patch.multimesh.mesh = quad
		patch.multimesh.instance_count = 1
		patch.multimesh.set_instance_transform(0, Transform3D())
		all.add_child(patch)
	for n: GeometryInstance3D in all.get_children():
		if i >= CASTERS:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return all
