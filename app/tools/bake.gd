extends SceneTree
## The source of every model in the game: builds them from code and saves them.
## godot --path app -s tools/bake.gd
## Not with --headless: without a renderer the MultiMeshes are saved empty.
## With `-- chicken` at the end only the chicken and its clothes are built.

const HALF := 3.45 ## half the board's width
const FPS := 30.0
const UPSIDE_DOWN := 3 * PI ## a turn and a half, so that fall ends where wet begins
const SPECK := .22 ## a part smaller than this throws no shadow of its own: nobody would see it
const HIP := -.15 ## height of the classic chicken's legs in its body

var ball: Mesh
var tex := {} ## the textures, by name


func _init() -> void:
	seed(7)
	for d in ["cosmetics/chicken", "cosmetics/face", "cosmetics/hat", "cosmetics/neck", "cosmetics/splash", "models"]:
		DirAccess.make_dir_recursive_absolute("res://" + d)
	bake_textures()
	ball = sphere(1, 24, 12)
	if "faces" in OS.get_cmdline_user_args():
		bake_faces()
		quit()
		return
	bake_chicken()
	bake_hats()
	for s in [["scarf_blue", "4a97f0"], ["scarf_red", "f2524a"]]:
		bake_scarf(s[0], s[1])
	bake_cloths()
	for s in [["dots", "f2f0ea"], ["plaid", "b3202a"], ["stars", "ffc83a"],
			["flag_tr", "e30a17"], ["flag_az", "00a3d9"], ["flag_de", "ffce00"], ["flag_fr", "1c3f9e"], ["flag_it", "0a9a4c"],
			["flag_es", "c8102e"], ["flag_gb", "c8102e"], ["flag_br", "0a9a4c"], ["flag_ar", "75b5e6"], ["flag_jp", "d0183c"],
			["flag_us", "b9223a"], ["flag_nl", "ae1c28"], ["flag_be", "ffd43a"], ["flag_ch", "da291c"], ["flag_se", "ffcd00"], ["flag_ca", "d52b1e"],
			["flag_ma", "c1272d"], ["flag_pk", "0a5c2e"], ["camo", "4d5a30"], ["leopard", "7a4316"], ["hearts", "ff4f7d"], ["nazar", "1f49c8"], ["zigzag", "ff8a2a"]]:
		bake_scarf(s[0], s[1], "cloth_" + s[0])
	bake_bowtie()
	bake_bell()
	bake_medal()
	bake_faces()
	bake_shop_hats()
	for kind in ["rooster", "silkie", "chick", "turkey", "punk"]:
		bake_chicken(kind)
	if "chicken" in OS.get_cmdline_user_args():
		quit()
		return
	bake_dust()
	bake_stars()
	bake_board()
	bake_egg()
	bake_splat()
	bake_items()
	bake_garden()
	bake_shafts()
	bake_frog()
	bake_bull()
	bake_mole()
	bake_crow()
	bake_stage()
	quit()


# ---- textures: small, seamless, made from noise ----

const PIXELS := 256


func bake_textures() -> void:
	var rough := noise(FastNoiseLite.TYPE_SIMPLEX, .02, 4)
	var fine := noise(FastNoiseLite.TYPE_SIMPLEX, .06, 3)
	keep("rock_n", bumps(rough, 7))
	keep("grain", draw(func(x: int, y: int) -> float: return .76 + .24 * fine.get_pixel(x, y).r))
	# Rows of rounded feathers, each row shifted by half a feather.
	keep("feathers_n", bumps(draw(func(x: int, y: int) -> float: return scales(x, y, 8, 8) * .8 + .2 * fine.get_pixel(x, y).r), 5))
	# One feather: a shaft down the middle, barbs that run off it.
	keep("barbs_n", bumps(draw(func(x: int, y: int) -> float:
		var u := absf(x - 128) / 128.0
		return .5 + .22 * sin((y / 256.0 + u * .35) * TAU * 14) * smoothstep(.03, .2, u) + .28 * (1 - smoothstep(.0, .09, u))), 3))
	paint_textures(fine)
	for file in DirAccess.get_files_at("res://textures"):
		if file.ends_with(".jpg"):
			tex[file.get_basename()] = load("res://textures/" + file)


## What is painted on the chickens; half grey changes nothing.
func paint_textures(fine: Image) -> void:
	# Brush strokes that run down.
	var strokes := func(x: int, y: int) -> float:
		return .5 + .3 * (fine.get_pixel(x * 2 % PIXELS, y / 6).r - .5) + .5 * (fine.get_pixel(x * 5 % PIXELS, 60 + y / 3).r - .5)
	keep("strokes", draw(strokes))
	# The same with the edges of single feathers here and there, on the lower half.
	var marks := []
	for row in 7:
		for i in 8:
			if randf() < .62:
				marks.append(Vector3(16 + i * 32 + 16 * (row % 2) + randf_range(-5, 5), 118 + row * 15 + randf_range(-3, 3), randf_range(8, 12)))
	keep("marks", draw(func(x: int, y: int) -> float:
		var v: float = strokes.call(x, y)
		for m: Vector3 in marks:
			var u := absf(fposmod(x - m.x + 128, 256) - 128) / m.z
			if u < 1:
				var off := y - m.y - 9 * sqrt(1 - u * u) # below 0 is on the feather
				v += (.2 * exp(off * .35) if off < 0 else -.55 * exp(-off * .55)) * (1 - u * u * u)
		return clampf(v, 0, 1)))
	# A feather of a wing: a dark edge, a shaft, slanted barbs, darker at the root.
	keep("feather", draw(func(x: int, y: int) -> float:
		var u := absf(x - 127.5) / 127.5
		var v := y / 255.0
		var barb: float = fine.get_pixel(int(v * 40 + u * 90) % PIXELS, int(u * 20)).r - .5
		var tone := lerpf(.36, .56, smoothstep(0, .5, v)) + .18 * barb * smoothstep(.02, .2, u) + .08 * smoothstep(.6, 1, v)
		tone -= .2 * (1 - smoothstep(.02, .07, u)) * (1 - smoothstep(.75, .92, v))
		return lerpf(tone, .06, maxf(smoothstep(.8, .92, u), smoothstep(.94, .975, v)))))
	# A lock of down: melts into the body at the root, a soft edge at the tip.
	keep("lock", draw(func(x: int, y: int) -> float:
		var u := absf(x - 127.5) / 127.5
		var v := y / 255.0
		return clampf(.5 + .5 * (fine.get_pixel(x, y / 6).r - .5) + .1 * smoothstep(.3, .8, v) - .3 * smoothstep(.35, .8, v) * smoothstep(.72, 1, u) - .3 * smoothstep(.93, 1, v), 0, 1)))


func noise(type: FastNoiseLite.NoiseType, frequency: float, octaves: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = frequency
	n.fractal_octaves = octaves
	return n.get_seamless_image(PIXELS, PIXELS)


func draw(height: Callable) -> Image:
	var image := Image.create_empty(PIXELS, PIXELS, false, Image.FORMAT_L8)
	for y in PIXELS:
		for x in PIXELS:
			var v: float = height.call(x, y)
			image.set_pixel(x, y, Color(v, v, v))
	return image


## Height of overlapping round scales, highest at the free end of each.
func scales(x: int, y: int, across: int, down: int) -> float:
	var v := float(y) * down / PIXELS
	var row := floori(v)
	v -= row
	var u := fposmod(float(x) * across / PIXELS + .5 * posmod(row, 2), 1) * 2 - 1
	# The round end of the row above lies over the start of this one.
	return (1 + v) / 2 if v < sqrt(1 - u * u) else v / 2


func bumps(height: Image, strength: float) -> Image:
	var image: Image = height.duplicate()
	image.convert(Image.FORMAT_RGBA8)
	image.bump_map_to_normal_map(strength)
	image.convert(Image.FORMAT_RGB8)
	return image


func keep(called: String, image: Image) -> void:
	image.generate_mipmaps(called.ends_with("_n"))
	var t := ImageTexture.create_from_image(image)
	store(t, "models/%s.res" % called)
	t.take_over_path("res://models/%s.res" % called)
	tex[called] = t


## Gives a material a surface: how often the texture repeats, how deep the bumps are.
func textured(m: StandardMaterial3D, repeat: Vector2, bump: String, depth: float, color := "") -> StandardMaterial3D:
	m.uv1_scale = Vector3(repeat.x, repeat.y, 1)
	m.normal_enabled = true
	m.normal_texture = tex[bump]
	m.normal_scale = depth
	if color:
		m.albedo_texture = tex[color]
	return m


## Light that shines through thin or soft things. The real thing, subsurface
## scattering, is not in the Compatibility renderer.
func soft(m: StandardMaterial3D, through: String, rim := .0) -> StandardMaterial3D:
	m.backlight_enabled = true
	m.backlight = Color(through)
	if rim:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = .7
	return m


# ---- helpers ----

func save_scene(root: Node3D, path: String) -> void:
	lighten(root)
	for n in root.find_children("*", "", true, false):
		n.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	store(scene, path + ".scn")
	root.free()


## Makes a model cheap for old phones without changing how it looks: still parts
## of one material become one draw, and every mesh gets coarser versions of itself,
## which Godot takes when the difference is under a pixel.
func lighten(root: Node3D) -> void:
	for n in root.find_children("*", "Node3D", true, false):
		n.scene_file_path = "" # a model inside this one, such as the crown, becomes a part of it
	for parent: Node in ([root] + root.find_children("*", "Node3D", true, false)).filter(func(n: Node) -> bool: return n.get_child_count() > 0):
		var alike := {}
		for m in parent.get_children():
			# One with a name moves or is looked up. Triplanar paint turns and stretches with its mesh.
			if not m is MeshInstance3D or not m.name.begins_with("@") or m.get_child_count() or m.basis.determinant() < 0:
				continue
			var look: Material = m.mesh.surface_get_material(0)
			if look is BaseMaterial3D and (look.uv1_triplanar and not m.basis.is_equal_approx(Basis()) or look.transparency):
				continue
			var a: Array = m.mesh.surface_get_arrays(0)
			var key := [look, m.cast_shadow, a[Mesh.ARRAY_COLOR] != null, a[Mesh.ARRAY_TANGENT] != null]
			alike.get_or_add(key, []).append(m)
		for same: Array in alike.values():
			if same.size() < 2:
				continue
			var st := SurfaceTool.new()
			for m: MeshInstance3D in same:
				st.append_from(settled(m), 0, Transform3D.IDENTITY)
			var whole := MeshInstance3D.new()
			whole.mesh = st.commit()
			whole.mesh.surface_set_material(0, same[0].mesh.surface_get_material(0))
			whole.cast_shadow = same[0].cast_shadow
			for m: MeshInstance3D in same:
				m.free()
			parent.add_child(whole)
	var done := {} # patches share a mesh
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var it: Object = n if n is MeshInstance3D else n.multimesh if n is MultiMeshInstance3D else null
		if it:
			if not done.has(it.mesh):
				done[it.mesh] = with_lods(it.mesh)
			it.mesh = done[it.mesh]
		if n is MeshInstance3D and span(n, root) < SPECK:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The longest side of a part, in the model.
func span(m: MeshInstance3D, root: Node) -> float:
	var size := m.mesh.get_aabb()
	var n: Node = m
	while n is Node3D and n != root:
		size = n.transform * size
		n = n.get_parent()
	return size.get_longest_axis_size()


## The mesh of a part, moved to where the part is. SurfaceTool alone would leave
## wrong normals on a stretched one.
func settled(m: MeshInstance3D) -> ArrayMesh:
	var a := m.mesh.surface_get_arrays(0)
	var stand := m.basis.inverse().transposed()
	for i in a[Mesh.ARRAY_VERTEX].size():
		a[Mesh.ARRAY_VERTEX][i] = m.transform * a[Mesh.ARRAY_VERTEX][i]
		a[Mesh.ARRAY_NORMAL][i] = (stand * a[Mesh.ARRAY_NORMAL][i]).normalized()
	if a[Mesh.ARRAY_TANGENT] != null:
		for i in range(0, a[Mesh.ARRAY_TANGENT].size(), 4):
			var t: Vector3 = (m.basis * Vector3(a[Mesh.ARRAY_TANGENT][i], a[Mesh.ARRAY_TANGENT][i + 1], a[Mesh.ARRAY_TANGENT][i + 2])).normalized()
			for k in 3:
				a[Mesh.ARRAY_TANGENT][i + k] = t[k]
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


func with_lods(mesh: Mesh) -> ArrayMesh:
	if mesh.surface_get_material(0) is BaseMaterial3D:
		Paints.settle(mesh.surface_get_material(0))
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.index()
	st.optimize_indices_for_cache()
	var it := ImporterMesh.new()
	it.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mesh.surface_get_material(0))
	it.generate_lods(60, 25, [])
	return it.get_mesh()


func store(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, "res://" + path, ResourceSaver.FLAG_COMPRESS)
	assert(err == OK, path)
	print(path)


func group(parent: Node3D, called: String, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = called
	n.position = at
	if parent:
		parent.add_child(n)
	return n


func add(parent: Node3D, mesh: Mesh, mat: Material, at := Vector3.ZERO, size := Vector3.ONE, turn := Vector3.ZERO, called := "") -> MeshInstance3D:
	mesh = mesh.duplicate()
	mesh.surface_set_material(0, mat)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.rotation_order = EULER_ORDER_XYZ
	m.position = at
	m.rotation = turn
	m.scale = size
	if called:
		m.name = called
	parent.add_child(m)
	return m


func mat(color: String, rough := .6, called := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = rough
	m.resource_name = called
	return m


func flat(color: String) -> StandardMaterial3D:
	var m := mat(color)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func tinted(rough: float) -> StandardMaterial3D:
	var m := mat("ffffff", rough)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


func sphere(r: float, seg := 24, rings := 12) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = seg
	m.rings = rings
	return m


func torus(r: float, tube: float, rings := 40, sides := 12) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = r - tube
	m.outer_radius = r + tube
	m.rings = rings
	m.ring_segments = sides
	return m


func cylinder(top: float, bottom: float, height: float, seg := 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = seg
	return m


func box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


func place(at: Vector3, turn := Vector3.ZERO, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(turn, EULER_ORDER_XYZ) * Basis.from_scale(size), at)


## One mesh from many copies, so they cost one draw call.
func merge(mesh: Mesh, spots: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for s: Transform3D in spots:
		st.append_from(mesh, 0, s)
	return st.commit()


func scatter(parent: Node3D, called: String, mesh: Mesh, mat_: Material, spots: Array, colors: Array, shadows := true) -> void:
	mesh = mesh.duplicate()
	mesh.surface_set_material(0, mat_)
	patches(parent, called, mesh, spots, colors, shadows)


## Many copies of a mesh, in patches of the lawn: a patch out of sight is not
## drawn, and a far one takes a coarser mesh. `ids` tells look.gd which colour
## each copy gets.
func patches(parent: Node3D, called: String, mesh: Mesh, spots: Array, colors: Array, shadows: bool) -> void:
	const ACROSS := 7.0
	var cells := {}
	for i in spots.size():
		cells.get_or_add(Vector2i((spots[i].origin / ACROSS).round().x, (spots[i].origin / ACROSS).round().z), []).append(i)
	var all := group(parent, called)
	for ids: Array in cells.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for i in ids.size():
			mm.set_instance_transform(i, spots[ids[i]])
			mm.set_instance_color(i, Color(colors[ids[i] % colors.size()]))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.set_meta("ids", PackedInt32Array(ids))
		if not shadows:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		all.add_child(node)


## Turns a profile (radius, height) from the bottom outside up round the Y axis.
func lathe(points: Array, seg := 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in points:
		for s in seg + 1:
			var a := TAU * s / seg
			st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	grid(st, points.size() - 1, seg)
	st.generate_normals()
	return st.commit()


func grid(st: SurfaceTool, rows: int, cols: int) -> void:
	for r in rows:
		for s in cols:
			var q := r * (cols + 1) + s
			for i in [q, q + cols + 1, q + 1, q + 1, q + cols + 1, q + cols + 2]:
				st.add_index(i)


# ---- soft shapes: a surface from a distance function ----

func smin(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0) / k
	return minf(a, b) - h * h * k / 4


func ell(p: Vector3, c: Vector3, r: Vector3) -> float:
	return (((p - c) / r).length() - 1) * minf(r.x, minf(r.y, r.z))


## A capsule with two different ends.
func cone(p: Vector3, a: Vector3, b: Vector3, r1: float, r2: float) -> float:
	var d := b - a
	var h := clampf((p - a).dot(d) / d.length_squared(), 0, 1)
	return (p - a - d * h).length() - lerpf(r1, r2, h)


## The way out of a soft shape at a point of its surface.
func outside(f: Callable, p: Vector3) -> Vector3:
	var e := .003
	return Vector3(
		f.call(p + Vector3(e, 0, 0)) - f.call(p - Vector3(e, 0, 0)),
		f.call(p + Vector3(0, e, 0)) - f.call(p - Vector3(0, e, 0)),
		f.call(p + Vector3(0, 0, e)) - f.call(p - Vector3(0, 0, e))).normalized()


## How open a point is, from 0 in a corner to 1: baked ambient occlusion.
func openness(f: Callable, p: Vector3, n: Vector3) -> float:
	var shut := 0.0
	for i in [1, 2, 3, 4]:
		shut += (i * .05 - f.call(p + n * i * .05)) * 5.0 / pow(2, i)
	return clampf(1 - shut, 0, 1)


## Shoots rays out of the origin, so the shape must be star-shaped around it.
## `paint` gives the colour at a point: (point, outside) -> Color.
func blob(f: Callable, seg := 48, paint := Callable()) -> ArrayMesh:
	var rings := int(seg * .7)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings + 1:
		for s in seg + 1:
			var a := PI * r / rings
			var b := TAU * s / seg
			var dir := Vector3(cos(b) * sin(a), cos(a), sin(b) * sin(a))
			var lo := 0.0
			var hi := 1.4
			for i in 22:
				var m := (lo + hi) / 2
				if f.call(dir * m) < 0:
					lo = m
				else:
					hi = m
			var p := dir * lo
			var n := outside(f, p)
			st.set_normal(n)
			if paint:
				st.set_color(paint.call(p, n))
			st.set_uv(Vector2(float(s) / seg, float(r) / rings))
			st.add_vertex(p)
	grid(st, rings, seg)
	st.generate_tangents()
	return st.commit()


# ---- the chickens ----

## A single feather that grows along +Z from the origin, with its back up (+Y).
## `curl` bends the tip down (or up, below 0). Dark at the root.
func plume(long: float, wide: float, curl: float) -> Array:
	var points := []
	for t: float in [0, .45, .78, .94, 1]: # closer together where it turns round
		var half := wide * lerpf(.45, 1.0, smoothstep(0, .6, t)) * sqrt(1 - pow(clampf((t - .55) / .45, 0, 1), 2)) * .5
		points.append([Vector3(0, .16 * wide * (1 - t) - curl * long * t * t, long * t), half, t])
	return points


## Lays feathers in one mesh. Each spot is [root, way it grows, outside, long, wide, curl, shade].
## The normals lean on the surface below, so the coat is lit as one soft thing.
func coat(spots: Array, crisp := .35) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for s in spots:
		var out: Vector3 = s[2]
		var way: Vector3 = (s[1] - out * s[1].dot(out)).normalized()
		var side := out.cross(way)
		# Its root is under the feathers before it, its tip stands off a little.
		var base := Basis(side, out, way) * Basis(Vector3.RIGHT, -.13)
		var rows := plume(s[3], s[4], s[5])
		for r in rows:
			for k: int in [-1, 0, 1]:
				var p: Vector3 = r[0] + Vector3(k * r[1], -absf(k) * r[1] * .35, 0)
				st.set_color(Color.WHITE * (s[6] * lerpf(.62, 1.0, smoothstep(0, .75, r[2]))))
				st.set_uv(Vector2(k * .5 + .5, r[2]))
				st.set_normal((out + side * k * crisp + way * crisp * r[2]).normalized())
				st.set_tangent(Plane(side, 1))
				st.add_vertex(s[0] + base * p)
		for r in rows.size() - 1:
			for k in 2:
				var q := n + r * 3 + k
				for i in [q, q + 1, q + 3, q + 1, q + 4, q + 3]:
					st.add_index(i)
		n += rows.size() * 3
	return st.commit()


## Covers a soft shape with feathers. `flow` tells which way they grow at a point,
## `size` how big they are there: zero leaves the place bare.
func cover(f: Callable, count: int, flow: Callable, size: Callable, curl := .12) -> Array:
	var spots := []
	for i in count:
		var y := 1 - 2 * (i + .5) / count
		var dir := Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y))
		var lo := 0.0
		var hi := 1.4
		for n in 18:
			var m := (lo + hi) / 2
			if f.call(dir * m) < 0:
				lo = m
			else:
				hi = m
		var p := dir * lo
		var big: float = size.call(p)
		if big <= 0:
			continue
		var out := outside(f, p)
		var way: Vector3 = flow.call(p) + Vector3(randf() - .5, randf() - .5, randf() - .5) * .3
		big *= randf_range(.88, 1.12)
		spots.append([p - out * .012, way, out, big, big * .85, curl, randf_range(.93, 1.02)])
	return spots


## Lays down and wing feathers in one mesh. Each spot is [root, way it grows,
## outside, long, wide, curl, colour]. `point` makes the tips sharp, as locks of down.
func feathers(spots: Array, crisp := .3, point := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ts := [0, .3, .55, .78, 1] if point else [0, .25, .5, .7, .84, .94, 1]
	var ks := [-1, 0, 1] if point else [-1, -.5, 0, .5, 1]
	var n := 0
	for s in spots:
		var out: Vector3 = s[2]
		var way: Vector3 = (s[1] - out * s[1].dot(out)).normalized()
		var side := out.cross(way)
		var base := Basis(side, out, way) * Basis(Vector3.RIGHT, -.1)
		for t: float in ts:
			var half: float = s[4] * .5 * lerpf(.5, 1.0, smoothstep(0, .5, t))
			half *= pow(1 - clampf((t - .3) / .7, 0, 1), .8) if point else sqrt(maxf(.0, 1 - pow(clampf((t - .62) / .38, 0, 1), 2)))
			for k: float in ks:
				st.set_color(s[6])
				st.set_uv(Vector2(k * .5 + .5, t))
				st.set_normal((out + side * k * crisp + way * crisp * t).normalized())
				st.add_vertex(s[0] + base * Vector3(k * half, .12 * s[4] * (1 - t) - s[5] * s[3] * t * t - k * k * half * .4, s[3] * t))
		for r in ts.size() - 1:
			for k in ks.size() - 1:
				var q := n + r * ks.size() + k
				for i in [q, q + 1, q + ks.size(), q + 1, q + ks.size() + 1, q + ks.size()]:
					st.add_index(i)
		n += ts.size() * ks.size()
	return st.commit()


## The painted look of the chickens (shaders/plumage.gdshader). `line` draws a
## dark outline, for closed shapes only.
func painted(called := "", paint := "", depth := .0, line := false, shine := .0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = called
	m.shader = load("res://shaders/plumage.gdshader")
	if paint:
		m.set_shader_parameter("paint", tex[paint])
		m.set_shader_parameter("depth", depth)
	if shine:
		m.set_shader_parameter("shine", shine)
	if line:
		m.next_pass = ShaderMaterial.new()
		m.next_pass.shader = load("res://shaders/outline.gdshader")
	return m


## A mesh in one colour. `gloss` is how much it shines; `low` colours its underside.
func coloured(mesh: Mesh, color: String, gloss := .0, low := "") -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var colors := PackedColorArray()
	for n: Vector3 in a[Mesh.ARRAY_NORMAL]:
		var c := Color(low if low else color).lerp(Color(color), smoothstep(-.8, .5, n.y))
		c.a = gloss
		colors.append(c)
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## One mesh from [mesh, place] pairs that keep their own colours.
func join(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for p in parts:
		st.append_from(p[0], 0, p[1])
	return st.commit()


# Full in front, with a back that rises into the tail.
func body_shape(p: Vector3) -> float:
	return smin(smin(ell(p, Vector3(0, -.02, .01), Vector3(.37, .29, .385)), ell(p, Vector3(0, .1, .1), Vector3(.29, .27, .25)), .18),
		cone(p, Vector3(0, .04, -.2), Vector3(0, .24, -.39), .2, .1), .2)


# Wide cheeks under a round forehead.
func head_shape(p: Vector3) -> float:
	return smin(ell(p, Vector3(0, .045, -.01), Vector3(.315, .285, .29)), ell(p, Vector3(0, -.09, .03), Vector3(.35, .205, .285)), .14)


const HEAD := Vector3(0, .5, .13) ## where the head sits on the body


## The colour that the light leaves on the feathers of the body, before any lamp:
## dark and warm in the corners and underneath.
func shade(p: Vector3, n: Vector3) -> Color:
	var open := openness(func(q: Vector3) -> float: return minf(body_shape(q), head_shape(q - HEAD)), p, n)
	var c := Color(.78, .63, .53).lerp(Color.WHITE, smoothstep(.1, .85, open))
	c *= Color(.87, .78, .7).lerp(Color.WHITE, smoothstep(-.32, .0, p.y))
	c.a = 0
	return c


## The breeds share the body, the poses and the sockets, so everything to wear fits
## them all; they differ in feathers, comb, tail and size.
func bake_chicken(kind := "classic") -> void:
	var rooster := kind == "rooster"
	var silkie := kind == "silkie"
	var chick := kind == "chick"
	var turkey := kind == "turkey"
	var punk := kind == "punk"
	var skin := painted("body", "marks", .3, true)
	var face := painted("body", "strokes", .16, true)
	var down := painted("body", "lock", .3)
	var wing_mat := painted("wing", "feather", .55)
	var flight := painted("flight", "feather", .6) # these turn golden with the wings
	var parts := painted("", "strokes", .12, true)
	var head_shade := func(p: Vector3, n: Vector3) -> Color: return shade(p + HEAD, n)

	var root := group(null, kind)
	root.scale = Vector3.ONE * (1.0 if chick else 1.12)
	var body := group(root, "body", Vector3(0, .29, 0))
	add(body, blob(body_shape, 36, shade), skin)
	# Locks of down break the outline: on the flanks, the back and under the tail.
	var locks := []
	for s in cover(body_shape, 260,
		func(p: Vector3) -> Vector3: return Vector3(p.x * .4, -.9 if p.z > 0 else .1, -1 if p.z < .2 else -.3),
		func(p: Vector3) -> float: return 0.0 if p.z > .16 and absf(p.x) < .27 or p.y > .2 and p.z > .0 or p.y < -.26 else .21 if silkie else .11 if chick else .15, -.12 if silkie else .0):
		s[0] -= s[2] * .004
		s[6] = shade(s[0], s[2])
		locks.append(s)
	# Trousers of fluff at the top of the legs.
	for s: int in [-1, 1]:
		for i in 22:
			var a := TAU * i / 11
			var low := .035 * (i / 11)
			var out := Vector3(sin(a), .1, cos(a)).normalized()
			locks.append([Vector3(s * .15 + .085 * sin(a), -.14 - low, .1 + .085 * cos(a)), Vector3(sin(a) * .1, -1, cos(a) * .1), out, .16 if silkie else .13, .1, .3, Color(.93, .84, .75, 0)])
	add(body, feathers(locks, .25, true), down).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# The tail fans out behind; it lags behind the body when the chicken moves.
	var tail := group(body, "tail", Vector3(0, .19, -.36))
	var fan := []
	var layers := [[7, .4, .17, .62, .3, .94], [6, .33, .165, .5, .1, .97], [5, .24, .15, .36, -.1, 1.0]]
	if silkie:
		layers = []
	if chick:
		layers = [[4, .17, .12, .4, .2, .97], [3, .12, .1, .3, .0, 1.0]]
	for layer in layers:
		for i: int in layer[0]:
			var k: float = 2.0 * i / (layer[0] - 1) - 1 # -1 to 1
			var way := Vector3(k * .85, 1.15 - .45 * k * k - layer[4] * .3, -1 + layer[4]).normalized()
			var tone: float = layer[5] * randf_range(.97, 1.0)
			fan.append([Vector3(k * .05, -.02 + layer[4] * .12, .03 + layer[4] * .1), way, Vector3(k * .9, .5, .9).normalized(), layer[1] * (1 - .12 * k * k), layer[2], -.05 + .3 * absf(k), Color(tone, tone * .985, tone * .96, 0)])
	if silkie:
		add(tail, puff(Vector3(0, .06, .0), .17, 170, .13), down).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		add(tail, feathers(fan, .5), wing_mat)
	if turkey: # a wheel of banded feathers stands behind the head
		var wheel := []
		for layer in [[17, .74, .16, "f6e6c4"], [17, .68, .155, "4a2314"], [15, .56, .15, "c4652f"], [13, .43, .14, "6e3218"]]:
			for i: int in layer[0]:
				var a: float = lerpf(-1.5, 1.5, float(i) / (layer[0] - 1))
				var hue := Color(layer[3]).darkened(randf() * .08)
				hue.a = .2
				wheel.append([Vector3(sin(a) * .06, cos(a) * .06, .1 - .05 * layer[1]), Vector3(sin(a), cos(a), -.18), Vector3(0, .18, 1).normalized(), layer[1], layer[2], .02, hue])
		add(tail, feathers(wheel, .4), painted("", "feather", .45))
	if rooster: # long sickles in bottle green arch over the fan and hang down
		var sickles := []
		for i in 11:
			var k := i / 5.0 - 1
			var hue := Color("0f5a4c").lerp(Color("1b3f7a"), absf(k)) if i % 2 else Color("12806a")
			hue.a = .55
			sickles.append([Vector3(k * .06, .05, .02), Vector3(k * .6, 1.6 - .3 * k * k, -.5), Vector3(k * .5, .4, .9).normalized(), .8 - .16 * absf(k), .14, .15, hue])
		add(tail, bend(feathers(sickles, .5), func(p: Vector3) -> Vector3: return p + Vector3.DOWN * 1.9 * p.z * p.z * float(p.z < 0)), painted("", "feather", .5))

	group(body, "socket_neck", Vector3(0, .255, .17))
	var head := group(body, "head", HEAD)
	if chick:
		head.scale = Vector3.ONE * 1.1 # no pose changes it
	add(head, blob(head_shape, 44, head_shade), face)
	# Tufts on the cheeks and the nape; the face stays smooth.
	var tufts := []
	for s in cover(head_shape, 210,
		func(p: Vector3) -> Vector3: return Vector3(p.x * .9, -.9, -.75 if p.z < .1 else -.35),
		func(p: Vector3) -> float: return 0.0 if p.z > .1 and absf(p.x) < .29 or p.y > .24 or p.z > .16 or p.y < -.22 else lerpf(.12, .15, smoothstep(.1, -.2, p.z)) * (1.45 if silkie else .8 if chick else 1.0), -.12 if silkie else -.02):
		s[0] -= s[2] * .004
		s[6] = head_shade.call(s[0], s[2])
		tufts.append(s)
	# A jagged edge all round where the head meets the scarf.
	for i in 40:
		var a := TAU * (i + .3 * (i % 3)) / 40
		var out := Vector3(sin(a), -.25, cos(a) * .86).normalized()
		var long := randf_range(.085, .15)
		tufts.append([Vector3(sin(a) * .305, -.15, .02 + cos(a) * .255), Vector3(sin(a) * .35, -1, cos(a) * .3), out, long, .13, .15, Color(1, .97, .93, 0)])
	add(head, feathers(tufts, .25, true), down).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# The beak: a hooked upper half and a jaw that opens on a red mouth.
	var beak := blob(func(p: Vector3) -> float: return smin(ell(p, Vector3(0, .0, -.01), Vector3(.115, .045, .08)), cone(p, Vector3(0, .024, .03), Vector3(0, -.05, .175), .048, .012), .06), 22)
	var jaw_mesh := blob(func(p: Vector3) -> float: return maxf(smin(ell(p, Vector3(0, .01, .0), Vector3(.1, .045, .1)), cone(p, Vector3(0, .0, .03), Vector3(0, .012, .125), .05, .016), .05), p.y - .018), 18)
	add(head, join([[coloured(beak, "ffa21c", .55, "e07508"), place(Vector3(0, -.045, .285))],
		[coloured(sphere(.009, 8, 4), "8a3c06"), place(Vector3(-.026, -.008, .352))], [coloured(sphere(.009, 8, 4), "8a3c06"), place(Vector3(.026, -.008, .352))]]), parts)
	add(head, coloured(sphere(1, 14, 7), "7a1210"), painted(), Vector3(0, -.095, .285), Vector3(.088, .05, .085)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var jaw := group(head, "jaw", Vector3(0, -.085, .28))
	add(jaw, join([[coloured(jaw_mesh, "f58f14", .3, "cc6408"), place(Vector3(0, -.012, .0))], [coloured(sphere(1, 14, 7), "ff6f6a", .4), place(Vector3(0, .014, .04), Vector3.ZERO, Vector3(.052, .024, .066))]]), parts).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Red and glossy: the comb falls over the forehead, two lobes hang from the beak.
	var red := ["8e3558", .6, "5a1c38"] if silkie else ["f03a35", .8, "bd2028"]
	var wattle := blob(func(p: Vector3) -> float: return smin(ell(p, Vector3(0, -.03, 0), Vector3(.044, .05, .032)), ell(p, Vector3(0, .025, 0), Vector3(.026, .04, .024)), .05), 14)
	if not chick:
		add(head, join([-1, 1].map(func(s: int) -> Array: return [coloured(wattle, red[0], red[1], red[2]), place(Vector3(s * .046, -.225, .285), Vector3(.12, 0, s * .16), Vector3(1.12, 1.5, 1.12) if rooster or turkey else Vector3.ONE * 1.12)])), parts).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var comb := group(head, "comb", Vector3(0, .3, .04))
	if silkie or chick or punk:
		comb.set_meta("soft", true)
	if silkie: # a pompom hangs over the brows
		add(comb, puff(Vector3(0, .05, -.03), .17, 210, .13), down, Vector3.ZERO, Vector3(1.3, .9, 1.25)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif punk: # a mohawk, with a ring in the ear
		var spikes := []
		for i in 9:
			var a := lerpf(-.75, 1.5, i / 8.0) # from the forehead to the nape
			for s: int in [-1, 1]:
				var hue := Color("b8f03c") if i % 2 else Color("6fd62f")
				hue.a = .3
				spikes.append([Vector3(s * .014, .035 - .13 * a * a, -.02 - .19 * sin(a)), Vector3(s * .06, cos(a * .8), -sin(a * .8)), Vector3(s, 0, 0), .3 - .04 * absf(a), .15, -.03, hue])
		add(comb, feathers(spikes, .3, true), painted("", "lock", .5))
		add(head, coloured(torus(.034, .008, 16, 6), "ffe678", .8, "f2b440"), parts, Vector3(-.325, -.04, .03), Vector3.ONE, Vector3(0, 0, PI / 2 - .3))
	elif turkey: # bare and bumpy, with a red snood over the beak
		var bumps := []
		for i in 9:
			bumps.append([coloured(sphere(1, 8, 4), red[0], red[1], red[2]), place(Vector3(cos(i * 2.4) * .03 * sqrt(i), .02, .02 + sin(i * 2.4) * .035 * sqrt(i)), Vector3.ZERO, Vector3.ONE * .036)])
		add(comb, join(bumps), parts)
		add(head, bend(coloured(blob(func(p: Vector3) -> float: return cone(p, Vector3(0, .03, 0), Vector3(0, -.13, 0), .024, .034), 14), red[0], red[1], red[2]), func(p: Vector3) -> Vector3: return p + Vector3(maxf(0, -p.y) * .35, 0, 0)), parts, Vector3(.02, -.02, .4))
	elif chick: # three loose hairs
		var hairs := []
		for i: int in [-1, 0, 1]:
			hairs.append([Vector3(i * .012, .01, -.02), Vector3(i * .45, 1, .15 - .2 * absf(i)), Vector3(0, .1, 1), .17 - .04 * absf(i), .06, .25, Color(1, .97, .93, 0)])
		add(comb, feathers(hairs, .3, true), down)
	else:
		var teeth := [[.11, .1, .054, .045], [.0, .16, .062, -.05], [-.12, .1, .05, .04]]
		if rooster:
			teeth = [[.15, .1, .045, .03], [.07, .16, .05, -.03], [-.02, .19, .054, .03], [-.11, .16, .05, -.03], [-.19, .1, .045, .02]]
		add(comb, coloured(blob(func(p: Vector3) -> float:
			var d := smin(ell(p, Vector3(0, .01, .03), Vector3(.05, .075, .17)), cone(p, Vector3(0, .0, .11), Vector3(0, -.045, .185), .045, .022), .05)
			for c in teeth: # they lean to both sides
				d = smin(d, cone(p, Vector3(0, .0, c[0] * .7), Vector3(c[3], c[1], c[0]), c[2] * .8, c[2]), .03)
			return d, 38), red[0], red[1], red[2]), parts, Vector3.ZERO, Vector3(1, 1.25, 1.15) if rooster else Vector3.ONE * 1.06)
	group(head, "socket_hat", Vector3(0, .24, 0))

	var toe := cylinder(.019, .03, .13, 8)
	var bead := sphere(1, 8, 4)
	for s: int in [-1, 1]:
		var side := "l" if s < 0 else "r"
		# Folded against the body: long flight feathers below, shorter rows over them.
		var wing := group(body, "wing_" + side, Vector3(s * .33, .1, .08))
		var out := Vector3(s, .12, 0).normalized()
		var covert := []
		for row in [[8, .52, .14, -.1, .06, .96], [7, .34, .135, -.05, .12, .98], [6, .22, .12, .0, .17, 1.0], [5, .13, .11, .03, .2, 1.0]]:
			if chick:
				row[1] *= .6
			var plumes := []
			for i: int in row[0]:
				var k: float = float(i) / (row[0] - 1)
				var tone: float = row[5] * randf_range(.97, 1.0)
				plumes.append([Vector3(s * (.012 + row[4] * .32), lerpf(.1, -.13, k) * (1 - absf(row[3])), lerpf(-.02, .08, 1 - absf(k * 2 - 1)) - k * .02),
					Vector3(0, lerpf(.14, -.72, k), -1), (out + Vector3(0, .35 - .8 * k, .1)).normalized(), row[1] * lerpf(1.05, .72, k), row[2], .16, Color(tone, tone * .985, tone * .96, .1)])
			if row[0] == 8:
				add(wing, feathers(plumes, .45), flight)
			else:
				covert += plumes
		add(wing, feathers(covert, .45), wing_mat)
		var arm := sphere(1, 12, 6)
		add(wing, coloured(arm, "fff8f0"), painted("wing", "strokes", .16), Vector3(s * .02, .04, .02), Vector3(.045, .09, .08))
		# Turns at the hip; the leg stays inside the body until a pose pushes it out.
		var foot := group(body, "foot_" + side, Vector3(s * .15, HIP, .1))
		var pieces := [] # toes, knuckles, claws and shin in one mesh: one draw call
		for t in [[-.6, .065, 1.0], [0, .078, 1.15], [.6, .065, 1.0], [PI, .038, .55]]:
			var way := Vector3(sin(t[0]), 0, cos(t[0]))
			pieces.append([coloured(toe, "f59a1e", .15, "b85f0a"), place(way * t[1] + Vector3(0, -.114, 0), Vector3(PI / 2, t[0], 0), Vector3(1, t[2], 1))])
			pieces.append([coloured(bead, "f59a1e", .15, "b85f0a"), place(way * (t[1] + .062 * t[2]) + Vector3(0, -.115, 0), Vector3.ZERO, Vector3.ONE * .026)])
			pieces.append([coloured(cylinder(.003, .015, .05, 6), "e8d3b4", .3, "8a6a4c"), place(way * (t[1] + .092 * t[2]) + Vector3(0, -.12, 0), Vector3(PI / 2 + .25, t[0], 0))])
		pieces.append([coloured(cylinder(.028, .032, .16, 10), "f59a1e", .1, "b85f0a"), place(Vector3(0, -.05, 0))])
		pieces.append([coloured(bead, "f59a1e", .1, "b85f0a"), place(Vector3(0, -.108, 0), Vector3.ZERO, Vector3.ONE * .04)])
		for i in 3: # scales on the shin
			pieces.append([coloured(torus(.027, .007, 8, 4), "ffab35", .1, "b85f0a"), place(Vector3(0, -.095 + i * .03, 0))])
		add(foot, join(pieces), parts)
		# The eye is flat and lies in the face; the lid turns inside the same flat space.
		var eye := group(head, "eye_" + side, Vector3(s * .142, .05, .243))
		eye.rotation = Vector3(-.1, s * .4, 0)
		var flat_ := group(eye, "flat")
		flat_.scale = Vector3(.112, .13, .055)
		var paint := ShaderMaterial.new()
		paint.shader = load("res://shaders/eye.gdshader")
		paint.set_shader_parameter("side", float(s))
		add(flat_, sphere(1, 20, 10), paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lid := group(flat_, "lid")
		var dome := sphere(1.07, 20, 5)
		dome.is_hemisphere = true
		dome.height = 1.07
		add(lid, coloured(dome, "fff4e8"), painted("body", "", 0, true, .1)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var brow := group(head, "brow_" + side, Vector3(s * .14, .2, .268))
		add(brow, coloured(sphere(1, 12, 6), "4a2410"), painted(), Vector3.ZERO, Vector3(.082, .017, .02), Vector3(-.25, s * .42, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	root.add_child(player)
	var lib := AnimationLibrary.new()
	player.add_animation_library("", lib)
	# Each pose is a function of time; loops repeat a whole number of waves.
	# walk, hop and fly start with a .12 s crouch, while the chicken is still on its tile.
	# It breathes, looks about in jerks as birds do, and pecks once in a while.
	lib.add_animation("idle", animate(8, true, func(t: float) -> Dictionary:
		var b := sin(TAU * t / 2)
		var peck := bump(t, 5.0, 6.5)
		var look := 0.0
		var lean := 0.0
		for m in [[.6, 1.9, .5, .14], [2.1, 3.3, -.55, -.16], [3.5, 4.4, .2, .22], [6.9, 7.7, -.3, .1]]:
			var on := smoothstep(m[0], m[0] + .12, t) - smoothstep(m[1], m[1] + .12, t)
			look += m[2] * on
			lean += m[3] * on
		var shake := bump(t, 6.45, 6.85) * sin(t * 60)
		return {"jaw": .55 + .05 * b, "q": .02 * b - .05 * peck, "tilt": Vector3(.38 * peck, .04 * look, .05 * shake), "wing": .03 * b + .3 * absf(shake), "eye": .08 if fmod(t + .6, 2.7) < .12 else 1.0,
			"head": Vector3(-.2 + .55 * peck + .16 * peck * sin(t * 26), look, lean + .12 * shake), "reach": Vector3(0, -.13 * peck, .1 * peck),
			"tail": Vector3(.05 * b - .25 * peck, .25 * shake, 0)}))
	# Four quick steps: the body rolls over the foot that stands, the head stays
	# behind and then darts forward.
	lib.add_animation("walk", animate(.74, false, func(t: float) -> Dictionary:
		var k := maxf(0, (t - .12) / .62)
		var on := smoothstep(0, .15, k) * (1 - smoothstep(.9, 1, k))
		var step := sin(k * TAU * 2)
		var dart := fposmod(k * 4, 1)
		return {"jaw": .45, "q": -.1 * sin(PI * t / .24) if t < .12 else -.1 * (1 - smoothstep(0, .2, k)) + .045 * absf(step) * on, "y": .035 * absf(step) * on,
			"tilt": Vector3(.13 * on, .1 * step * on, -.13 * step * on), "head": Vector3(-.2 - .1 * on, -.1 * step * on, .1 * step * on),
			"reach": Vector3(0, 0, (.075 * smoothstep(.0, .3, dart) - .1 * dart) * on), "wing": .16 * on, "kick": .85 * step * on,
			"tail": Vector3(-.1 * on, -.22 * step * on, 0)}))
	lib.add_animation("hop", animate(.54, false, func(t: float) -> Dictionary:
		var k := maxf(0, (t - .12) / .42)
		return {"jaw": .7, "brow": 1.0, "q": -.24 * sin(PI * t / .24) if t < .12 else lerpf(-.24, .16, minf(1, k * 4)), "tilt": Vector3(-.2 * cos(k * PI) if k else .1 * t / .12, 0, .1 * sin(k * TAU)),
			"wing": 1.1 * sin(k * PI), "kick": .7 * sin(k * TAU * 1.5), "tail": Vector3(.35 * sin(k * TAU), 0, 0)}))
	# Crouches with raised wings, beats them hard on the way up and softer after,
	# then leans back with the feet first to land.
	lib.add_animation("fly", animate(.97, false, func(t: float) -> Dictionary:
		var k := maxf(0, (t - .12) / .85)
		var air := clampf((t - .1) * 10, 0, 1)
		var brake := smoothstep(.68, .95, k)
		var beat := sin(k * TAU * 5)
		return {"jaw": .75, "brow": 1.0, "q": -.28 * sin(PI * t / .24) if t < .12 else lerpf(-.28, .1, minf(1, k * 6)), "y": -.03 * beat * air * (1 - k),
			"tilt": Vector3((lerpf(-.35, .3, smoothstep(0, .45, k)) - .75 * brake) * air, 0, .07 * sin(k * TAU)), "head": Vector3(-.2 - .1 * air + .4 * brake, 0, 0), "reach": Vector3(0, 0, .05 * air),
			"wing": 1.2 * t / .12 if t < .12 else 1.2 + lerpf(1.0, .65, k) * beat, "sweep": .5 * air * maxf(0, cos(k * TAU * 5)), "feet": lerpf(1.1, -.6, brake) * air, "legs": .25 * brake,
			"tail": Vector3(.3 * air - .7 * brake, 0, 0), "fan": 1 + .45 * brake * air}))
	lib.add_animation("land", animate(.7, false, func(t: float) -> Dictionary:
		var s := exp(-6 * t)
		return {"jaw": .5, "q": -.34 * s * cos(15 * t), "wing": 1.2 * exp(-7 * t) + .25 * exp(-4 * t) * absf(sin(t * 22)), "tilt": Vector3(.18 * s * sin(12 * t), 0, 0), "head": Vector3(-.2 + .4 * s * sin(13 * t), 0, 0),
			"tail": Vector3(-.6 * exp(-5 * t) * cos(13 * t), 0, 0), "fan": 1 + .4 * s}))
	lib.add_animation("fall", animate(.95, false, func(t: float) -> Dictionary:
		var k := t / .95
		return {"tilt": Vector3(-k * UPSIDE_DOWN, 0, .5 * sin(k * PI)), "wing": 1.2 + .95 * sin(t * 34), "sweep": .4 * sin(t * 34 + 1), "jaw": .5 + .2 * sin(t * 18), "brow": -.8, "eye": 1.25, "feet": .9 * (1 - k), "legs": k,
			"head": Vector3(-.2 + .3 * sin(t * 15), .3 * sin(t * 11), 0), "tail": Vector3(.4 * sin(t * 19), 0, 0), "fan": 1.3}))
	lib.add_animation("wet", animate(2, true, func(t: float) -> Dictionary:
		return {"jaw": .4, "brow": -.8, "y": -.45 + .035 * sin(TAU * t), "tilt": Vector3(-UPSIDE_DOWN + .08 * sin(TAU * t / 2), 0, .12 * cos(TAU * t / 2)),
			"wing": 1.1 + .3 * sin(TAU * t * 3), "legs": 1.0, "kick": .6 * sin(TAU * t * 2), "tail": Vector3(.2 * sin(TAU * t * 2), 0, 0)}))
	lib.add_animation("win", animate(1.2, true, func(t: float) -> Dictionary:
		var up := absf(sin(TAU * t / 1.2))
		return {"y": .27 * up, "q": .2 * up - .13, "wing": 1.15 + .9 * sin(TAU * t * 5), "sweep": .3 * cos(TAU * t * 5), "brow": 1.3, "jaw": .75 + .15 * sin(TAU * t * 2.5), "feet": .6 * up,
			"tilt": Vector3(0, 0, .12 * sin(TAU * t / 1.2)), "head": Vector3(-.4 + .2 * up, 0, -.12 * sin(TAU * t / 1.2)), "tail": Vector3(.35 * cos(TAU * t / .6), 0, 0), "fan": 1.25}))
	lib.add_animation("sad", animate(4, true, func(t: float) -> Dictionary:
		var sigh := sin(TAU * t / 2)
		return {"q": -.07 + .02 * sigh, "eye": .72, "brow": -1.0, "head": Vector3(.38 + .04 * sigh, .14 * sin(TAU * t / 4), 0), "reach": Vector3(0, -.05, .03), "wing": .12, "tail": Vector3(-.55, 0, 0), "fan": .75}))
	save_scene(root, "cosmetics/chicken/" + kind)


## A ball of down: locks that stand off a small sphere on all sides.
func puff(at: Vector3, r: float, count: int, long: float) -> ArrayMesh:
	var locks := []
	for i in count:
		var y := 1 - 2 * (i + .5) / count
		var out := Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y))
		var tone := lerpf(.86, 1.0, smoothstep(-.8, .5, y)) * randf_range(.95, 1.0)
		locks.append([at + out * r, Vector3(out.x * y, y * y - 1, out.z * y), out, long, long * .9, .3 - .2 * randf(), Color(tone, tone * .97, tone * .93, 0)])
	var core := coloured(sphere(1, 14, 7), "f4e9df").surface_get_arrays(0) # closes the gaps between them
	core[Mesh.ARRAY_TEX_UV].fill(Vector2(.5, .6)) # the middle of a lock
	var filled := ArrayMesh.new()
	filled.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, core)
	return join([[feathers(locks, .25, true), Transform3D.IDENTITY], [filled, place(at, Vector3.ZERO, Vector3.ONE * r)]])


## Rises from 0 at `a` to 1 and is back at `b`.
func bump(t: float, a: float, b: float) -> float:
	var edge := (b - a) * .25
	return smoothstep(a, a + edge, t) * (1 - smoothstep(b - edge, b, t))


## A wing lifted by `lift`: from .2 on it opens to the side, and 1.2 is level.
func spread(lift: float, sweep: float, s: int) -> Quaternion:
	var open := smoothstep(.2, 1.1, lift)
	return Quaternion(Vector3.BACK, s * (lift - 1.2) * open) * Quaternion(Vector3.UP, -s * (1.2 * open + sweep)) * Quaternion(Vector3.BACK, s * lerpf(minf(lift, .3), PI / 2, open))


## brow is the mood, from 1 (determined) to -1 (sad); legs (0 to 1) pushes the feet out and makes them big, kick swings them in turn, q is squash and stretch,
## reach moves the head, wing lifts the wings and sweep swings them forward, fan spreads the tail;
## the rest names a part and how far it has moved.
func animate(length: float, loop: bool, pose: Callable) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	var steps := roundi(length * FPS)
	for i in steps + 1:
		var t := length * i / steps
		var p := {"q": 0.0, "y": 0.0, "tilt": Vector3.ZERO, "head": Vector3(-.2, 0, 0), "reach": Vector3.ZERO, "wing": 0.0, "sweep": 0.0, "eye": 1.0, "jaw": 0.0, "feet": 0.0, "legs": 0.0, "kick": 0.0, "tail": Vector3.ZERO, "fan": 1.0, "brow": .9}
		p.merge(pose.call(t), true)
		var values := {
			"body:position": Vector3(0, .29 + p.y, 0), "body:rotation": p.tilt, "body:scale": Vector3(1 - p.q / 2, 1 + p.q, 1 - p.q / 2),
			"body/head:rotation": p.head, "body/head:position": HEAD + p.reach, "body/head/jaw:rotation": Vector3(p.jaw, 0, 0),
			"body/wing_l:quaternion": spread(p.wing, p.sweep, -1), "body/wing_r:quaternion": spread(p.wing, p.sweep, 1),
			"body/wing_l:scale": Vector3.ONE * (1 + .3 * smoothstep(.2, 1.1, p.wing)), "body/wing_r:scale": Vector3.ONE * (1 + .3 * smoothstep(.2, 1.1, p.wing)),
			"body/tail:rotation": p.tail, "body/tail:scale": Vector3(p.fan, 1, 1),
			"body/foot_l:rotation": Vector3(p.feet + p.kick, 0, 0), "body/foot_r:rotation": Vector3(p.feet - p.kick, 0, 0),
			"body/foot_l:position": Vector3(-.15, HIP - .2 * p.legs + .05 * maxf(0, p.kick), .1), "body/foot_r:position": Vector3(.15, HIP - .2 * p.legs + .05 * maxf(0, -p.kick), .1),
			"body/foot_l:scale": Vector3.ONE * (1 + .8 * p.legs), "body/foot_r:scale": Vector3.ONE * (1 + .8 * p.legs),
			"body/head/eye_l:scale": Vector3.ONE * maxf(1, p.eye), "body/head/eye_r:scale": Vector3.ONE * maxf(1, p.eye),
			"body/head/eye_l/flat/lid:quaternion": Chicken.lid(p.eye, p.brow, -1), "body/head/eye_r/flat/lid:quaternion": Chicken.lid(p.eye, p.brow, 1),
			"body/head/brow_l:rotation": Vector3(0, 0, -.5 * p.brow), "body/head/brow_r:rotation": Vector3(0, 0, .5 * p.brow),
			"body/head/brow_l:position": Chicken.brow(p.eye, p.brow, -1), "body/head/brow_r:position": Chicken.brow(p.eye, p.brow, 1),
		}
		for path in values:
			if not tracks.has(path):
				tracks[path] = a.add_track(Animation.TYPE_VALUE)
				a.track_set_path(tracks[path], path)
			a.track_insert_key(tracks[path], t, values[path])
	return a


# ---- things to wear ----

func bake_hats() -> void:
	# A cap in six colours, worn backwards on the back of the head so that the comb shows.
	var root := group(null, "propeller")
	root.set_meta("comb", true)
	var cap := group(root, "cap", Vector3(0, -.05, -.115))
	cap.rotation = Vector3(-.5, 0, .08)
	var panels := []
	var bead := sphere(1, 16, 8)
	for i in 6:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r in 10:
			for c in 9:
				var a := -TAU * (i + c / 8.0) / 6 # clockwise, so that the outside is in front
				var b := PI / 2 * r / 9
				var bulge := 1 + .035 * sin(PI * c / 8) * cos(b) # the seams lie deeper
				var n := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				st.set_normal((n + Vector3(sin(a), 0, -cos(a)) * (c / 4.0 - 1) * .3 * cos(b)).normalized())
				st.set_uv(Vector2(c / 8.0, r / 9.0))
				st.add_vertex(n * Vector3(.255, .215, .255) * bulge)
		grid(st, 9, 8)
		var hue: String = ["e8343c", "ffc527", "3c8fe6", "e8343c", "ffc527", "3c8fe6"][i]
		panels.append([coloured(st.commit(), hue, .3, Color(hue).darkened(.35).to_html(false)), Transform3D.IDENTITY])
	panels.append([coloured(torus(.252, .014, 28, 6), "3aa655", .2, "1f6b36"), place(Vector3(0, .004, 0))])
	var brim := blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.2, .016, .15)), 18)
	panels.append([coloured(brim, "3fb45c", .3, "1f6b36"), place(Vector3(0, -.012, -.27), Vector3(-.25, 0, 0))])
	panels.append([coloured(bead, "f07a1c", .7, "a84808"), place(Vector3(0, .215, 0), Vector3.ZERO, Vector3(.035, .02, .035))])
	panels.append([coloured(cylinder(.014, .018, .09, 10), "c9d0d8", .8, "7c8794"), place(Vector3(0, .26, 0))])
	add(cap, join(panels), painted("", "strokes", .1, true))
	var spin := group(cap, "spin", Vector3(0, .315, 0))
	var blades := []
	for s: int in [-1, 1]:
		blades.append([coloured(bead, "d5dbe2", .8, "8a95a3"), place(Vector3(s * .15, 0, 0), Vector3(s * .45, 0, 0), Vector3(.15, .01, .045))])
	blades.append([coloured(bead, "f07a1c", .7, "a84808"), place(Vector3(0, .012, 0), Vector3.ZERO, Vector3.ONE * .032)])
	add(spin, join(blades), painted("", "", 0, true))
	add_spin(root, "cap/spin", 1.2)
	save_scene(root, "cosmetics/hat/propeller")

	root = group(null, "straw")
	var hat := group(root, "hat", Vector3(0, 0, -.05))
	hat.rotation_order = EULER_ORDER_XYZ
	hat.rotation = Vector3(-.3, 0, .1)
	var straw := lathe([[.0, .2], [.09, .2], [.15, .17], [.175, .08], [.18, 0], [.27, -.02], [.36, .015], [.365, .006], [.36, -.004], [.27, -.045], [.17, -.03]].map(
		func(p: Array) -> Vector2: return Vector2(p[0], p[1])))
	var weave := []
	for i in range(0, 9, 2): # rings of plaited straw
		weave.append([coloured(torus(.19 + i * .02, .01, 32, 4), "ffdd88" if i % 4 else "efc264", .1, "c08a3a"), place(Vector3(0, -.006 - .012 * sin(i * .42) + maxf(0, i - 5) * .009, 0))])
	add(hat, join([[coloured(straw, "fbd47c", .05, "c08a3a"), Transform3D.IDENTITY], [coloured(cylinder(.183, .19, .055, 36), "e23434", .2, "8e1420"), place(Vector3(0, .03, 0))]] + weave), painted("", "strokes", .3, true))
	save_scene(root, "cosmetics/hat/straw")


## A neckerchief: a band round the neck that hangs down to a point in front, with
## a knot and two loose ends behind the left cheek. `cloth_` names a printed cloth
## from bake_cloths; `color` is then only the colour of the knot.
func bake_scarf(id: String, color: String, print_ := "") -> void:
	var root := group(null, id)
	var at := Vector3(0, .255, .17) # of the socket in the body
	var cloth := Color.WHITE if print_ else Color(color)
	var stuff := painted("", print_, 1.0) if print_ else painted("", "strokes", .22)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 72
	var vs := [0, .06, .14, .24, .36, .5, .64, .78, .9, .955, .955, 1]
	for row in vs.size():
		var v: float = vs[row]
		for c in cols + 1:
			var a := TAU * c / cols - PI # 0 is in front
			var drop := .115 + .27 * maxf(0, 1 - absf(a) / 1.05)
			var h := .275 + .045 * smoothstep(1.8, 2.8, absf(a)) - drop * v # above the tail
			var fold := sin((v * 3.2 + absf(a) * .55) * TAU) * (1 - smoothstep(.55, 1, v))
			var p := on_body(a, h, .022 + .02 * sin(PI * minf(v * 2.2, 1)) + .009 * fold)
			var tone := lerpf(.55, 1.0, smoothstep(0, .3, v)) * (1 + .14 * fold) * (.42 if row > 9 else 1.0)
			st.set_color(Color(cloth.r * tone, cloth.g * tone, cloth.b * tone, .12))
			if id.begins_with("flag_"): # one flag across the front; its stripes follow the edge
				st.set_uv(Vector2(clampf(a / 2.1 + .5, .01, .99), lerpf(.01, .99, v)))
			else: # a print keeps its size where the cloth is long
				st.set_uv(Vector2(3.0 * c / cols, drop * v * 1.45 if print_ else v))
			st.add_vertex(p - at)
	grid(st, vs.size() - 1, cols)
	st.generate_normals()
	var wrap := st.commit()
	var knot := on_body(-2.15, .2, .05) - at
	var out := Vector3(sin(-2.15), 0, cos(-2.15))
	var side := Vector3(out.z, 0, -out.x)
	var light := Color(cloth.r, cloth.g, cloth.b, .12)
	var ends := feathers([[knot, out * .55 + Vector3.UP * .9 - side * .35, (out * .2 - side).normalized(), .27, .17, -.12, light], [knot, out + Vector3.UP * .1 - side * .2, (Vector3.UP + out * .2).normalized(), .23, .14, .2, light.darkened(.12)]], .5, true)
	add(root, wrap, stuff)
	add(root, ends, stuff if print_ else painted("", "lock", .5))
	add(root, coloured(ball, color, .15, Color(color).darkened(.45).to_html(false)), painted("", "strokes", .2, true), knot, Vector3(.05, .055, .05))
	save_scene(root, "cosmetics/neck/" + id)


## Printed cloths. The plumage shader multiplies by twice the paint, which is linear.
func bake_cloths() -> void:
	var size := 256
	var cloths := {
		"dots": func(u: float, v: float) -> Color: # rows are shifted by half
			var q := Vector2(u * 4, v * 4)
			q.x += .5 * (floori(q.y) % 2)
			return Color("fff6ea").lerp(Color("ef5f97"), smoothstep(.25, .29, Vector2(fposmod(q.x, 1) - .5, fposmod(q.y, 1) - .5).length())),
		"plaid": func(u: float, v: float) -> Color:
			var across := int(fposmod(u * 3, 1) < .5) + int(fposmod(v * 3, 1) < .5)
			var thin := absf(fposmod(u * 3, 1) - .25) < .025 or absf(fposmod(v * 3, 1) - .25) < .025
			return Color("f4c069") if thin else [Color("f0444a"), Color("b32632"), Color("54242e")][across],
		"camo": func(u: float, v: float) -> Color:
			var n := sin(TAU * (u * 2 + .25 * sin(TAU * v * 2))) + sin(TAU * (v * 2 + .3 * sin(TAU * u * 2 + 1))) + .6 * sin(TAU * (u * 3 - v * 2))
			return Color("5d6b3a") if n > .75 else Color("8f9a55") if n > -.1 else Color("c2b27a") if n > -.9 else Color("3b3a28"),
		"leopard": func(u: float, v: float) -> Color:
			var q := Vector2(u * 4, v * 4)
			q.x += .5 * (floori(q.y) % 2)
			var at := Vector2(fposmod(q.x, 1) - .5, fposmod(q.y, 1) - .5)
			var a := atan2(at.y, at.x) + floorf(q.x) * 2.1 + floorf(q.y) * 1.3
			var r := at.length() * (1 + .12 * sin(a * 3))
			if r > .22 and r < .36 and sin(a * 2) > -.75:
				return Color("4a2612")
			return Color("d98a35") if r <= .24 else Color("f4bd62"),
		"hearts": func(u: float, v: float) -> Color:
			var q := Vector2(u * 4, v * 4)
			q.x += .5 * (floori(q.y) % 2)
			var at := Vector2(absf(fposmod(q.x, 1) - .5), .5 - fposmod(q.y, 1)) / .3
			return Color("ff4f7d") if pow(at.x * at.x + at.y * at.y - .7, 3) < 1.3 * at.x * at.x * pow(at.y, 3) else Color("fff1f0"),
		"nazar": func(u: float, v: float) -> Color: # blue beads against the evil eye
			var q := Vector2(u * 3, v * 3)
			q.x += .5 * (floori(q.y) % 2)
			var r := Vector2(fposmod(q.x, 1) - .5, fposmod(q.y, 1) - .5).length()
			return Color("10183c") if r < .07 else Color("5cc4ff") if r < .15 else Color("ffffff") if r < .26 else Color("1f49c8") if r < .4 else Color("f3efe4"),
		"zigzag": func(u: float, v: float) -> Color:
			var row := fposmod(v * 3 + .3 * absf(fposmod(u * 6, 1) * 2 - 1), 1)
			return Color("ff8a2a") if row < .4 else Color("fff3dc") if row < .62 else Color("20697a"),
		"stars": func(u: float, v: float) -> Color:
			var q := Vector2(u * 3, v * 3)
			q.x += .5 * (floori(q.y) % 2)
			q = Vector2(fposmod(q.x, 1) - .5, fposmod(q.y, 1) - .5)
			var a := absf(fposmod(atan2(q.x, -q.y), TAU / 5) - TAU / 10) / (TAU / 10) # 0 between two tips, 1 at a tip
			return Color("ffd257") if q.length() < lerpf(.13, .34, a * a) else Color("4457c8"),
	}
	for land: String in ["tr", "az", "de", "fr", "it", "es", "gb", "br", "ar", "jp", "us", "nl", "be", "ch", "se", "ca", "ma", "pk"]:
		cloths["flag_" + land] = flag.bind(land)
	for called: String in cloths:
		var image := Image.create(size, size, false, Image.FORMAT_RGB8)
		for y in size:
			for x in size:
				var c: Color = cloths[called].call(float(x) / size, float(y) / size)
				c = c.srgb_to_linear()
				image.set_pixel(x, y, Color(c.r / 2, c.g / 2, c.b / 2))
		keep("cloth_" + called, image)


## The colour of a country's flag at a place on the cloth. Emblems sit a little
## low, because the wattles hang over the middle of the upper edge.
func flag(u: float, v: float, land: String) -> Color:
	var drop := 1 - 1.4 * absf(u - .5) # the cloth is shorter at the sides; emblems must not bend with it
	var p := Vector2((u - .5) * 1.95, v * drop - .55) # in heights of the cloth
	var row := clampi(int(v * 3), 0, 2)
	var column := 0 if u < .36 else 1 if u < .64 else 2
	match land:
		"tr", "az":
			var big := 1.0 if land == "tr" else .56
			var q := (p + Vector2(.0, .0 if land == "tr" else .05)) / big
			var moon := (q + Vector2(.07, 0)).length() < .2 and (q + Vector2(.02, 0)).length() > .16
			if moon or in_star(q - Vector2(.15, 0), .1, 5 if land == "tr" else 8):
				return Color("ffffff")
			return Color("e30a17") if land == "tr" else [Color("00a3d9"), Color("e4002b"), Color("12a14b")][row]
		"de":
			return [Color("26262b"), Color("e01a1a"), Color("ffce00")][row]
		"fr":
			return [Color("1c3f9e"), Color("ffffff"), Color("ef4135")][column]
		"it":
			return [Color("0a9a4c"), Color("ffffff"), Color("d9303a")][column]
		"es":
			return Color("ffc72c") if v > .27 and v < .75 else Color("c8102e")
		"gb":
			var along := absf(absf(p.x) * .5 - absf(p.y)) * .89 # from the diagonals
			var cross := minf(absf(p.x), absf(p.y))
			if cross < .07 or cross >= .115 and along < .025:
				return Color("d5152f")
			return Color("ffffff") if cross < .115 or along < .07 else Color("1f3a8f")
		"br":
			if p.length() < .17:
				return Color("ffffff") if absf(p.y + .02 - p.x * .2) < .022 else Color("2b4aa8")
			return Color("ffdf1c") if absf(p.x) / .62 + absf(p.y) / .36 < 1 else Color("0a9a4c")
		"ar":
			var rays := .085 + .035 * absf(cos(atan2(p.y, p.x) * 8))
			return Color("f6b40e") if (p + Vector2(0, .05)).length() < rays else [Color("75b5e6"), Color("ffffff"), Color("75b5e6")][row]
		"us":
			if u < .5 and v < .52:
				var q := Vector2(fposmod(u * 14, 1) - .5, fposmod(v * 8, 1) - .5)
				return Color("ffffff") if q.length() < .27 else Color("2f3f86")
			return Color("ffffff") if int(v * 9) % 2 else Color("c22339")
		"nl":
			return [Color("c8202f"), Color("ffffff"), Color("2450a4")][row]
		"be":
			return [Color("26262b"), Color("ffd43a"), Color("e8333f")][column]
		"ch":
			return Color("ffffff") if maxf(absf(p.x), absf(p.y)) < .23 and minf(absf(p.x), absf(p.y)) < .075 else Color("e0261c")
		"se":
			return Color("ffcd00") if absf(p.x + .16) < .06 or absf(p.y) < .06 else Color("1769b0")
		"ca":
			if absf(p.x) > .36:
				return Color("e0301f")
			var q := Vector2(absf(p.x), -p.y) / .27 # half of a maple leaf
			return Color("e0301f") if Geometry2D.is_point_in_polygon(q, LEAF) else Color("ffffff")
		"ma":
			return Color("0a7a3c") if in_star(p, .24, 5) and not in_star(p, .15, 5) else Color("cc2430")
		"pk":
			var q := p.rotated(.6)
			if u < .3:
				return Color("ffffff")
			var moon := (q - Vector2(.1, 0)).length() < .19 and (q - Vector2(.16, 0)).length() > .16
			return Color("ffffff") if moon or in_star(q - Vector2(.24, 0), .075, 5) else Color("0b6b38")
	return Color("d0183c") if p.length() < .23 else Color("ffffff")


const LEAF: PackedVector2Array = [Vector2(-.01, 1), Vector2(.2, .62), Vector2(.36, .7), Vector2(.28, .2), Vector2(.52, .46), Vector2(.6, .32), Vector2(.88, .36),
	Vector2(.78, .1), Vector2(.92, .02), Vector2(.46, -.36), Vector2(.52, -.52), Vector2(.05, -.44), Vector2(.05, -.95), Vector2(-.01, -.95)]


func in_star(p: Vector2, r: float, tips: int) -> bool:
	var a := absf(fposmod(atan2(p.x, -p.y), TAU / tips) - PI / tips) # 0 between two tips
	var inner := r * (.382 if tips == 5 else .6)
	var tip := Vector2(cos(PI / tips), sin(PI / tips)) * r
	var edge := tip - Vector2(inner, 0)
	return edge.cross(Vector2(cos(a), sin(a)) * p.length() - Vector2(inner, 0)) > 0


## A narrow band round the neck that hangs down to `low` in front.
func band(low: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 5:
		for c in 49:
			var a := TAU * c / 48 - PI
			var h := lerpf(low, .27, smoothstep(.0 if low < .1 else .4, 2.6, absf(a))) - .055 * row / 4
			st.add_vertex(on_body(a, h, .018 + .016 * sin(PI * row / 4)) - Vector3(0, .255, .17)) # the socket in the body
	grid(st, 4, 48)
	st.generate_normals()
	return st.commit()


## A satin bow under the beak.
func bake_bowtie() -> void:
	var root := group(null, "bowtie")
	var at := Vector3(0, .255, .17)
	var dark := "5560b0"
	var wing := blob(func(p: Vector3) -> float: return smin(cone(p, Vector3(-.07, 0, 0), Vector3(.05, .045, 0), .035, .055), cone(p, Vector3(-.07, 0, 0), Vector3(.05, -.045, 0), .035, .055), .05), 24)
	var spot := on_body(0, .125, .05) - at
	var parts := [[coloured(band(.15), dark, .3), Transform3D.IDENTITY]]
	for s: int in [-1, 1]:
		parts.append([coloured(wing, dark, .6, "262b58"), place(spot + Vector3(s * .1, 0, .0), Vector3(-.15, -PI / 2 * (1 - s) + s * .25, 0), Vector3(1.15, 1.15, .6))])
	parts.append([coloured(ball, "ffe678", .8, "f2b440"), place(spot + Vector3(0, 0, .02), Vector3.ZERO, Vector3(.04, .052, .045))])
	add(root, join(parts), painted("", "strokes", .12, true))
	save_scene(root, "cosmetics/neck/bowtie")


## A brass bell on a red collar.
func bake_bell() -> void:
	var root := group(null, "bell")
	var spot := on_body(0, .07, .085) - Vector3(0, .255, .17)
	var brass := turned([[.0, .085], [.02, .085], [.05, .07], [.066, .035], [.072, -.02], [.098, -.062], [.1, -.075], [.085, -.075], [.0, -.05]])
	add(root, join([[coloured(band(.15), "e0303a", .3, "8c1520"), Transform3D.IDENTITY], [coloured(brass, "ffe678", .9, "e8a030"), place(spot)],
		[coloured(torus(.085, .01, 24, 6), "fff0b0", .8, "e8a030"), place(spot + Vector3(0, -.045, 0))],
		[coloured(ball, "8a4c1c", .4), place(spot + Vector3(0, -.08, 0), Vector3.ZERO, Vector3.ONE * .03)],
		[coloured(torus(.022, .008, 14, 6), "ffe678", .8), place(spot + Vector3(0, .095, 0), Vector3(PI / 2, 0, 0))]]), painted("", "", 0, true, .08))
	save_scene(root, "cosmetics/neck/bell")


## A champion's medal on a wide ribbon.
func bake_medal() -> void:
	var root := group(null, "medal")
	var spot := on_body(0, -.02, .05) - Vector3(0, .255, .17)
	var disc := turned([[.0, .02], [.075, .02], [.082, .03], [.1, .03], [.108, .015], [.108, -.015], [.0, -.015]])
	add(root, join([[coloured(band(.09), "d8252f", .3, "8c1520"), Transform3D.IDENTITY], [coloured(disc, "ffe678", .9, "ffcf50"), place(spot, Vector3(PI / 2 - .05, 0, 0))],
		[coloured(star(.066, .022), "fff3b8", .9), place(spot + Vector3(0, 0, .024), Vector3(-.05, 0, 0))]]), painted("", "", 0, true, .08))
	save_scene(root, "cosmetics/neck/medal")


## A point on the head at the angle `a` (0 is in front) and the height `h`, facing out.
func on_head(a: float, h: float, off := .0, size := Vector3.ONE) -> Transform3D:
	var axis := Vector3(0, h, 0)
	var way := Vector3(sin(a), 0, cos(a))
	var lo := 0.0
	var hi := .7
	for i in 20:
		var m := (lo + hi) / 2
		if head_shape(axis + way * m) < 0:
			lo = m
		else:
			hi = m
	var out := outside(head_shape, axis + way * lo)
	var side := Vector3.UP.cross(out).normalized()
	return Transform3D(Basis(side, out.cross(side), out) * Basis.from_scale(size), axis + way * lo + out * off)


## A face that turns the chicken into someone else. Each holds how the eyes, brows
## and beak rest (Chicken._express), and the colour of its eyelids. Its children
## lie on the head; those named like a part of the head move with that part.
## Pairs are the left and the right side.
func bake_faces() -> void:
	var small := sphere(1, 14, 7)
	# A point on the left or the right eye: across (to the outside), up, and out of the face.
	var at_eye := func(s: int, x: float, y: float, out: float) -> Vector3:
		return place(Vector3(s * .142, .05, .243), Vector3(-.1, s * .4, 0)) * Vector3(s * x, y, out)
	# Bare skin round the eyes and the beak; its edge dives under the feathers.
	var skin := func(color: String, blush: String) -> Array:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r in 11:
			for c in 41:
				var k := r / 10.0
				var a := TAU * c / 40
				var way := Vector2(signf(cos(a)) * pow(absf(cos(a)), .8), signf(sin(a)) * pow(absf(sin(a)), .8)) * k
				var on := on_head(way.x * 1.5, .015 + way.y * .225, lerpf(.012, -.02, smoothstep(.86, 1, k)))
				st.set_normal(on.basis.z.normalized())
				st.add_vertex(on.origin)
		grid(st, 10, 40)
		var parts := [[coloured(st.commit(), color, .05), Transform3D.IDENTITY]]
		for s: int in [-1, 1]:
			parts.append([coloured(small, blush), on_head(s * .86, -.085, .004, Vector3(.062, .038, .01))])
		return parts
	# Locks of hair where `long` is above 0.
	var hair := func(color: String, count: int, flow: Callable, long: Callable, curl := .0) -> Array:
		var locks := cover(head_shape, count, flow, long, curl)
		for l in locks:
			l[0] += l[2] * .02
			l[6] = Color(color) * l[6] * lerpf(.8, 1, smoothstep(-.2, .2, l[0].y))
			l[6].a = .08
		return locks
	var combed := func(p: Vector3) -> Vector3: return Vector3(p.x * 1.2, -.9, -.5)
	# Round the face, from the forehead to the neck: how far it comes forward.
	var around := func(p: Vector3, front: float, low: float) -> bool:
		return p.y > low and (p.z < front or p.y > .225)
	# A tuft that gets thin towards its end: half a moustache, a brow, a curl.
	var tuft := func(points: Array, color: String, gloss := .1) -> Array: # points: [place, radius]
		var mid: Vector3 = points[0][0].lerp(points[-1][0], .5)
		var shape := func(p: Vector3) -> float:
			var d := 9.0
			for i in points.size() - 1:
				d = smin(d, cone(p + mid, points[i][0], points[i + 1][0], points[i][1], points[i + 1][1]), .02)
			return d
		return [coloured(blob(shape, 22), color, gloss, Color(color).darkened(.3).to_html(false)), place(mid)]
	var both := func(points: Array, color: String, gloss := .1) -> Array:
		return [-1, 1].map(func(s: int) -> Array: return tuft.call(points.map(func(p: Array) -> Array: return [p[0] * Vector3(s, 1, 1), p[1]]), color, gloss))
	# Glasses: the frame is a ring that is round or, with `square`, nearly a box.
	var glasses := func(color: String, size: Vector2, thick: float, square := 1.0, low := .0) -> Array:
		var parts := []
		for s: int in [-1, 1]:
			var ring := range(21).map(func(i: int) -> Vector3:
				var a := TAU * i / 20
				return at_eye.call(s, signf(cos(a)) * pow(absf(cos(a)), square) * size.x, signf(sin(a)) * pow(absf(sin(a)), square) * size.y - low, .068))
			parts += cord(ring, thick, color, .6)
			parts += cord([at_eye.call(s, size.x, .01 - low, .066), Vector3(s * .335, .06, .1), Vector3(s * .345, .05, -.02)], thick, color, .6)
		parts += cord([at_eye.call(-1, -size.x, .01 - low, .068), Vector3(0, .085 - low, .345), at_eye.call(1, -size.x, .01 - low, .068)], thick, color, .6)
		return parts
	# brow: [thickness, colour]. lid: the colour of the eyelids. own: parts by the piece of the head they move with.
	var make := func(id: String, open: Vector2, mood: Vector2, lift: Vector2, jaw: float, lid: String, brow: Array, parts: Array, locks: Array, own := {}) -> void:
		var root := group(null, id)
		for m in [["open", open], ["mood", mood], ["lift", lift], ["jaw", jaw], ["lid", Color(lid)]]:
			root.set_meta(m[0], m[1])
		add(root, join(parts), painted("", "", 0, false, .06)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if locks:
			add(root, feathers(locks, .25, true), painted("", "lock", .35)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s: int in [-1, 1]:
			own["brow_" + ("l" if s < 0 else "r")] = [tuft.call([[Vector3(-s * .075, -.006, .012), brow[0] * .8], [Vector3(s * .01, .008, .012), brow[0]], [Vector3(s * .085, -.012, -.022), brow[0] * .45]], brow[1])]
		for part: String in own:
			add(group(root, part), join(own[part]), painted("", "", 0, false, .06)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		save_scene(root, "cosmetics/face/" + id)
	var usual := Vector2(1, 1)
	var none := Vector2.ZERO

	# Grandpa: bald, with a long white beard.
	var white := "f4f1ec"
	var beard := [tuft.call([[Vector3(0, -.2, .27), .1], [Vector3(0, -.34, .3), .09], [Vector3(0, -.47, .3), .035]], white)]
	beard += both.call([[Vector3(.3, .0, .13), .045], [Vector3(.27, -.13, .2), .07], [Vector3(.13, -.25, .28), .09], [Vector3(.05, -.38, .3), .06]], white)
	beard += both.call([[Vector3(.04, -.1, .36), .035], [Vector3(.13, -.13, .345), .042], [Vector3(.21, -.18, .3), .02]], "ffffff")
	make.call("happy", Vector2(.86, .86), Vector2(-.3, -.3), Vector2(.02, .02), .5, "ecc09c", [.03, "ffffff"], skin.call("f6cfae", "f2a08c") + beard,
		hair.call(white, 170, combed, func(p: Vector3) -> float: return .13 if p.y < .14 and p.y > -.15 and p.z < .09 else 0.0))

	# The master: one dark brow, a stubbly chin and a moustache that curls up.
	var black := "5e463a"
	var pala: Array = both.call([[Vector3(.03, -.09, .365), .032], [Vector3(.12, -.115, .36), .042], [Vector3(.22, -.1, .305), .028], [Vector3(.285, -.03, .24), .016], [Vector3(.27, .01, .25), .006]], black, .35)
	make.call("angry", Vector2(.8, .8), Vector2(1.6, 1.6), Vector2(-.008, -.008), .2, "d09a72", [.034, black], skin.call("e6b48f", "d98f74") + pala + [tuft.call([[Vector3(-.06, .175, .28), .014], [Vector3(.06, .175, .28), .014]], black)],
		hair.call(black, 260, combed, func(p: Vector3) -> float: return .13 if around.call(p, .1, -.12) else 0.0))

	# Grandma: grey curls and a bun, glasses low on the beak.
	var grey := "c9c6d2"
	var curls := []
	for i in 26:
		var a := lerpf(-2.5, 2.5, (i % 13) / 12.0)
		var h := (.2 if i < 13 else .1) + .07 * cos(a) * float(i < 13)
		if i >= 13 and absf(a) < 1.15:
			continue
		curls.append([coloured(small, grey if i % 2 else "dedbe4", .12, "8f8b9c"), on_head(a, h, .012, Vector3(.062, .058, .045))])
	curls.append([coloured(small, grey, .12, "8f8b9c"), place(Vector3(0, .3, -.17), Vector3.ZERO, Vector3(.14, .12, .13))])
	make.call("sleepy", Vector2(.62, .62), Vector2(-.45, -.45), Vector2(.015, .015), .3, "e2aebb", [.013, "a7a2b0"], skin.call("f8d6c0", "f58f98") + curls + glasses.call("c8963c", Vector2(.1, .07), .009, 1.0, .05),
		hair.call(grey, 170, combed, func(p: Vector3) -> float: return .12 if p.z < .09 and p.y > -.16 else 0.0))

	# The professor: hair on end, round glasses, a grey moustache.
	make.call("wow", Vector2(1.12, 1.12), Vector2(-.2, -.2), Vector2(.03, .03), .6, "e5b893", [.03, "e9e7ea"], skin.call("f5cda9", "eda088") + glasses.call("2f2b36", Vector2(.128, .128), .013)
		+ both.call([[Vector3(.03, -.09, .36), .036], [Vector3(.12, -.13, .35), .045], [Vector3(.19, -.18, .31), .025]], "d9d6dc"),
		hair.call("eeecef", 260, func(p: Vector3) -> Vector3: return Vector3(p.x * 4, .5 + p.y * 2, -.6), func(p: Vector3) -> float: return .25 if p.z < .1 and p.y > -.08 and (absf(p.x) > .1 or p.y > .1) else 0.0, -.25))

	# The girl with freckles: ginger plaits with ribbons.
	var ginger := "e0702a"
	var plaits := []
	for s: int in [-1, 1]:
		for i in 5:
			var big := .066 - .005 * i
			plaits.append([coloured(small, ginger if i % 2 else "ee8a3c", .15, "a8481a"), place(Vector3(s * (.335 + .02 * sin(i * 1.3)), -.06 - .078 * i, .06 + .012 * i), Vector3(0, 0, s * .5 * (1 if i % 2 else -1)), Vector3(big, big * .9, big))])
		for k: int in [-1, 1]:
			plaits.append([coloured(small, "31b6a6", .3, "1a7d72"), place(Vector3(s * .35 + k * .045, -.4, .12), Vector3(0, 0, k * .5), Vector3(.05, .03, .022))])
		plaits.append([coloured(small, ginger, .15, "a8481a"), place(Vector3(s * .35, -.45, .12), Vector3.ZERO, Vector3(.034, .055, .034))])
		for f in [[.72, -.055], [.86, -.03], [.98, -.06], [.8, -.1], [.94, -.105]]:
			plaits.append([coloured(small, "b8683c"), on_head(s * f[0], f[1], .013, Vector3(.0095, .0095, .004))])
	make.call("cry", Vector2(1.06, 1.06), Vector2(-.75, -.75), Vector2(.02, .02), .7, "efbd9c", [.016, "b4521c"], skin.call("fbd9bf", "f79a88") + plaits,
		hair.call(ginger, 260, func(p: Vector3) -> Vector3: return Vector3(p.x * 3 + .001, -.5, -.1), func(p: Vector3) -> float: return .13 if around.call(p, .11, -.14) else 0.0))

	# The pirate: a patch on a strap, a scar and a black beard.
	var patch := []
	patch.append([coloured(blob(func(p: Vector3) -> float: return smin(ell(p, Vector3(0, .1, 0), Vector3(1, .75, .5)), ell(p, Vector3(0, -.35, 0), Vector3(.7, .65, .45)), .3), 20), "1d1b22", .5), place(at_eye.call(1, 0, 0, .035), Vector3(-.1, .4, 0), Vector3(.13, .13, .08))])
	for strap in [[[.25, .17], [-.15, .262], [-.5, .25], [-1.1, .17], [-1.7, .1]], [[.85, .14], [1.3, .14], [1.9, .12]]]:
		patch += cord(strap.map(func(p: Array) -> Vector3: return on_head(p[0], p[1], .03).origin), .011, "1d1b22", .3)
	patch += cord([on_head(-.78, .0, .012).origin, on_head(-.84, -.06, .013).origin, on_head(-.8, -.125, .012).origin], .008, "b0523e", .1)
	var rough: Array = both.call([[Vector3(.315, .02, .1), .03], [Vector3(.29, -.12, .17), .055], [Vector3(.16, -.235, .26), .07], [Vector3(.03, -.3, .31), .06]], "58413a") \
		+ both.call([[Vector3(.03, -.095, .36), .028], [Vector3(.12, -.125, .35), .033], [Vector3(.19, -.19, .305), .018]], "66504a") + [tuft.call([[Vector3(0, -.28, .31), .06], [Vector3(.02, -.4, .31), .012]], "58413a")]
	make.call("wink", Vector2(.85, 0), Vector2(.9, .9), Vector2(.0, .03), .45, "c08a60", [.026, "58413a"], skin.call("d9a67c", "c97f60") + patch + rough,
		hair.call("58413a", 240, combed, func(p: Vector3) -> float: return .15 if around.call(p, .1, -.2) else 0.0))

	# The diva: blonde waves, blue eyelids, long lashes and a beauty spot.
	var gold := "f6c445"
	var waves := []
	for s: int in [-1, 1]:
		for i in 4: # lashes
			var a := .25 + i * .3
			waves += cord([at_eye.call(s, sin(a) * .1, cos(a) * .118, .035), at_eye.call(s, sin(a) * .145, cos(a) * .15 + .01, .06)], .007, "1c1420", .2)
	waves.append([coloured(small, "3a2018"), on_head(.72, -.115, .013, Vector3(.011, .011, .006))])
	waves.append(tuft.call([[Vector3(-.19, .245, .16), .05], [Vector3(-.03, .285, .2), .065], [Vector3(.17, .22, .215), .05], [Vector3(.27, .12, .17), .025]], "ffd65e", .3))
	for s: int in [-1, 1]:
		waves.append([coloured(small, "ffe9a8", .9), place(Vector3(s * .325, -.13, .17), Vector3.ZERO, Vector3.ONE * .026)])
	make.call("love", Vector2(.8, .8), Vector2(-.15, -.15), Vector2(.03, .03), .5, "6c8fe0", [.012, "8a5a1e"], skin.call("f8cfae", "fb7f8e") + waves,
		hair.call(gold, 420, func(p: Vector3) -> Vector3: return Vector3(p.x * .6, -1, .25), func(p: Vector3) -> float: return 0.0 if not around.call(p, .13, -.16) else .15 if p.y > .2 else .34, -.12))

	# The rock star: a black quiff, sunglasses and a little beard.
	var shades := []
	for s: int in [-1, 1]:
		shades.append([coloured(blob(func(p: Vector3) -> float: return pow(pow(absf(p.x), 4) + pow(absf(p.y), 4) + pow(absf(p.z), 4), .25) - 1, 20), "1f2030", .95), place(at_eye.call(s, .006, 0, .062), Vector3(-.1, s * .4, 0), Vector3(.122, .09, .016))])
		shades += cord([Vector3(s * .255, .08, .215), Vector3(s * .335, .075, .06)], .012, "e8b93c", .8)
	shades += cord([Vector3(-.05, .085, .325), Vector3(0, .095, .335), Vector3(.05, .085, .325)], .013, "e8b93c", .8)
	var ink := "4a4a60"
	var quiff := [] # goes under a hat with the comb
	for q in [[-.13, .0], [-.045, .03], [.045, .045], [.13, .02]]:
		quiff.append(tuft.call([[Vector3(q[0], -.07, -.04), .06], [Vector3(q[0], .01 + q[1], .1), .07], [Vector3(q[0] * .9 + .02, .06 + q[1], .2), .05], [Vector3(q[0] * .8 + .05, .03 + q[1], .25), .018]], ink, .5))
	shades += both.call([[Vector3(.31, .1, .1), .035], [Vector3(.325, -.02, .12), .034], [Vector3(.315, -.1, .14), .012]], ink, .2)
	make.call("cool", Vector2(.8, .8), Vector2(.5, -.2), Vector2(.02, .05), .35, "8a5a3e", [.02, ink], skin.call("a87552", "98583f") + shades,
		hair.call(ink, 230, func(p: Vector3) -> Vector3: return Vector3(p.x, -.3, -1), func(p: Vector3) -> float: return .13 if around.call(p, .17 if p.y > .06 else .1, -.16) else 0.0), {"comb": quiff})


## Moves every point of a mesh and works out the normals again.
func bend(mesh: Mesh, move: Callable) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	for i in a[Mesh.ARRAY_VERTEX].size():
		a[Mesh.ARRAY_VERTEX][i] = move.call(a[Mesh.ARRAY_VERTEX][i])
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.generate_normals()
	return st.commit()


## A puffy five-pointed star that looks along +Z.
func star(r: float, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [1, -1]:
		for i in 10:
			var rim := []
			for k in 2:
				var a := TAU * (i + k) / 10
				rim.append(Vector3(sin(a), cos(a), 0) * r * (.5 if (i + k) % 2 else 1.0))
			for p: Vector3 in [Vector3(0, 0, thick * side), rim[0 if side > 0 else 1], rim[1 if side > 0 else 0]]:
				st.set_smooth_group(-1)
				st.add_vertex(p)
	st.generate_normals()
	st.index() # or it is lost among parts that have an index
	return st.commit()


func turned(points: Array) -> ArrayMesh:
	return lathe(points.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])))


## A rounded cord through the points.
func cord(points: Array, r: float, color: String, gloss: float) -> Array:
	var parts := []
	var pipe := cylinder(r, r, 1, 6)
	pipe.rings = 0
	for i in points.size() - 1:
		var way: Vector3 = points[i + 1] - points[i]
		var stand := Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(1, way.length(), 1))
		parts.append([coloured(pipe, color, gloss), Transform3D(stand, (points[i] + points[i + 1]) / 2)])
	for p: Vector3 in points:
		parts.append([coloured(sphere(1, 6, 3), color, gloss), place(p, Vector3.ZERO, Vector3.ONE * r)])
	return parts


## The hats that are sold. They sit like the straw hat, except where told.
func bake_shop_hats() -> void:
	var gold := ["ffe678", .8, "f2b440"]
	var worn := func(id: String, parts: Array, at := Vector3(0, .04, -.045), turn := Vector3(-.2, 0, .1), shine := .0) -> void:
		var root := group(null, id)
		if id in ["flowers", "headphones"]:
			root.set_meta("comb", true)
		var hat := group(root, "hat", at)
		hat.rotation = turn
		add(hat, join(parts), painted("", "strokes", .1, true, shine))
		save_scene(root, "cosmetics/hat/" + id)

	# Cowboy: a pinched crown and a brim that curls up at the sides.
	var felt := bend(turned([[.0, .32], [.07, .325], [.13, .31], [.165, .26], [.185, .1], [.195, 0], [.28, -.012], [.37, .0], [.395, .01], [.395, -.008], [.37, -.02], [.28, -.035], [.18, -.03]]), func(p: Vector3) -> Vector3:
		var out := maxf(0, Vector2(p.x, p.z).length() - .2)
		p.y += 4.2 * out * out * pow(absf(p.x) / (out + .2), 2) - .5 * out * out
		if p.y > .18 and out == 0:
			p.y -= .08 * exp(-pow(p.x / .055, 2)) * smoothstep(.18, .3, p.y)
			p.x *= 1 - .22 * smoothstep(-.05, .16, p.z)
		return Vector3(p.x, p.y, p.z * 1.08))
	worn.call("cowboy", [[coloured(felt, "dc9a5e", .06, "9a5f34"), Transform3D.IDENTITY],
		[coloured(cylinder(.193, .2, .045, 36), "7a3b20", .3, "4b2413"), place(Vector3(0, .03, 0), Vector3.ZERO, Vector3(1, 1, 1.08))],
		[coloured(star(.055, .02), gold[0], gold[1]), place(Vector3(0, .15, .192), Vector3(-.12, 0, 0))]])

	# Chef: a tall band and a cloud on top.
	var cloud := blob(func(p: Vector3) -> float: return ell(p, Vector3(0, .02, 0), Vector3(.275, .15, .275)) + .016 * cos(9 * atan2(p.x, p.z)) * smoothstep(.02, .16, Vector2(p.x, p.z).length()), 54)
	worn.call("chef", [[coloured(cylinder(.2, .195, .17, 36), "ffffff", .05, "e0d3c8"), place(Vector3(0, .05, 0))],
		[coloured(torus(.198, .012, 36, 6), "e8ded2", .05, "b5a699"), place(Vector3(0, -.03, 0))],
		[coloured(cloud, "ffffff", .05, "e0d3c8"), place(Vector3(0, .21, 0))]], Vector3(0, .01, -.06), Vector3(-.22, 0, .12))

	# Wizard: the tip has fallen over backwards.
	var lean := func(p: Vector3) -> Vector3:
		var k := maxf(0, p.y - .16)
		return p + Vector3(.5 * k * k, -.55 * k * k, -1.5 * k * k)
	var cone_ := bend(turned([[.0, .56], [.016, .55], [.045, .46], [.075, .36], [.115, .24], [.155, .12], [.195, .0], [.3, -.018], [.385, .0], [.392, -.01], [.385, -.02], [.3, -.04], [.18, -.03]]), lean)
	var magic := [[coloured(cone_, "8062f5", .12, "4c33b8"), Transform3D.IDENTITY], [coloured(cylinder(.182, .198, .05, 36), gold[0], .5, gold[2]), place(Vector3(0, .028, 0))]]
	for t in [[.35, .13, .04], [-.5, .2, .032], [1.6, .16, .036], [-1.7, .13, .04], [.15, .29, .026], [2.7, .2, .036]]: # angle, height, size
		var r := lerpf(.197, .052, t[1] / .43)
		magic.append([coloured(star(t[2], .012), "ffe07a", .6), place(lean.call(Vector3(sin(t[0]) * r, t[1], cos(t[0]) * r)), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, t[0]) * Basis(Vector3.RIGHT, -.35), Vector3.ZERO)])
	worn.call("wizard", magic)

	# Pirate: the brim stands up in front and behind, with a gold edge and a skull.
	var sail := func(u: float, v: float, s: int) -> Vector3:
		return Vector3(.37 * u, -.03 + (.3 * pow(maxf(0, cos(u * PI / 2)), .8) + .045) * v + .05 * u * u, s * (.215 * (1 - u * u) + .012 + .035 * v))
	var pirate := [[coloured(blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.2, .17, .2)), 24), "3a4270", .1), place(Vector3(0, .02, 0))]]
	for s: int in [1, -1]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r in 5:
			for c in 25:
				st.add_vertex(sail.call((c / 12.0 - 1) * -s, 1 - r / 4.0, s))
		grid(st, 4, 24)
		st.generate_normals()
		pirate.append([coloured(st.commit(), "46508a", .12, "2b3160"), Transform3D.IDENTITY])
		pirate += cord(range(17).map(func(c: int) -> Vector3: return sail.call(c / 8.0 - 1, 1, s)), .013, gold[0], .6)
	var bone := "fff6e2"
	pirate.append([coloured(ball, bone, .2, "c9b594"), place(Vector3(0, .155, .25), Vector3.ZERO, Vector3(.062, .054, .03))])
	pirate.append([coloured(ball, bone, .2, "c9b594"), place(Vector3(0, .108, .248), Vector3.ZERO, Vector3(.036, .03, .024))])
	for s: int in [-1, 1]:
		pirate.append([coloured(ball, "20243c"), place(Vector3(s * .025, .15, .272), Vector3.ZERO, Vector3(.017, .02, .012))])
		pirate += cord([Vector3(-s * .085, .065, .245), Vector3(s * .085, .125, .237)], .011, bone, .2)
	worn.call("pirate", pirate, Vector3(0, .02, -.03), Vector3(-.22, 0, .07))

	# Flowers on a green wreath; the comb stands in the middle.
	var wreath := [[coloured(torus(.245, .02, 40, 6), "4f9a3c", .1, "2a5a22"), Transform3D.IDENTITY]]
	var petal := sphere(1, 7, 3)
	for i in 22:
		var a := TAU * i / 22
		wreath.append([coloured(petal, "66b848" if i % 2 else "3f8a35", .15, "2a5a22"), place(Vector3(sin(a) * .25, .012 - .024 * (i % 2), cos(a) * .25), Vector3(0, a + (.7 if i % 2 else -.7), 0), Vector3(.02, .012, .055))])
	for i in 9:
		var a := TAU * (i + .5) / 9 # none in the middle in front, where the comb hangs
		var big := 1.0 if i % 2 else .8
		var hue: String = ["ff7fb0", "fff4e2", "ffb52e", "a98bff", "ff6a5e"][i % 5]
		var stand := Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -.5), Vector3(sin(a) * .262, .022, cos(a) * .262))
		for k in 5:
			var b := TAU * k / 5
			wreath.append([coloured(petal, hue, .1, Color(hue).darkened(.2).to_html(false)), stand * place(Vector3(sin(b), cos(b), 0) * .036 * big, Vector3.ZERO, Vector3(.029, .029, .014) * big)])
		wreath.append([coloured(petal, "ffd84a" if i % 5 != 2 else "8a4a1c", .2), stand * place(Vector3(0, 0, .012), Vector3.ZERO, Vector3.ONE * .02 * big)])
	worn.call("flowers", wreath, Vector3(0, -.01, -.02), Vector3(-.3, 0, 0))

	# The king's crown: points with pearls, a jewelled band, red velvet inside.
	var crown := [[coloured(blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.165, .15, .165)), 24), "c81e3c", .15, "6d0c20"), place(Vector3(0, .05, 0))]]
	var ring := SurfaceTool.new()
	ring.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 5:
		for c in 57:
			var k := absf(fposmod(c / 8.0, 1) * 2 - 1)
			var h := lerpf(.1 + .13 * pow(k, 1.4), -.03, r / 4.0)
			var wide := .185 + .16 * maxf(0, h) * k
			ring.add_vertex(Vector3(cos(TAU * c / 56) * wide, h, sin(TAU * c / 56) * wide))
	grid(ring, 4, 56)
	ring.generate_normals()
	crown.append([coloured(ring.commit(), gold[0], .7, gold[2]), Transform3D.IDENTITY])
	for h: float in [-.025, .045]:
		crown.append([coloured(torus(.19, .012, 40, 6), "fff0b0", .8, gold[2]), place(Vector3(0, h, 0))])
	for i in 7:
		var a := PI / 2 - TAU * i / 7
		var tip := Vector3(sin(a) * .222, .24, cos(a) * .222)
		crown.append([coloured(petal, "fff3dc", .8, "cdb48c"), place(tip, Vector3.ZERO, Vector3.ONE * .024)])
		a += TAU / 14
		crown.append([coloured(petal, ["e8284a", "2f86e8", "2fb56a"][i % 3], .9), place(Vector3(sin(a) * .194, .01, cos(a) * .194), Vector3(0, a, 0), Vector3(.022, .026, .012))])
	bake_more_hats(worn, gold)
	worn.call("crown", crown, Vector3(0, .035, -.04), Vector3(-.2, 0, .14), .1)


func bake_more_hats(worn: Callable, gold: Array) -> void:
	var bead := sphere(1, 10, 5)
	worn.call("tophat", [[coloured(turned([[.0, .34], [.19, .34], [.205, .33], [.195, .2], [.185, .06], [.185, 0], [.27, -.01], [.31, .02], [.318, .012], [.31, .0], [.27, -.03], [.18, -.03]]), "4c4f72", .35, "26283f"), Transform3D.IDENTITY],
		[coloured(cylinder(.193, .19, .06, 36), "e0303a", .4, "8c1520"), place(Vector3(0, .035, 0))]])

	# Viking: a riveted iron cap between two horns.
	var iron := ["d5dce6", .8, "8c98aa"]
	var viking := [[coloured(turned([[.0, .22], [.07, .205], [.13, .165], [.18, .095], [.2, .0], [.2, -.03]]), iron[0], iron[1], iron[2]), Transform3D.IDENTITY], [coloured(cylinder(.21, .212, .05, 36), gold[0], gold[1], gold[2]), place(Vector3(0, -.01, 0))]]
	viking += cord(range(9).map(func(i: int) -> Vector3: return Vector3(0, sin(PI * i / 8) * .225, cos(PI * i / 8) * .205)), .016, gold[0], .7)
	for i in 10:
		viking.append([coloured(bead, "fff0b0", .8), place(Vector3(sin(TAU * i / 10) * .212, -.01, cos(TAU * i / 10) * .212), Vector3.ZERO, Vector3.ONE * .014)])
	var horn := bend(turned([[.0, .3], [.012, .285], [.03, .2], [.045, .1], [.054, .0]]), func(p: Vector3) -> Vector3: return p + Vector3(-2.6 * p.y * p.y, 0, 0))
	for s: int in [-1, 1]:
		var stand := place(Vector3(s * .17, .06, 0), Vector3(0, PI if s < 0 else 0, 0)) * Transform3D(Basis(Vector3.BACK, -1.25), Vector3.ZERO)
		viking.append([coloured(horn, "fff3dc", .4, "c9ac80"), stand])
		viking.append([coloured(torus(.054, .014, 18, 6), gold[0], gold[1], gold[2]), stand])
	worn.call("viking", viking, Vector3(0, .02, -.04))

	# Father Christmas: the tip hangs down at one side.
	var droop := func(p: Vector3) -> Vector3:
		var k := maxf(0, p.y - .1)
		return Vector3(p.x + 1.9 * k * k, p.y - 1.9 * k * k, p.z - .5 * k * k)
	var santa := [[coloured(bend(turned([[.0, .52], [.03, .5], [.06, .4], [.1, .29], [.15, .17], [.19, .06], [.2, .0]]), droop), "e8303a", .1, "9c1722"), Transform3D.IDENTITY],
		[coloured(bead, "ffffff", 0, "e0d6d0"), place(droop.call(Vector3(0, .53, 0)), Vector3.ZERO, Vector3.ONE * .066)]]
	for i in 18:
		santa.append([coloured(bead, "ffffff", 0, "e0d6d0"), place(Vector3(sin(TAU * i / 18) * .205, -.005 + .008 * (i % 2), cos(TAU * i / 18) * .205), Vector3.ZERO, Vector3.ONE * .05)])
	worn.call("santa", santa)

	var fez := [[coloured(turned([[.0, .25], [.13, .25], [.142, .24], [.19, .0], [.19, -.03]]), "c8202f", .1, "7c0f1c"), Transform3D.IDENTITY], [coloured(bead, "2a2a34", .2), place(Vector3(0, .255, 0), Vector3.ZERO, Vector3(.02, .014, .02))]]
	fez += cord([Vector3(0, .262, 0), Vector3(.1, .262, .07), Vector3(.155, .235, .11), Vector3(.185, .15, .125)], .008, "2a2a34", .2)
	fez.append([coloured(cylinder(.014, .03, .1, 10), "2a2a34", .2), place(Vector3(.188, .1, .127))])
	worn.call("fez", fez)

	# Sombrero: the wide brim turns up all round, with a coloured edge.
	var straw := turned([[.0, .33], [.045, .325], [.08, .28], [.12, .16], [.17, .06], [.185, .0], [.3, -.02], [.4, .02], [.45, .09], [.462, .085], [.41, .0], [.3, -.045], [.18, -.03]])
	var sombrero := [[coloured(straw, "ffd984", .05, "b9802f"), Transform3D.IDENTITY], [coloured(torus(.455, .014, 48, 6), "e0303a", .2, "8c1520"), place(Vector3(0, .088, 0))], [coloured(cylinder(.165, .188, .05, 36), "2f9a55", .2, "1b6436"), place(Vector3(0, .04, 0))]]
	for i in 16:
		sombrero.append([coloured(bead, "e0303a" if i % 2 else "fff3dc", .2), place(Vector3(sin(TAU * i / 16) * .35, .008, cos(TAU * i / 16) * .35), Vector3.ZERO, Vector3(.026, .012, .026))])
	worn.call("sombrero", sombrero, Vector3(0, .05, -.05), Vector3(-.16, 0, .06))

	# Fire brigade: a ridge on top, a badge in front, a brim that is long behind.
	var helm := bend(turned([[.0, .24], [.08, .225], [.15, .175], [.19, .09], [.198, .0], [.27, -.03], [.285, -.045], [.27, -.055], [.19, -.03]]), func(p: Vector3) -> Vector3:
		var out := maxf(0, Vector2(p.x, p.z).length() - .2)
		return p + Vector3(0, -.5 * out * float(p.z < 0), -.9 * out * float(p.z < 0)))
	var fire := [[coloured(helm, "f0382f", .7, "9c1a18"), Transform3D.IDENTITY], [coloured(cylinder(.2, .204, .03, 36), "33344a", .3), place(Vector3(0, .01, 0))]]
	fire += cord(range(9).map(func(i: int) -> Vector3: return Vector3(0, .02 + sin(PI * i / 8) * .235, cos(PI * i / 8) * .19)), .018, "ff6a55", .7)
	fire.append([coloured(ball, gold[0], gold[1], gold[2]), place(Vector3(0, .11, .19), Vector3(-.35, 0, 0), Vector3(.062, .075, .02))])
	fire.append([coloured(star(.045, .016), "e0303a", .6), place(Vector3(0, .117, .21), Vector3(-.35, 0, 0))])
	worn.call("fireman", fire)

	var party := [[coloured(turned([[.0, .4], [.012, .39], [.15, .0], [.155, -.03]]), "35a8e8", .2, "1c63a8"), Transform3D.IDENTITY], [coloured(bead, "ffd548", .1, "e8a030"), place(Vector3(0, .41, 0), Vector3.ZERO, Vector3.ONE * .05)]]
	for i in 14: # dots in a spiral
		var h := .02 + .024 * i
		var r := lerpf(.146, .012, h / .39)
		party.append([coloured(bead, "fff3dc" if i % 2 else "ffd548", .2), place(Vector3(sin(i * 2.4) * r, h, cos(i * 2.4) * r), Vector3(0, i * 2.4, 0), Vector3(.024, .024, .01) * lerpf(1, .55, i / 13.0))])
	for i in 14:
		party.append([coloured(bead, "ffd548", .1, "e8a030"), place(Vector3(sin(TAU * i / 14) * .155, -.02, cos(TAU * i / 14) * .155), Vector3.ZERO, Vector3.ONE * .034)])
	worn.call("party", party, Vector3(.03, .07, -.03), Vector3(-.15, 0, -.16))

	# Headphones: the band runs behind the comb.
	var phones := cord(range(13).map(func(i: int) -> Vector3: return Vector3(cos(PI * i / 12) * .345, -.17 + sin(PI * i / 12) * .32, 0)), .02, "33364f", .6)
	for s: int in [-1, 1]:
		phones.append([coloured(cylinder(.085, .095, .05, 24), "ff5a3c", .6, "b02c18"), place(Vector3(s * .368, -.18, .01), Vector3(0, 0, PI / 2 * -s))])
		phones.append([coloured(torus(.075, .032, 24, 8), "33364f", .2), place(Vector3(s * .342, -.18, .01), Vector3(0, 0, PI / 2))])
		phones.append([coloured(star(.045, .014), "fff3dc", .6), place(Vector3(s * .396, -.18, .01), Vector3(0, s * PI / 2, 0))])
	worn.call("headphones", phones, Vector3(0, 0, -.09), Vector3.ZERO)


## A point around the classic chicken: at the angle `a` (0 is in front) and the height
## `h`, `off` away from the feathers.
func on_body(a: float, h: float, off: float) -> Vector3:
	var axis := Vector3(0, h, .06)
	var way := Vector3(sin(a), 0, cos(a))
	var lo := 0.0
	var hi := .7
	for i in 20:
		var m := (lo + hi) / 2
		if body_shape(axis + way * m) < 0:
			lo = m
		else:
			hi = m
	return axis + way * (lo + off)


func add_spin(root: Node3D, path: String, time: float) -> void:
	var a := Animation.new()
	a.length = time
	a.loop_mode = Animation.LOOP_LINEAR
	a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(0, path + ":rotation:y")
	a.track_insert_key(0, 0, 0.0)
	a.track_insert_key(0, time, TAU)
	var lib := AnimationLibrary.new()
	lib.add_animation("spin", a)
	var player := AnimationPlayer.new()
	root.add_child(player)
	player.add_animation_library("", lib)
	player.autoplay = "spin"


# ---- effects ----

func bake_dust() -> void:
	save_scene(bits("dust", 40, .13, 2.2, 4.4, 50), "cosmetics/splash/dust")
	save_scene(bits("dust", 9, .07, .7, 1.4, 80), "models/dust")
	var loose := bits("plumes", 7, .1, .8, 1.9, 85)
	loose.mesh = coat([[Vector3(0, 0, -.09), Vector3.BACK, Vector3.UP, .18, .085, .25, 1.0]])
	loose.mesh.surface_set_material(0, foliage(tinted(.8)))
	loose.color_initial_ramp = null
	loose.lifetime = 1.7
	loose.gravity = Vector3(0, -1.3, 0)
	loose.damping_min = 1
	loose.damping_max = 2
	loose.angle_max = 360
	loose.particle_flag_rotate_y = true
	loose.angular_velocity_min = -260
	loose.angular_velocity_max = 260
	loose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	save_scene(loose, "models/plumes")


func bits(called: String, amount: int, size: float, slow: float, fast: float, spread: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = called
	var puff := sphere(size, 10, 6)
	puff.material = mat("ffffff", 1)
	puff.material.vertex_color_use_as_albedo = true
	p.mesh = puff
	p.emitting = false
	p.one_shot = true
	p.amount = amount
	p.lifetime = .9
	p.explosiveness = 1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = .2
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = slow
	p.initial_velocity_max = fast
	p.gravity = Vector3(0, -5, 0)
	p.scale_amount_min = .4
	var tones := Gradient.new()
	tones.colors = [Color("fff1d2"), Color("cfa873")]
	p.color_initial_ramp = tones
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, .5))
	shrink.add_point(Vector2(.25, 1))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	return p


func bake_stars() -> void:
	var root := group(null, "stars", Vector3(0, .26, 0))
	var spin := group(root, "spin")
	var star := sphere(.055, 4, 1)
	for i in 4:
		add(spin, star, flat("ffe14d"), Vector3(cos(i * PI / 2), 0, sin(i * PI / 2)) * .33)
	add_spin(root, "spin", 1.6)
	save_scene(root, "models/stars")


# ---- the board ----

## A square tile with round edges, and the frame that holds them all.
func bake_board() -> void:
	const SEG := 48
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0, .06], [.8, .06], [.92, .056], [.975, .04], [1, .01], [1, -.12]]
	for r in rings:
		for s in SEG + 1:
			var a := TAU * s / SEG
			var p := Vector2(cos(a), sin(a))
			p *= pow(pow(absf(p.x), 9) + pow(absf(p.y), 9), -1 / 9.0) * .478 * r[0]
			st.set_uv(p)
			st.add_vertex(Vector3(p.x, r[1], p.y))
	grid(st, rings.size() - 1, SEG)
	st.generate_normals()
	st.generate_tangents()
	var tile := st.commit()
	tile.surface_set_material(0, textured(mat("ffffff", .62), Vector2(.62, .62), "wood_n", 1.2, "wood"))
	tile = with_lods(tile)
	store(tile, "models/tile.res")

	var root := group(null, "frame")
	var wood := planked(mat("8a4a28", .7), .7)
	var gold := mat("ffc02e", .3)
	gold.metallic = .5
	add(root, box(6.2, .04, 6.2), mat("2c1a14", 1), Vector3(0, -.32, 0))
	for s: int in [-1, 1]:
		add(root, box(HALF * 2, .62, HALF - 3.02), wood, Vector3(0, -.19, s * (HALF + 3.02) / 2))
		add(root, box(HALF - 3.02, .62, 6.04), wood, Vector3(s * (HALF + 3.02) / 2, -.19, 0))
		for z: int in [-1, 1]:
			add(root, box(.56, .1, .56), gold, Vector3(s * 3.23, .11, z * 3.23))
			add(root, ball, gold, Vector3(s * 3.23, .2, z * 3.23), Vector3.ONE * .13)
	save_scene(root, "models/frame")

	root = group(null, "straw")
	bale(root, Vector3.ZERO, 0, .82)
	save_scene(root, "models/bale")


## A round-edged bale with two ropes and straws that stick out.
func bale(root: Node3D, at: Vector3, turn: float, size := 1.0) -> void:
	var b := group(root, "bale", at)
	b.rotation.y = turn
	b.scale = Vector3.ONE * size
	var straw := soft(textured(mat("d9a441", .95), Vector2.ONE, "straw_n", 1.4, "straw"), "3a2806")
	straw.uv1_triplanar = true
	straw.uv1_scale = Vector3(1.3, 1.3, 1.3)
	straw.metallic_specular = .1
	add(b, blob(func(p: Vector3) -> float:
		var d := Vector3(absf(p.x) - .36, absf(p.y) - .19, absf(p.z) - .24)
		var tied := .035 * exp(-pow((absf(p.x) - .2) * 16, 2))
		return Vector3(maxf(d.x, 0), maxf(d.y, 0), maxf(d.z, 0)).length() + minf(maxf(d.x, maxf(d.y, d.z)), 0) - .1 + tied + .008 * sin(p.x * 31 + p.y * 17) * cos(p.z * 27), 44), straw, Vector3(0, .29, 0))
	var rope := cylinder(.018, .018, 1, 6)
	var ties := []
	for s: int in [-1, 1]:
		for side in [[0, .268, 0, PI / 2, .6], [0, -.268, 0, PI / 2, .6], [0, 0, .318, 0, .5], [0, 0, -.318, 0, .5]]:
			ties.append(place(Vector3(s * .2, .29 + side[1], side[2]), Vector3(side[3], 0, 0), Vector3(1, side[4], 1)))
	add(b, merge(rope, ties), mat("6b3f1d", .9))
	var wisps := []
	for i in 46:
		var out := Vector3(randf_range(-1, 1), randf_range(-.4, 1), randf_range(-1, 1)).normalized()
		wisps.append(place(Vector3(clampf(out.x * .8, -.44, .44), .29 + clampf(out.y * .5, -.27, .27), clampf(out.z * .6, -.32, .32)), Vector3(randf() * TAU, randf() * TAU, 0), Vector3.ONE * randf_range(.6, 1.2)))
	add(b, merge(cylinder(.003, .007, .2, 4), wisps), mat("e6b95a", .95)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A thing from tools/props, `across` wide, that stands at `at`.
func prop(root: Node3D, kind: String, at: Vector3, across: float, turn := Vector3.ZERO, called := "") -> void:
	var shape: Node3D = load("res://tools/props/%s.glb" % kind).instantiate()
	var m := textured(mat("ffffff", .75, called), Vector2.ONE, kind + "_n", 1, kind)
	add(root, shape.find_children("*", "MeshInstance3D", true, false)[0].mesh, m, at, Vector3.ONE * across, turn)
	shape.free()


## An egg in a little nest: what a chicken leaves behind.
func bake_egg() -> void:
	var root := group(null, "egg")
	var straw := soft(textured(mat("dfb052", .9), Vector2(5, 1), "straw_n", 1.6, "straw"), "4a3408")
	add(root, torus(.2, .062, 30, 10), straw, Vector3(0, .045, 0), Vector3(1, .85, 1))
	add(root, torus(.185, .045, 30, 8), straw, Vector3(0, .1, 0), Vector3.ONE, Vector3(.1, .5, .07))
	var wisps := []
	for i in 16:
		var a := TAU * i / 16
		wisps.append(place(Vector3(cos(a) * .235, .07, sin(a) * .235), Vector3(PI / 2 + randf_range(-.5, .5), -a + randf_range(-.7, .7), 0)))
	add(root, merge(cylinder(.004, .009, .17, 5), wisps), straw)
	add(root, egg_mesh(), soft(mat("fff3dd", .35), "4a3626", .2), Vector3(0, .21, 0), Vector3.ONE, Vector3(.12, 0, .1))
	save_scene(root, "models/egg")


func egg_mesh() -> ArrayMesh:
	return blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.15 - .1 * clampf(p.y, -.05, .2), .2, .15 - .1 * clampf(p.y, -.05, .2))), 32)


## An egg that breaks on a head: the whole one, what is left of it, and the shards.
## It hangs on socket_hat, .24 above the middle of a head with a radius of .3.
func bake_splat() -> void:
	var root := group(null, "splat")
	var shell := soft(mat("fff3dd", .35), "4a3626", .2)
	shell.cull_mode = BaseMaterial3D.CULL_DISABLED
	add(group(root, "egg"), egg_mesh(), shell, Vector3(0, .16, 0))
	var white := mat("e9e2bd", .08) # darker than the feathers of a white chicken
	white.albedo_color.a = .8
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var yolk := soft(mat("ffb400", .12), "6a3400", .3)
	var mess := group(root, "mess")
	var cap := sphere(.325, 40, 14)
	cap.is_hemisphere = true
	cap.height = .325
	add(mess, cap, white, Vector3(0, -.075, 0), Vector3(1, .47, 1))
	add(mess, ball, yolk, Vector3(.06, .06, .14), Vector3(.155, .085, .14), Vector3(.5, 0, -.2))
	add(mess, ball, flat("ffffff"), Vector3(.045, .135, .175), Vector3(.022, .012, .014), Vector3(.5, 0, 0))
	# Half of the shell sits there like a cap, with a broken edge.
	var half := lathe([Vector2(.001, .17), Vector2(.05, .16), Vector2(.09, .13), Vector2(.12, .08), Vector2(.135, .02)], 24)
	var hat := group(mess, "half", Vector3(-.08, .09, -.04))
	hat.rotation = Vector3(-.15, 0, .35)
	add(hat, half, shell)
	var teeth := []
	for i in 10:
		var a := TAU * i / 10
		teeth.append(place(Vector3(cos(a) * .131, .0, sin(a) * .131), Vector3(0, PI / 2 - a, PI), Vector3(1, 1 + .5 * (i % 3), 1)))
	var tooth := PrismMesh.new()
	tooth.size = Vector3(.083, .045, .008)
	add(hat, merge(tooth, teeth), shell)
	# Runs down the face; these grow from the top.
	var drips := group(mess, "drips", Vector3(0, -.06, 0))
	for d in [[.55, .17, white], [-.35, .12, white], [1.5, .2, white], [-1.35, .16, white], [2.7, .18, white], [.12, .1, yolk], [.8, .24, yolk], [-.75, .3, yolk]]:
		var out := Vector3(sin(d[0]), 0, cos(d[0])) * .305
		add(drips, ball, d[2], out + Vector3(0, -d[1] / 2, 0), Vector3(.045, d[1] * .7, .028), Vector3(0, d[0], 0))
	var shards := bits("shards", 16, .05, 1.2, 2.4, 70)
	var tones := Gradient.new()
	tones.colors = [Color("fff3dd"), Color("ffc21a")]
	shards.color_initial_ramp = tones
	shards.position.y = .1
	root.add_child(shards)
	save_scene(root, "models/splat")


# ---- the garden ----

## What a chicken can pick up. Each hangs in the air over a tile, about .5 high.
func bake_items() -> void:
	var gold := soft(textured(mat("ffb81f", .38), Vector2.ONE, "barbs_n", .8), "7a4a00", .5)
	gold.vertex_color_use_as_albedo = true
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	gold.emission_enabled = true
	gold.emission = Color("ff9a00")
	gold.emission_energy_multiplier = .28
	var root := group(null, "wings")
	for s: int in [-1, 1]:
		var wing := group(root, "wing%d" % (0 if s < 0 else 1), Vector3(s * .035, .02, 0))
		var feathers := []
		for row in 3: # long ones first, short ones over their roots
			for i in 7 - row:
				var k := i / (6.0 - row)
				var way := Vector3(s * lerpf(1.0, .35, k), lerpf(.75, -1.0, k), 0).normalized()
				feathers.append([Vector3(s * (.02 + .1 * (1 - k)), .07 - .1 * k, .012 * row), way, Vector3(0, 0, 1), lerpf(.4, .2, k) * (1 - .27 * row), .1, -.12, 1.0 - .08 * (i % 2)])
		add(wing, coat(feathers, .5), gold)
	save_scene(root, "models/wings")

	root = group(null, "shield")
	var knight := mat("ffffff", .4)
	knight.albedo_texture = tex["shield"]
	var plate: Node3D = load("res://tools/props/shield.glb").instantiate()
	add(root, plate.find_children("*", "MeshInstance3D", true, false)[0].mesh, knight, Vector3(0, -.29, 0), Vector3.ONE * .58)
	plate.free()
	save_scene(root, "models/shield")

	root = group(null, "corn")
	var grains := []
	for i in 13:
		var y := -.2 + i * .036
		var r := .108 * sqrt(1 - pow(maxf(0, y + .04) / .31, 2))
		for n in 11:
			var a := TAU * (n + .5 * (i % 2)) / 11
			grains.append(place(Vector3(cos(a) * r, y, sin(a) * r), Vector3(0, -a, 0), Vector3(.026, .021, .033)))
	var yellow := soft(mat("ffc928", .35), "8a5a00", .3)
	add(root, ball, yellow, Vector3(0, -.01, 0), Vector3(.1, .25, .1))
	add(root, merge(sphere(1, 8, 5), grains), yellow)
	var husk := []
	for i in 7:
		var a := TAU * i / 7
		var out := Vector3(cos(a), .25, sin(a)).normalized()
		husk.append([Vector3(cos(a) * .05, -.27, sin(a) * .05), Vector3(cos(a) * .35, 1, sin(a) * .35), out, .5 if i % 2 else .4, .24, -.3, 1.0 - .12 * (i % 2)])
	var leaf := foliage(soft(mat("5fae2e", .6), "2c5a10", .2))
	leaf.vertex_color_use_as_albedo = true
	add(root, coat(husk, .5), leaf)
	add(root, cylinder(.03, .022, .09, 8), mat("8fae4e", .7), Vector3(0, -.3, 0))
	save_scene(root, "models/corn")


const AREA := Rect2(-11, -14, 22, 22) ## the part of the lawn that ground.res covers

func bake_garden() -> void:
	var root := group(null, "garden")
	var dark := [[0, -5.5, 1.9]] # x, z and reach of what stands on the grass
	var stone := blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.3, .21, .25)) + .018 * sin(p.x * 13) * cos(p.z * 11), 16)
	var spots := []
	for p in around(30, .35):
		var size := randf_range(.35, 1)
		spots.append(place(p + Vector3(0, .13, 0), Vector3(randf() * .2, randf() * TAU, randf() * .2), Vector3.ONE * size))
		dark.append([p.x, p.z, size * .45])
	scatter(root, "stones", stone, textured(tinted(.85), Vector2(2, 1), "rock_n", 1.1, "grain"), spots, ["c4b9a2", "9da3a3", "d6c7a4", "aca698"])

	var tufts := []
	for p in around(900, .3):
		tufts.append(place(p + Vector3(0, .09, 0), Vector3(randf_range(-.1, .1), randf() * TAU, randf_range(-.1, .1)), Vector3.ONE * randf_range(.6, 1.25)))
	scatter(root, "grass", tuft(), soft(foliage(tinted(.9)), "3a5a10"), tufts, ["7ccb48", "8ad657", "6fbd3f"], false)
	var stems := []
	var flowers := []
	for i in 26: # they grow in groups
		var home: Vector3 = around(1, .7)[0]
		for n in randi_range(2, 5):
			var p := home + Vector3(randf_range(-.4, .4), 0, randf_range(-.4, .4))
			var tall := randf_range(.18, .34)
			stems.append(place(p + Vector3(0, .1 + tall / 2, 0), Vector3.ZERO, Vector3(1, tall, 1)))
			flowers.append(place(p + Vector3(0, .1 + tall, 0), Vector3(randf_range(.1, .7), randf_range(-.6, .6), randf_range(-.3, .3)), Vector3.ONE * randf_range(.8, 1.25)))
	add(root, merge(cylinder(.007, .01, 1, 5), stems), mat("4f8f35", .8))
	scatter(root, "flowers", daisy(), foliage(tinted(.7)), flowers, ["ffffff", "ff8fc0", "ffe25a", "b99bff"], false)
	scatter(root, "flower_hearts", sphere(.032, 8, 4), tinted(.6), flowers.map(func(t: Transform3D) -> Transform3D: return t.translated_local(Vector3(0, .012, 0))), ["f5a80c"], false)

	const GREENS := ["4fae3c", "66c246", "3f9c40", "7fd050"]
	var puffs := []
	var tones := []
	var trunks := []
	for t in [[-5.3, -6.6, 1.15, 0], [5.4, -6.9, 1.2, 2], [-2.4, -9.2, 1.3, 1], [2.9, -9.8, 1.4, 0], [-7.5, -3, 1.2, 2], [7.6, -3.4, 1.2, 1], [-7.6, -11, 1.5, 3], [7.4, -11, 1.5, 0], [0, -13, 1.6, 2]]:
		trunks.append(place(Vector3(t[0], .06, t[1]), Vector3(0, randf() * TAU, 0), Vector3.ONE * t[2]))
		dark.append([t[0], t[1], 1.7 * t[2]])
		for b in [[0, 2.1, 0, .95], [.75, 1.7, .25, .66], [-.75, 1.8, .2, .68], [.15, 1.5, .7, .6], [.35, 2.65, -.1, .6], [-.4, 2.6, .1, .55]]:
			puffs.append(place(Vector3(t[0] + b[0] * t[2], b[1] * t[2], t[1] + b[2] * t[2]), Vector3(0, randf() * TAU, 0), Vector3.ONE * b[3] * t[2]))
			tones.append(GREENS[(t[3] + int(b[1] > 1.9)) % 4])
	scatter(root, "crowns", bush(190), soft(foliage(tinted(.7)), "4a5a18"), puffs, tones, false) # ground.res has their shade
	puffs = []
	tones = []
	for t in [[-3.2, -5.6, .85, 1], [3.6, -5.7, .9, 0], [-5.6, -.5, .8, 2], [5.7, .3, .8, 3], [-5.2, 4.6, .9, 0], [5.3, 4.9, .9, 1], [-2.2, 6.4, .8, 3], [2.6, 6.6, .85, 2], [-1.75, -6.3, .8, 0], [1.8, -6.4, .85, 2]]:
		dark.append([t[0], t[1], 1.25 * t[2]])
		for b in [[0, .45, 0, .7], [.6, .3, .2, .48], [-.6, .32, .1, .5], [.1, .25, .5, .43]]:
			puffs.append(place(Vector3(t[0] + b[0] * t[2], b[1] * t[2], t[1] + b[2] * t[2]), Vector3(0, randf() * TAU, 0), Vector3.ONE * b[3] * t[2]))
			tones.append(GREENS[(t[3] + int(b[3] > .6)) % 4])
	scatter(root, "leaves", bush(220), soft(foliage(tinted(.7)), "4a5a18"), puffs, tones)
	add(root, merge(trunk(), trunks), textured(mat("8a5c3c", .95), Vector2(2, 1), "bark_n", 1.6, "bark"))
	bake_house(root)

	# What a farm leaves lying about.
	for p in [["barrel", Vector3(-1.62, .08, -4.75), .72, .4, .5], ["bucket", Vector3(-2.35, .08, -4.5), .42, 1.1, .32], ["crate", Vector3(2.25, .08, -4.75), .85, .35, .55], ["can", Vector3(1.55, .08, -4.35), .42, -.9, .28],
			["stump", Vector3(-4.25, .02, 3.1), .95, 0, .6], ["basket", Vector3(4.25, .08, 3.2), .62, .5, .4], ["barrel", Vector3(4.3, .08, -3.6), .7, 2, .5]]:
		prop(root, p[0], p[1], p[2], Vector3(0, p[3], 0))
		dark.append([p[1].x, p[1].z, p[4]])
	for a in [[-1.7, -4.7], [-1.52, -4.68], [-1.62, -4.86], [-1.6, -4.72], [-1.75, -4.84]]:
		prop(root, "apple", Vector3(a[0], .68 + (.07 if a[1] == -4.72 else 0.0), a[1]), .16, Vector3(randf(), randf() * TAU, 0))
	var eggs := []
	for i in 5:
		eggs.append(place(Vector3(4.25 + .14 * cos(i * 1.3), .19, 3.2 + .1 * sin(i * 1.3)), Vector3(1.3, i * 1.1, 0), Vector3.ONE * .6))
	add(root, merge(egg_mesh(), eggs), soft(mat("f6e3c8", .4), "4a3626", .2))
	bale(root, Vector3(-4.3, .08, -3.7), .5, .95)
	bale(root, Vector3(-4.25, .08, 4.6), 1.3)
	dark.append_array([[-4.3, -3.7, .75], [-4.25, 4.6, .8]])
	ground(dark)
	lawn(root, 0)
	save_scene(root, "models/garden")


## Where the lawn is dark under things (red), and where it is worn down to the earth (green).
func ground(dark: Array) -> void:
	var worn := noise(FastNoiseLite.TYPE_SIMPLEX, .035, 4)
	var image := Image.create_empty(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
	for y in PIXELS:
		for x in PIXELS:
			var p := AREA.position + Vector2(x + .5, y + .5) / PIXELS * AREA.size
			var light := 1.0
			for d in dark:
				light *= 1 - .62 * exp(-3 * pow(p.distance_to(Vector2(d[0], d[1])) / d[2], 2))
			var edge := maxf(absf(p.x), absf(p.y)) - HALF
			light *= lerpf(.5, 1, smoothstep(-.1, .45, edge))
			var n := worn.get_pixel(x, y).r - .5
			var path := absf(p.x + .12 * sin(p.y * 3)) - .34 if p.y < -3 and p.y > -5 else 9.0 # from the coop to the board
			image.set_pixel(x, y, Color(light, 1 - smoothstep(.0, .45, minf(edge * .8 - .05, path) + n * .9), 0))
	keep("ground", image)


## Beams of light that come down over the board from where the sun stands.
func bake_shafts() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in [[-3.4, -4.2, 1.1], [-1.6, -4.8, .7], [.4, -4.4, 1.5], [2.7, -4.9, .8], [-2.3, -2.2, .9], [1.6, -1.8, 1.2]]:
		var foot := Vector3(b[0], -.1, b[1])
		var top := foot + Vector3(-2.6, 6, 0)
		var wide := Vector3(b[2], 0, 0)
		for k: int in [0, 1, 2, 2, 1, 3]:
			st.set_color(Color(fposmod(b[0] * .37, 1), 0, 0))
			st.set_uv(Vector2(k % 2, 1 - k / 2))
			st.add_vertex([foot, foot + wide, top, top + wide * .7][k])
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shafts.gdshader")
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	store(mesh, "models/shafts.res")


# ---- the bosses, and where a match is celebrated ----

func bake_frog() -> void:
	var gold := mat("ffc02e", .28)
	gold.metallic = .55
	var crown := group(null, "crown")
	add(crown, cylinder(.17, .15, .1, 30), gold, Vector3(0, .05, 0))
	add(crown, torus(.155, .022, 30, 8), gold, Vector3(0, .015, 0))
	var points := []
	var pearls := []
	for i in 5:
		var a := TAU * i / 5 + PI / 2
		var out := Vector3(cos(a), 0, sin(a))
		points.append(place(out * .142 + Vector3(0, .15, 0), Vector3.ZERO, Vector3(1, 1, 1)))
		pearls.append(place(out * .142 + Vector3(0, .235, 0)))
	add(crown, merge(cylinder(.008, .062, .15, 10), points), gold)
	add(crown, merge(sphere(.028, 10, 6), pearls), mat("ff5147", .25))
	add(crown, ball, mat("ff5147", .2), Vector3(0, .055, .16), Vector3(.034, .034, .016))
	save_scene(crown, "models/crown")

	var skin := soft(textured(mat("8446dc", .42), Vector2(2, 2), "rock_n", .25), "2a0a4a", .25)
	var pale := soft(mat("ecd2ff", .6), "3a2040")
	var dark := mat("2b1145", .5)
	var body_mesh := blob(func(p: Vector3) -> float: return smin(smin(smin(
		ell(p, Vector3(0, -.03, 0), Vector3(.4, .25, .34)), ell(p, Vector3(0, .1, .06), Vector3(.33, .2, .29)), .12),
		ell(p, Vector3(-.19, .27, .08), Vector3(.12, .12, .11)), .07), ell(p, Vector3(.19, .27, .08), Vector3(.12, .12, .11)), .07))
	var root := group(null, "frog")
	root.scale = Vector3.ONE * 1.1
	var body := group(root, "body", Vector3(0, .27, 0))
	add(body, body_mesh, skin)
	add(body, ball, pale, Vector3(0, -.075, .1), Vector3(.29, .17, .25))
	add(body, ball, dark, Vector3(0, .075, .305), Vector3(.2, .014, .06)) # the mouth
	for s: int in [-1, 1]:
		add(body, ball, dark, Vector3(s * .2, .093, .28), Vector3(.022, .02, .03))
		add(body, ball, dark, Vector3(s * .04, .16, .345), Vector3(.012, .01, .01))
		var eye := group(body, "eye_l" if s < 0 else "eye_r", Vector3(s * .19, .285, .15))
		eye.rotation.y = s * .25
		add(eye, ball, mat("fff6d8", .15), Vector3.ZERO, Vector3(.092, .092, .06))
		add(eye, ball, mat("15191f", .1), Vector3(-s * .01, -.012, .045), Vector3(.045, .055, .025))
		add(eye, ball, flat("ffffff"), Vector3(.012, .012, .067), Vector3.ONE * .013)
		add(eye, ball, skin, Vector3(0, .062, .012), Vector3(.108, .052, .072), Vector3(.1, 0, s * .38)) # a cross brow
		add(body, ball, skin, Vector3(s * .33, -.12, -.06), Vector3(.13, .13, .2), Vector3(0, s * .5, 0))
		for toe in 3:
			add(body, ball, skin, Vector3(s * (.27 + toe * .06), -.225, .24 - toe * .035), Vector3(.032, .022, .07), Vector3(0, s * (.1 + toe * .35), 0))
	var top: Node3D = load("res://models/crown.scn").instantiate()
	top.position = Vector3(0, .3, .0)
	top.rotation.x = -.12
	body.add_child(top)
	save_scene(root, "models/frog")


## An angry eye under a slanted brow; `s` is its side.
func glare(parent: Node3D, s: int, at: Vector3, size: float, lid: Material) -> void:
	var eye := group(parent, "eye_l" if s < 0 else "eye_r", at)
	eye.rotation.y = s * .25
	eye.scale = Vector3.ONE * size
	add(eye, ball, mat("fff6d8", .15), Vector3.ZERO, Vector3(.092, .092, .06))
	add(eye, ball, mat("15191f", .1), Vector3(-s * .012, -.012, .045), Vector3(.045, .055, .025))
	add(eye, ball, flat("ffffff"), Vector3(.012, .012, .067), Vector3.ONE * .013)
	add(eye, ball, lid, Vector3(0, .062, .012), Vector3(.112, .052, .076), Vector3(.1, 0, s * .42))


func bake_bull() -> void:
	var skin := soft(textured(mat("a8442c", .5), Vector2(2, 2), "rock_n", .25), "3a0c06", .25)
	var mane := soft(textured(mat("5b2418", .8), Vector2(3, 2), "feathers_n", .5), "200804", .2)
	var pale := soft(mat("f3cfa6", .55), "4a2a14")
	var horn := mat("fff3da", .35)
	var dark := mat("2e1512", .5)
	var gold := mat("ffc02e", .28)
	gold.metallic = .55
	var root := group(null, "bull")
	root.scale = Vector3.ONE * 1.12
	var body := group(root, "body")
	add(body, blob(func(p: Vector3) -> float: return smin(ell(p, Vector3(0, 0, -.12), Vector3(.26, .23, .3)), ell(p, Vector3(0, .07, .08), Vector3(.3, .28, .25)), .12)), skin, Vector3(0, .36, 0))
	add(body, blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.25, .2, .2)) + .012 * sin(p.x * 34) * cos(p.y * 30)), mane, Vector3(0, .6, .05))
	var head := group(body, "head", Vector3(0, .53, .3))
	add(head, blob(func(p: Vector3) -> float: return smin(ell(p, Vector3(0, .03, 0), Vector3(.22, .19, .19)), ell(p, Vector3(0, -.08, .08), Vector3(.18, .13, .16)), .08)), skin)
	add(head, ball, pale, Vector3(0, -.1, .17), Vector3(.165, .115, .12))
	add(head, torus(.05, .013, 24, 8), gold, Vector3(0, -.165, .28), Vector3.ONE, Vector3(PI / 2 - .2, 0, 0))
	add(head, ball, mane, Vector3(0, .19, .06), Vector3(.11, .07, .1))
	for s: int in [-1, 1]:
		add(head, ball, dark, Vector3(s * .06, -.075, .278), Vector3(.026, .032, .02))
		glare(head, s, Vector3(s * .1, .065, .165), .8, skin)
		add(head, ball, skin, Vector3(s * .27, .04, -.02), Vector3(.09, .045, .05), Vector3(0, 0, s * -.3))
		var bones := []
		for i in 9: # a horn that bends up
			var k := i / 8.0
			bones.append(place(Vector3(s * (.17 + .17 * sin(k * 1.7)), .14 + .24 * k * k, .02 + .06 * k), Vector3.ZERO, Vector3.ONE * lerpf(1, .28, k)))
		add(head, merge(sphere(.058, 14, 8), bones), horn)
	for i in 4:
		var limb := group(body, "limb%d" % i, Vector3(.17 * (1 if i % 2 else -1), .24, .14 if i < 2 else -.24))
		add(limb, cylinder(.075, .062, .2, 14), skin, Vector3(0, -.1, 0))
		add(limb, cylinder(.07, .078, .07, 14), dark, Vector3(0, -.205, 0))
	add(body, cylinder(.014, .02, .3, 8), skin, Vector3(0, .42, -.46), Vector3.ONE, Vector3(-.5, 0, 0))
	add(body, ball, mane, Vector3(0, .3, -.54), Vector3(.045, .08, .045))
	save_scene(root, "models/bull")


func bake_mole() -> void:
	var fur := soft(textured(mat("6d5a66", .75), Vector2(4, 3), "feathers_n", .35), "241820", .35)
	var pink := soft(mat("ff9fa8", .45), "5a1c20", .2)
	var yellow := mat("ffc423", .35)
	var root := group(null, "mole")
	root.scale = Vector3.ONE * 1.12
	var earth := []
	for i in 14:
		var a := TAU * i / 14
		earth.append(place(Vector3(cos(a) * .31, .03, sin(a) * .31), Vector3(i, a, 0), Vector3.ONE * randf_range(.75, 1.15)))
	add(root, merge(sphere(.1, 10, 6), earth), textured(mat("7a4a2a", 1), Vector2(2, 2), "rock_n", 1.2, "grain"))
	var body := group(root, "body")
	add(body, blob(func(p: Vector3) -> float: return smin(ell(p, Vector3(0, -.06, 0), Vector3(.29, .3, .26)), ell(p, Vector3(0, .15, .03), Vector3(.24, .22, .22)), .1)), fur, Vector3(0, .32, 0))
	add(body, ball, soft(mat("d9c0b4", .8), "3a2a24"), Vector3(0, .24, .1), Vector3(.2, .2, .175))
	add(body, blob(func(p: Vector3) -> float: return cone(p, Vector3(0, 0, -.02), Vector3(0, .015, .13), .12, .055), 28), fur, Vector3(0, .47, .2))
	add(body, ball, pink, Vector3(0, .49, .385), Vector3(.062, .052, .045))
	for s: int in [-1, 1]:
		add(body, box(.042, .07, .02), mat("ffffff", .3), Vector3(s * .023, .375, .3), Vector3.ONE, Vector3(-.15, 0, 0))
		glare(body, s, Vector3(s * .115, .57, .185), .62, fur)
		var paw := group(body, "paw_l" if s < 0 else "paw_r", Vector3(s * .29, .27, .17))
		paw.rotation = Vector3(.2, s * -.2, s * -.5)
		add(paw, ball, pink, Vector3.ZERO, Vector3(.1, .085, .05))
		for c in 3:
			add(paw, cylinder(.006, .022, .1, 8), mat("fff3da", .35), Vector3((c - 1) * .055, .1, .01), Vector3.ONE, Vector3(.25, 0, (1 - c) * .3))
	var dome := sphere(.235, 32, 12)
	dome.is_hemisphere = true
	dome.height = .235
	var helmet := group(body, "helmet", Vector3(0, .645, -.03))
	helmet.rotation.x = -.24
	add(helmet, dome, yellow, Vector3.ZERO, Vector3(1, .85, 1))
	add(helmet, cylinder(.275, .275, .025, 36), yellow, Vector3(0, .0, .02))
	add(helmet, cylinder(.062, .055, .05, 20), mat("59616e", .4), Vector3(0, .115, .215), Vector3.ONE, Vector3(PI / 2 - .35, 0, 0))
	add(helmet, ball, flat("fffbd0"), Vector3(0, .123, .24), Vector3(.05, .05, .02), Vector3(-.35, 0, 0))
	save_scene(root, "models/mole")


func bake_crow() -> void:
	var coat := soft(textured(mat("353b63", .45), Vector2(3, 2), "feathers_n", .5), "0c1030", .45)
	var wing_mat := soft(textured(mat("262b4b", .45), Vector2(1, 1), "feathers_n", .7), "0c1030", .4)
	var beak := soft(mat("ffb21f", .35), "4a2202", .15)
	var red := soft(mat("e8413b", .8), "4a0a08", .2)
	var root := group(null, "crow")
	root.scale = Vector3.ONE * 1.5
	var body := group(root, "body")
	add(body, blob(func(p: Vector3) -> float: return smin(ell(p, Vector3(0, 0, 0), Vector3(.22, .24, .23)), cone(p, Vector3(0, -.02, -.1), Vector3(0, -.08, -.4), .13, .06), .1)), coat, Vector3(0, .3, 0))
	add(body, torus(.165, .045), red, Vector3(0, .47, .03), Vector3.ONE, Vector3(.15, 0, 0))
	add(body, ball, red, Vector3(.0, .4, .2), Vector3(.075, .085, .03), Vector3(-.2, 0, 0))
	var head := group(body, "head", Vector3(0, .62, .06))
	add(head, blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.21, .2, .2))), coat)
	add(head, blob(func(p: Vector3) -> float: return cone(p, Vector3(0, 0, -.02), Vector3(0, -.05, .2), .075, .014), 28), beak, Vector3(0, -.03, .2))
	for i in 3:
		add(head, ball, wing_mat, Vector3((i - 1) * .04, .21, -.04), Vector3(.022, .085, .03), Vector3(-.5, 0, (1 - i) * .45))
	for i: int in 2:
		var s := i * 2 - 1
		glare(head, s, Vector3(s * .095, .05, .145), .78, wing_mat)
		var limb := group(body, "limb%d" % (1 - i), Vector3(s * .19, .4, 0))
		add(limb, blob(func(p: Vector3) -> float: return smin(ell(p, Vector3(0, -.1, -.03), Vector3(.045, .17, .15)), cone(p, Vector3(0, -.14, -.08), Vector3(0, -.24, -.26), .06, .03), .08), 32), wing_mat, Vector3(s * .02, 0, 0), Vector3.ONE, Vector3(0, 0, s * .18))
		add(body, cylinder(.015, .015, .12, 8), beak, Vector3(s * .08, .05, .02))
		for t in [-.5, 0, .5]:
			add(body, cylinder(.01, .017, .1, 8), beak, Vector3(s * .08 + sin(t) * .045, .012, .02 + cos(t) * .045), Vector3.ONE, Vector3(PI / 2, t, 0))
	save_scene(root, "models/crow")

	root = group(null, "stone")
	add(root, blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.3, .25, .27)) + .02 * sin(p.x * 13) * cos(p.z * 11), 24), textured(mat("8f99a8", .8), Vector2(2, 1), "rock_n", 1.1, "grain"))
	save_scene(root, "models/stone")


func bake_stage() -> void:
	var root := group(null, "stage")
	lawn(root, 60)
	add(root, cylinder(2.5, 2.55, .06, 48), textured(mat("d9cdb2", .9), Vector2(9, 1), "rock_n", .7, "grain"), Vector3(0, .02, .1))

	var gold := mat("ffc02e", .3)
	gold.metallic = .5
	for p in [[-.95, .8, .56, mat("ff5a45", .55, "roof")], [1.2, .62, .26, mat("5fa8cf", .6)]]:
		var at := Vector3(p[0], .05, 0)
		add(root, cylinder(p[1] * .94, p[1], p[2], 48), p[3], at + Vector3(0, p[2] / 2, 0))
		add(root, cylinder(p[1] * .9, p[1] * .9, .02, 48), planked(mat("e0a566", .8), 1.2), at + Vector3(0, p[2] + .005, 0))
		add(root, torus(p[1] * .94, .04, 56, 10), gold, at + Vector3(0, p[2], 0))
		add(root, torus(p[1], .05, 56, 10), gold, at + Vector3(0, .02, 0))

	var wood := planked(mat("ffd9a0", .8, "wall"), .8, "paint")
	var cloth := mat("ff5a45", .8, "roof")
	var white := mat("fff8ea", .8)
	for s: int in [-1, 1]:
		add(root, box(3.6, 2.5, .2), wood, Vector3(s * 2.75, 1.25, -2.9))
		add(root, cylinder(.17, .2, 3.1, 14), textured(mat("e6dcc6", .85), Vector2(3, 1), "rock_n", 1, "grain"), Vector3(s * .98, 1.55, -2.75))
		add(root, ball, gold, Vector3(s * .98, 3.2, -2.75), Vector3.ONE * .17)
		var strips := [[], []]
		var ends := [[], []]
		for i in 8:
			var x: float = s * (1.35 + i * .4)
			strips[i % 2].append(place(Vector3(x, 2.42, -2.42), Vector3(.5, 0, 0)))
			ends[i % 2].append(place(Vector3(x, 2.12, -1.9), Vector3(PI / 2, 0, 0)))
		for i in 2:
			add(root, merge(box(.4, .05, 1.2), strips[i]), [cloth, white][i])
			add(root, merge(cylinder(.2, .2, .04, 20), ends[i]), [cloth, white][i])
	add(root, box(1.7, 1.75, .1), planked(mat("8a5a3c", .85), 1), Vector3(0, .88, -2.85))
	add(root, cylinder(.85, .85, .1, 40), planked(mat("8a5a3c", .85), 1), Vector3(0, 1.75, -2.85), Vector3.ONE, Vector3(PI / 2, 0, 0))
	add(root, torus(.85, .09, 48, 10), gold, Vector3(0, 1.75, -2.82), Vector3.ONE, Vector3(PI / 2, 0, 0))
	add(root, ball, gold, Vector3(.45, .95, -2.78), Vector3.ONE * .06)

	# Flags on two strings, high above.
	var flags := {"ff5a45": [], "ffce2e": [], "5fc3ea": [], "fff8ea": []}
	var string := []
	var flag := PrismMesh.new()
	flag.size = Vector3(.26, .34, .015)
	for line in [[Vector3(-4.4, 5.1, -2.4), Vector3(4.4, 4.7, -2.4)], [Vector3(-4.4, 4.0, -2.9), Vector3(4.4, 4.4, -2.9)]]:
		var before: Vector3 = line[0]
		for i in range(1, 23):
			var k := i / 22.0
			var here: Vector3 = line[0].lerp(line[1], k) - Vector3(0, 2.6 * k * (1 - k), 0)
			string.append(place((before + here) / 2, Vector3(0, 0, atan2(here.y - before.y, here.x - before.x)), Vector3(before.distance_to(here), 1, 1)))
			flags[flags.keys()[i % 4]].append(place(here - Vector3(0, .17, 0), Vector3(PI, 0, 0)))
			before = here
	for color in flags:
		add(root, merge(flag, flags[color]), soft(mat(color, .8), Color(color).darkened(.7).to_html(false)))
	add(root, merge(box(1, .02, .02), string), white)

	var puffs := []
	var tones := []
	var high := [[], []] # the trees behind: finer leaves, because they are larger
	for b in [[-3.4, .5, -1.7, .75], [-2.75, .35, -1.4, .5], [3.4, .5, -1.7, .75], [2.8, .35, -1.35, .5], [-2.6, .3, 1.5, .5], [-3.2, .4, 1.1, .6], [2.7, .3, 1.5, .5], [3.3, .4, 1.0, .6],
			[-4.2, 3.6, -5.2, 1.7], [-2.2, 4.3, -6, 1.8], [0, 4.0, -5.6, 1.7], [2.2, 4.4, -6, 1.8], [4.2, 3.6, -5.2, 1.7], [-3.2, 6, -7, 1.7], [-.9, 6.4, -7.4, 1.8], [1.5, 6.1, -7, 1.7], [3.7, 6, -7, 1.6]]:
		var into: Array = high if b[3] > 1 else [puffs, tones]
		into[0].append(place(Vector3(b[0], b[1], b[2]), Vector3(0, randf() * TAU, 0), Vector3.ONE * b[3]))
		into[1].append(["4fae3c", "66c246", "3f9c40"].pick_random())
	scatter(root, "crowns", bush(900), soft(foliage(tinted(.7)), "4a5a18"), high[0], high[1], false)
	scatter(root, "leaves", bush(220), soft(foliage(tinted(.7)), "4a5a18"), puffs, tones)
	var ring := []
	var blades := []
	var blooms := []
	for i in 26:
		var a := TAU * i / 26
		ring.append(place(Vector3(cos(a) * 2.6, .05, sin(a) * 2.6 + .1), Vector3(randf() * .2, randf() * TAU, 0), Vector3.ONE * randf_range(.45, .7)))
	while blades.size() < 330:
		var p := Vector3(randf_range(-4.5, 4.5), 0, randf_range(-2.2, 5.5))
		if p.length() > 2.85:
			blades.append(place(p, Vector3(randf_range(-.1, .1), randf() * TAU, randf_range(-.1, .1)), Vector3.ONE * randf_range(.4, .75)))
			if blades.size() % 9 == 0:
				blooms.append(place(p + Vector3(0, .16, 0), Vector3(randf() * .4, 0, 0), Vector3.ONE * randf_range(.7, 1)))
	scatter(root, "stones", blob(func(p: Vector3) -> float: return ell(p, Vector3.ZERO, Vector3(.3, .21, .25)) + .018 * sin(p.x * 13) * cos(p.z * 11), 16),
		textured(tinted(.8), Vector2(2, 1), "rock_n", 1.1, "grain"), ring, ["c4b9a2", "9da3a3", "d6c7a4"])
	scatter(root, "grass", tuft(), soft(foliage(tinted(.9)), "3a5a10"), blades, ["7ccb48", "8ad657"], false)
	scatter(root, "flowers", daisy(), foliage(tinted(.7)), blooms, ["ffffff", "ff8fc0", "ffe25a"], false)

	# Beams that turn behind the winner.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		for k in [[0, 0.0], [.09, 1.0], [-.09, 1.0]]:
			st.set_color(Color(1, .82, .3, .55 * (1 - k[1])))
			var a: float = TAU * i / 12 + k[0]
			st.add_vertex(Vector3(cos(a), sin(a), 0) * 1.9 * k[1])
	var glow := flat("ffffff")
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.disable_fog = true
	add(root, st.commit(), glow, Vector3(-.95, 1.2, -.75), Vector3.ONE, Vector3.ZERO, "beams").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var paper := BoxMesh.new()
	paper.size = Vector3(.1, .06, .004)
	paper.material = flat("ffffff")
	paper.material.vertex_color_use_as_albedo = true
	var rain := CPUParticles3D.new()
	rain.name = "confetti"
	rain.mesh = paper
	rain.emitting = false
	rain.amount = 90
	rain.lifetime = 5
	rain.preprocess = 1.6
	rain.position = Vector3(0, 4.6, .3)
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(2.6, .3, 1.2)
	rain.direction = Vector3.DOWN
	rain.spread = 40
	rain.gravity = Vector3(0, -.35, 0)
	rain.initial_velocity_min = .3
	rain.initial_velocity_max = .8
	rain.particle_flag_rotate_y = true
	rain.angular_velocity_min = -400
	rain.angular_velocity_max = 400
	rain.angle_max = 360
	rain.scale_amount_min = .7
	rain.scale_amount_max = 1.3
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = [0, .2, .4, .6, .8]
	colors.colors = [Color("ffce2e"), Color("ff5a45"), Color("5fc3ea"), Color("8fdc4e"), Color("ffffff")]
	rain.color_initial_ramp = colors
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rain)

	var crown: Node3D = load("res://models/crown.scn").instantiate()
	crown.name = "prize"
	root.add_child(crown)
	save_scene(root, "models/stage")


## n spots on the grass, at least d from the board.
func around(n: int, d: float) -> Array:
	var out := []
	while out.size() < n:
		var p := Vector3(randf_range(-9, 9), 0, randf_range(-13, 9))
		if maxf(absf(p.x), absf(p.z)) > HALF + d:
			out.append(p)
	return out


## A clump of pointed leaves round a dark heart. Their normals point away from the
## middle, so the whole clump is lit like one soft shape.
func bush(leaves: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heart := sphere(.8, 12, 6).get_mesh_arrays()
	for i: int in heart[Mesh.ARRAY_INDEX]:
		var p: Vector3 = heart[Mesh.ARRAY_VERTEX][i]
		st.set_color(Color.WHITE * lerpf(.22, .42, p.y / 1.6 + .5))
		st.set_normal(p.normalized())
		st.add_vertex(p)
	for i in leaves:
		var y := 1 - 2 * (i + .5) / leaves
		if y < -.75:
			continue # nobody sees it from below
		var out := Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y))
		var side := out.cross(Vector3(randf() - .5, randf() * .8 - 1.0, randf() - .5) * 1.4).normalized()
		var tip := side.cross(out).normalized() # hangs down a little, like shingles
		if tip.y > .2:
			tip = -tip
		var size := randf_range(.24, .36) * sqrt(200.0 / leaves)
		var deep := randf() # some sit further in and are darker
		var base := out * lerpf(.76, 1.0, deep) - tip * size * .5
		var shade := lerpf(.42, 1.0, y * .5 + .5) * lerpf(.6, 1.1, deep)
		var lift := randf_range(.1, .45) # the free end stands off
		var middle := base + (tip + out * lift) * size * .6
		var points := [base, middle + side * size * .34 + out * .03, base + (tip + out * lift * .5) * size * 1.35, middle - side * size * .34 + out * .03, middle - out * size * .07]
		for k: int in [0, 1, 4, 1, 2, 4, 2, 3, 4, 3, 0, 4]: # folded along the middle
			st.set_color(Color.WHITE * shade * [.6, 1.0, 1.12, .9, .82][k])
			st.set_normal((out + side * [0, .5, 0, -.5, 0][k] + tip * [-.2, 0, .3, 0, 0][k]).normalized())
			st.add_vertex(points[k])
	return st.commit()


## Seven bent blades that spread from one root, dark at the bottom.
func tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := i * 2.39996
		var way := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-way.z, 0, way.x) * randf_range(.018, .028)
		var tall := randf_range(.2, .36)
		var root := way * randf_range(.0, .07)
		var bend := randf_range(.05, .16)
		var points := [root - side, root + side, root + way * bend * .35 + Vector3.UP * tall * .6 - side * .75, root + way * bend * .35 + Vector3.UP * tall * .6 + side * .75, root + way * bend + Vector3.UP * tall]
		for k: int in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			st.set_color(Color.WHITE * lerpf(.42, 1.12, points[k].y / tall))
			st.set_normal((Vector3.UP + way * .3).normalized())
			st.add_vertex(points[k])
	return st.commit()


## Nine petals round the middle.
func daisy() -> ArrayMesh:
	var petals := []
	for i in 9:
		var way := Vector3(sin(TAU * i / 9), 0, cos(TAU * i / 9))
		petals.append([way * .018, way, Vector3.UP, .085, .05, .1, randf_range(.92, 1.05)])
	return coat(petals)


## Wider at the root, a little crooked, with two branches into the crown.
func trunk() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.append_from(lathe([Vector2(.42, -.05), Vector2(.27, .12), Vector2(.2, .5), Vector2(.17, 1.0), Vector2(.14, 1.6)], 14), 0, Transform3D())
	for s: int in [-1, 1]:
		st.append_from(cylinder(.05, .1, .9, 8), 0, place(Vector3(s * .3, 1.35, .08), Vector3(.15, 0, -s * .75)))
	return laid(st.commit())


## Texture coordinates round the Y axis, for turned shapes.
func laid(mesh: ArrayMesh) -> ArrayMesh:
	var parts := mesh.surface_get_arrays(0)
	var uv := PackedVector2Array()
	for p: Vector3 in parts[Mesh.ARRAY_VERTEX]:
		uv.append(Vector2(absf(atan2(p.x, p.z)) / PI, -p.y * .6))
	parts[Mesh.ARRAY_TEX_UV] = uv
	parts[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(parts)
	st.generate_tangents()
	return st.commit()


func foliage(m: StandardMaterial3D) -> StandardMaterial3D:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.metallic_specular = .05 # no white sheen on leaves
	return m


## `off` picks another part of the lawn: the shader darkens the one under the board.
func lawn(root: Node3D, off: float) -> void:
	var field := PlaneMesh.new()
	field.size = Vector2(60, 60)
	field.center_offset = Vector3(off, 0, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/grass.gdshader")
	for part in [["grain", tex.grain], ["blades", tex.grass], ["bumps", tex.grass_n], ["ground", tex.ground], ["area", Vector4(AREA.position.x, AREA.position.y, AREA.size.x, AREA.size.y)]]:
		m.set_shader_parameter(part[0], part[1])
	add(root, field, m, Vector3(-off, 0 if off else .1, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The coop: painted boards on four legs, with a ramp and straw in the door.
func bake_house(root: Node3D) -> void:
	var h := group(root, "house", Vector3(0, .1, -5.5))
	h.scale = Vector3.ONE * 1.16
	var paint := planked(mat("ffd9a0", .75, "wall"), 1.0, "paint")
	var trim := planked(mat("fff6e6", .7), 1.3, "wood")
	var wood := planked(mat("a8703f", .85), 1.1)
	var dark := mat("2c1810", 1)
	const LOW := .22 # the floor
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			add(h, box(.11, 1.26, .11), trim, Vector3(x * .75, .6, z * .5))
	add(h, box(1.62, .07, 1.12), wood, Vector3(0, LOW, 0))
	add(h, box(1.5, .98, 1), paint, Vector3(0, LOW + .49, 0))
	var gable := PrismMesh.new()
	gable.size = Vector3(1.5, .66, 1)
	add(h, gable, paint, Vector3(0, LOW + 1.31, 0))
	for s: int in [-1, 1]:
		add(h, box(1.24, .07, 1.44), shingled(mat("e03a30", .7, "roof")), Vector3(s * .44, LOW + 1.31, .03), Vector3.ONE, Vector3(0, 0, -s * .72))
		add(h, box(1.26, .1, .06), trim, Vector3(s * .455, LOW + 1.27, .76), Vector3.ONE, Vector3(0, 0, -s * .72)) # along the edge of the roof
	add(h, cylinder(.05, .05, 1.5, 10), trim, Vector3(0, LOW + 1.71, .03), Vector3.ONE, Vector3(PI / 2, 0, 0))
	# The door with a round top, its frame, and straw that spills out.
	add(h, box(.52, .4, .02), dark, Vector3(0, LOW + .23, .5))
	add(h, cylinder(.26, .26, .02, 24), dark, Vector3(0, LOW + .43, .5), Vector3.ONE, Vector3(PI / 2, 0, 0))
	for s: int in [-1, 1]:
		add(h, box(.07, .42, .06), trim, Vector3(s * .29, LOW + .23, .52))
	var arch := []
	for i in 7:
		var a := PI * i / 6
		arch.append(place(Vector3(cos(a) * .29, LOW + .43 + sin(a) * .29, .52), Vector3(0, 0, a)))
	add(h, merge(box(.07, .17, .06), arch), trim)
	var wisps := []
	for i in 40:
		wisps.append(place(Vector3(randf_range(-.24, .24), LOW + randf_range(.03, .1), randf_range(.42, .66)), Vector3(randf_range(1, 2.2), randf_range(-1, 1), randf_range(-1, 1))))
	add(h, merge(cylinder(.005, .008, .22, 4), wisps), mat("e2b354", .95))
	# Windows with crossed bars: a round one above, two beside the door.
	var glass := mat("8fd0e6", .12)
	add(h, cylinder(.13, .13, .02, 24), glass, Vector3(0, LOW + 1.2, .5), Vector3.ONE, Vector3(PI / 2, 0, 0))
	add(h, torus(.14, .032, 28, 10), trim, Vector3(0, LOW + 1.2, .51), Vector3.ONE, Vector3(PI / 2, 0, 0))
	var bars := [place(Vector3(0, LOW + 1.2, .515), Vector3.ZERO, Vector3(.13, 1, 1)), place(Vector3(0, LOW + 1.2, .515), Vector3(0, 0, PI / 2), Vector3(.13, 1, 1))]
	for s: int in [-1, 1]:
		var x := s * .53
		add(h, box(.2, .24, .02), glass, Vector3(x, LOW + .57, .5))
		for k: int in [-1, 1]:
			bars.append(place(Vector3(x, LOW + .57 + k * .13, .515), Vector3.ZERO, Vector3(.14, 2, 1)))
			bars.append(place(Vector3(x + k * .11, LOW + .57, .515), Vector3(0, 0, PI / 2), Vector3(.14, 2, 1)))
		bars.append(place(Vector3(x, LOW + .57, .515), Vector3.ZERO, Vector3(.12, 1, 1)))
		bars.append(place(Vector3(x, LOW + .57, .515), Vector3(0, 0, PI / 2), Vector3(.13, 1, 1)))
	add(h, merge(box(2, .02, .035), bars), trim)
	# The ramp.
	add(h, box(.56, .05, 1.0), wood, Vector3(0, LOW / 2 + .01, .98), Vector3.ONE, Vector3(.21, 0, 0))
	var steps := []
	for i in 5:
		steps.append(place(Vector3(0, LOW - .005 - i * .037, .62 + i * .18), Vector3(.21, 0, 0)))
	add(h, merge(box(.56, .035, .045), steps), trim)
	prop(root, "ladder", Vector3(1.32, .1, -5.0), 1.35, Vector3(-.2, .5, 0))

	# A fence on both sides of the house and along the sides of the garden.
	var posts := []
	var rails := []
	for run in [[Vector3(-4.7, 0, -4.7), Vector3(-1.6, 0, -5.4)], [Vector3(4.7, 0, -4.7), Vector3(1.6, 0, -5.4)], [Vector3(-4.75, 0, -4.7), Vector3(-4.85, 0, 1)], [Vector3(4.75, 0, -4.7), Vector3(4.85, 0, 1)]]:
		var along: Vector3 = run[1] - run[0]
		var parts := roundi(along.length() / .8)
		for i in parts + 1:
			posts.append(place(run[0] + along * i / parts + Vector3(0, .4, 0), Vector3(randf_range(-.06, .06), atan2(along.x, along.z), randf_range(-.06, .06))))
		for i in parts:
			for y in [.32, .58]:
				rails.append(place(run[0] + along * (i + .5) / parts + Vector3(0, y, 0), Vector3(randf_range(-.04, .04), atan2(along.x, along.z), 0), Vector3(1, 1, along.length() / parts)))
	add(root, merge(lathe([Vector2(.075, -.38), Vector2(.07, .27), Vector2(.05, .33), Vector2(.0, .35)], 9), posts), planked(mat("a9713f", .9), 1.1))
	add(root, merge(box(.05, .1, 1.06), rails), planked(mat("bd8650", .9), .9))


## Boxes have no useful texture coordinates, so these are laid on from three sides.
func planked(m: StandardMaterial3D, repeat: float, kind := "plank") -> StandardMaterial3D:
	textured(m, Vector2.ONE, kind + "_n", 1, kind)
	m.uv1_scale = Vector3.ONE * repeat
	m.uv1_triplanar = true
	return m


func shingled(m: StandardMaterial3D) -> StandardMaterial3D:
	textured(m, Vector2.ONE, "shingles_n", 1.5, "shingles")
	m.uv1_scale = Vector3.ONE * .55
	m.uv1_triplanar = true
	return m
