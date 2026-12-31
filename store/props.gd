extends SceneTree
## Chickens, bosses and items on nothing, for the store pictures; run by build.py.
## env: OUT folder, ORDEK_FRESH=1. Writes <name>.png, cut to what is drawn.

const SIZE := 2048
const VIEWS := { # name: what, yaw, then for a chicken its animation and the second in it
	"hero": [{"color": "white", "hat": "none", "neck": "scarf_red", "face": "angry"}, .5, "fly", .45],
	"bully": [{"color": "white", "hat": "none", "neck": "scarf_red", "face": "angry"}, -.35, "idle", .2],
	"rival": [{"color": "sky", "hat": "straw", "neck": "scarf_blue", "face": "wow"}, -.45, "idle", .2],
	"pirate": [{"color": "caramel", "hat": "pirate", "neck": "scarf_red", "face": "cool"}, .4, "idle", .2],
	"viking": [{"chicken": "rooster", "color": "orange", "hat": "viking", "neck": "medal", "face": "happy"}, -.35, "idle", .2],
	"wizard": [{"chicken": "silkie", "color": "lilac", "hat": "wizard", "neck": "stars", "face": "wink"}, .25, "idle", .2],
	"punk": [{"chicken": "punk", "color": "mint", "neck": "bell", "face": "angry"}, .4, "idle", .2],
	"champion": [{"color": "white", "hat": "crown", "neck": "medal", "face": "happy"}, .2, "win", .05],
	"bull": ["bull", .55], "frog": ["frog", -.35],
	"corn": ["corn", .3], "wings": ["wings", 0], "shield": ["shield", .35], "egg": ["egg", .3], "bale": ["bale", .6], "crown": ["crown", .2],
}


func _initialize() -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(SIZE, SIZE)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	light(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees.x = -8
	view.add_child(camera)
	for called: String in VIEWS:
		var v: Array = VIEWS[called]
		var model: Node3D
		if v[0] is String:
			model = load("res://models/%s.scn" % v[0]).instantiate()
			view.add_child(model)
			model.rotation.y = v[1]
			if called == "bull":
				horns(model.find_child("head", true, false))
		else:
			model = Chicken.new()
			view.add_child(model)
			model.wear(v[0])
			model.set_process(false) # keeps its expression and yaw
			model.rotation.y = v[1]
			model._anim.play(v[2], 0)
			model._anim.seek(v[3], true)
			model._anim.pause()
			if called == "hero":
				model.hold(true, 0)
				for i in 2:
					model._wings.get_child(i).rotation.y = (1 - 2 * i) * .45
		camera.size = 5
		camera.position = camera.basis.z * 6
		for i in 3:
			await process_frame
		# Moves close, so that the model fills the picture.
		var used := view.get_texture().get_image().get_used_rect()
		var off := (Vector2(used.get_center()) - Vector2.ONE * SIZE / 2) * 5 / SIZE
		camera.position += camera.basis.x * off.x - camera.basis.y * off.y
		camera.size = 5.0 * maxi(used.size.x, used.size.y) / SIZE * 1.04
		for i in 3:
			await process_frame
		var image := view.get_texture().get_image()
		image = image.get_region(image.get_used_rect())
		image.save_png("%s/%s.png" % [OS.get_environment("OUT"), called])
		model.free()
	print("DONE")
	quit()


static func light(view: SubViewport) -> void:
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(.85, .93, 1)
	air.environment.ambient_light_energy = .9
	view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -15, 0)
	sun.light_energy = .9
	view.add_child(sun)


## Up close the bull's horns are a row of beads (bake_bull in app/tools/bake.gd): more beads on the same curve make them smooth.
static func horns(head: Node3D) -> void:
	var ivory := StandardMaterial3D.new()
	ivory.albedo_color = Color("fff3da")
	ivory.roughness = .35
	var bead := SphereMesh.new()
	bead.radius = .058
	bead.height = .116
	bead.material = ivory
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = bead
	row.instance_count = 322
	for i in 322:
		var s := 1 if i % 2 else -1
		var k := (i >> 1) / 160.0
		row.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(1.02, .29, k)), Vector3(s * (.17 + .17 * sin(k * 1.7)), .14 + .24 * k * k, .02 + .06 * k)))
	var both := MultiMeshInstance3D.new()
	both.multimesh = row
	head.add_child(both)
