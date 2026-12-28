extends SceneTree
## xvfb-run godot --path app -s tools/portraits.gd
## Draws the small pictures of the bosses and the items, icons/{boss,item}_*.png.

const VIEWS := { # file: model, yaw
	"boss_frog": ["frog", .25], "boss_bull": ["bull", .5], "boss_mole": ["mole", .2], "boss_crow": ["crow", .35],
	"item_wings": ["wings", 0], "item_shield": ["shield", .3], "item_corn": ["corn", .2],
}


func _initialize() -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(512, 512)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	air.environment.ambient_light_energy = .9
	view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -20, 0)
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees.x = -8
	view.add_child(camera)
	for file: String in VIEWS:
		var v: Array = VIEWS[file]
		var model: Node3D = load("res://models/%s.scn" % v[0]).instantiate()
		model.rotation.y = v[1]
		view.add_child(model)
		camera.size = 4
		camera.position = camera.basis.z * 5
		for i in 4:
			await process_frame
		# The picture is cut to what is drawn, and made square.
		var image := view.get_texture().get_image()
		var used := image.get_used_rect()
		camera.size = 4.0 * maxi(used.size.x, used.size.y) / 512 * 1.04
		var off := (Vector2(used.get_center()) - Vector2(256, 256)) * 4 / 512
		camera.position += camera.basis.x * off.x - camera.basis.y * off.y
		for i in 4:
			await process_frame
		image = view.get_texture().get_image()
		image.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		image.save_png("res://icons/%s.png" % file)
		model.free()
	quit()
