extends SceneTree
## xvfb-run godot --path app -s tools/cover.gd
## Draws the picture of the first screen, icons/boot.png: the farm with two
## chickens under the name of the game. The phone shows it before the engine
## runs, then Godot, then boot.tscn with a bar over it, so the change is not seen.

const SIZE := Vector2i(720, 1560)


func _initialize() -> void:
	draw()


func draw() -> void:
	OS.set_environment("ORDEK_FRESH", "1")
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await main.prepare(func() -> void: pass)
	var view := SubViewport.new()
	view.size = SIZE
	view.world_3d = root.world_3d
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.fov = 42
	view.add_child(camera)
	camera.look_at_from_position(Vector3(.06, 1.8, 5.6), Vector3(.06, .9, 0))
	main.chickens[0].wear({"neck": "scarf_red"})
	main.chickens[1].wear(main.BOT)
	main.chickens[1].show()
	for i in 2:
		main.chickens[i].stand([Vector3(-.42, 0, .75), Vector3(.55, 0, -.45)][i])
		main.chickens[i].facing = [.35, -.45][i]
		main.chickens[i].rotation.y = main.chickens[i].facing
	var logo := TextureRect.new()
	logo.texture = load("res://icons/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(80, 170)
	logo.size = Vector2(560, 330)
	view.add_child(logo)
	for i in 8:
		await process_frame
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png("res://icons/boot.png")
	quit()
