extends "shots.gd"
## The website's pictures: the game's own farm, seen by other cameras.
## env: OUT folder, SCENES comma list, ORDEK_FRESH=1. Run by store/web.sh.

const Props := preload("props.gd")
const RED := {"color": "white", "neck": "scarf_red", "face": "angry"}
const SPRITE := 320
const FLOCK := [{"chicken": "chick", "color": "white"}, {"chicken": "punk", "color": "mint", "neck": "bell", "face": "angry"}, {"color": "caramel", "hat": "pirate", "neck": "scarf_red", "face": "cool"},
	{"color": "white", "hat": "crown", "neck": "flag_tr", "face": "happy"}, {"chicken": "silkie", "color": "lilac", "hat": "wizard", "neck": "stars", "face": "wink"},
	{"chicken": "rooster", "color": "orange", "hat": "viking", "neck": "medal"}, {"chicken": "turkey", "neck": "bowtie", "face": "wow"}]
const BLUE := {"color": "sky", "hat": "straw", "neck": "scarf_blue"}


func bird(on: Dictionary, at: Vector3, yaw := 0.0, anim := "idle", second := .2) -> Chicken:
	var c := Chicken.new()
	main.add_child(c)
	c.wear(on)
	pose(c, at, yaw, anim, second)
	return c


func pose(c: Chicken, at: Vector3, yaw: float, anim: String, second: float) -> void:
	c.set_process(false)
	c._stars.hide()
	c.position = at + Vector3.UP * Chicken.REST
	c.rotation.y = yaw
	c._anim.play(anim, 0)
	c._anim.seek(second, true)
	c._anim.pause()


func look(size: Vector2i, from: Vector3, to: Vector3, fov: float, shift := Vector2.ZERO) -> void:
	root.size = size
	main.set_process(false)
	main.camera.fov = fov
	main.camera.transform = Transform3D(Basis.looking_at(to - from), from)
	main.camera.h_offset = shift.x
	main.camera.v_offset = shift.y


## Every corner of a tile on the picture, in thousandths of its width and height: row by row, 7 × 7.
func corners(called: String) -> void:
	var out := []
	for i in 49:
		var p: Vector2 = main.camera.unproject_position(Vector3(i % 7 - 3, .06, i / 7 - 3)) / root.get_visible_rect().size * 1000
		out.append([snappedf(p.x, .1), snappedf(p.y, .1)])
	FileAccess.open("%s/%s.json" % [OS.get_environment("OUT"), called], FileAccess.WRITE).store_string(JSON.stringify(out))


func empty(straw := []) -> void:
	snap({"blocked": straw, "bales": straw, "pos": [26, 9]})
	main.board.mark(0, 0, PackedInt32Array())
	for c in main.chickens:
		c.hide()
	main._you.hide()
	main.get_node("Panels").hide()
	main.get_node("Vignette").hide()
	main.get_node("Shafts").hide()
	var sky: ProceduralSkyMaterial = main.get_node("Air").environment.sky.sky_material # the page goes on in this colour
	sky.sky_top_color = Look.color("sky")
	sky.sky_horizon_color = Look.color("sky")


func take(called: String) -> void:
	await secs(2.5)
	main.board.mark(0, 0, PackedInt32Array())
	RenderingServer.render_loop_enabled = true
	await save(called)
	RenderingServer.render_loop_enabled = false
	print(called)


func run() -> void:
	await process_frame
	online = root.get_node("Online")
	seed(7)
	online.token = "x"
	online.profile = {"username": "Pamuk", "name": "Pamuk", "loadout": Chicken.outfit({"theme": "sun"}), "owned": [], "rank": {"league": "gold", "points": 65, "goal": 100}, "played": 48, "won": 29, "place": 7, "crumbs": 420, "pearls": 35}
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	root.scaling_3d_scale = 1
	RenderingServer.render_loop_enabled = false
	menu = main.menu
	vs = main.versus
	var scenes := {
		"day": func():
			empty()
			look(Vector2i(2400, 1300), Vector3(0, 7.6, 10.6), Vector3(0, .5, -.4), 40, Vector2(-2.5, .75))
			corners("day")
			await take("day")
			look(Vector2i(1000, 1800), Vector3(0, 9, 11.2), Vector3(0, 0, 0), 56, Vector2(0, 1.3))
			corners("day_tall")
			await take("day_tall"),
		"night": func():
			dress("night")
			empty()
			var all := []
			for k in ["mole", "bull", "frog", "crow"]:
				all.append(load("res://models/%s.scn" % k).instantiate())
				main.add_child(all[-1])
			Props.horns(all[1].find_child("head", true, false))
			for i in 4:
				all[i].position = Vector3(i * 1.5 - 2.25, .06, .3)
				all[i].rotation.y = (1.5 - i) * .12
			look(Vector2i(2400, 1100), Vector3(0, 1.5, 8.6), Vector3(0, 1.2, 0), 26)
			await take("night")
			for i in 4:
				all[i].position = Vector3(i % 2 * 1.7 - .85, .06, i / 2 * 2.3 - .6)
			look(Vector2i(1000, 1100), Vector3(0, 4.2, 9), Vector3(0, .75, 0), 29)
			await take("night_tall"),
		"lotus": func():
			dress("lotus")
			empty()
			var all := []
			for on: Dictionary in FLOCK:
				all.append(bird(on, Vector3.ZERO))
			for i in 7:
				all[i].position = Vector3((i - 3) * .98, Chicken.REST, absf(i - 3) * -.2 + 1)
				all[i].rotation.y = (3 - i) * .1
			look(Vector2i(2400, 1100), Vector3(0, 1.4, 9.2), Vector3(0, 1.15, 0), 26)
			await take("lotus")
			for i in 7: # four in front of three
				var back := i % 2
				all[i].position = Vector3((i - 3) * .52, Chicken.REST, 1.6 - 2.4 * back)
			look(Vector2i(1000, 1100), Vector3(0, 3.9, 9.6), Vector3(0, .8, 0), 28)
			await take("lotus_tall"),
		"stage": func():
			empty()
			main.set_stage(true)
			var nobody: Array[String] = ["", ""]
			main.stage.open(main.chickens, 0, nobody, true)
			pose(main.chickens[0], Stage.WINNER, .2, "win", .05)
			pose(main.chickens[1], Stage.LOSER, -.35, "sad", .5)
			for c in main.chickens:
				c.show()
			look(Vector2i(2400, 1100), Vector3(.1, 1.9, 8.5), Vector3(.1, 1.35, 0), 30, Vector2(-2.75, 0))
			await take("stage")
			look(Vector2i(1000, 1100), Vector3(.1, 1.9, 9), Vector3(.1, 1.4, 0), 27)
			await take("stage_tall"),
		"sprites": sprites,
	}
	for s in OS.get_environment("SCENES").split(","):
		await scenes[s].call()
	print("DONE")
	quit()


## The two chickens turned eight ways, standing and flying, and what lies on the tiles.
## Every picture is 2.4 × 2.4 tiles with the middle of the tile at half its width and 71% of its height.
func sprites() -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(SPRITE, SPRITE) * 2
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	Props.light(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.4
	camera.rotation_degrees.x = -35
	camera.position = Vector3(0, .06, 0) + camera.basis.y * .5 + camera.basis.z * 6
	view.add_child(camera)
	RenderingServer.render_loop_enabled = true
	for b in 2:
		var c := Chicken.new()
		view.add_child(c)
		c.wear([RED, BLUE][b])
		var sheet := Image.create_empty(SPRITE * 8, SPRITE * 2, false, Image.FORMAT_RGBA8)
		for row in 2:
			for turn in 8:
				pose(c, Vector3.ZERO, turn * PI / 4, ["idle", "fly"][row], [.2, .45][row])
				sheet.blit_rect(await photo(view), Rect2i(0, 0, SPRITE, SPRITE), Vector2i(turn, row) * SPRITE)
		sheet.save_png("%s/%s.png" % [OS.get_environment("OUT"), ["red", "blue"][b]])
		c.free()
	for k in ["egg", "bale"]:
		var it: Node3D = load("res://models/%s.scn" % k).instantiate()
		view.add_child(it)
		it.position.y = .06
		it.rotation.y = .6
		if k == "egg":
			it.scale *= Board.EGG
		(await photo(view)).save_png("%s/%s.png" % [OS.get_environment("OUT"), k])
		it.free()
	print("sprites")


func photo(view: SubViewport) -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SPRITE, SPRITE, Image.INTERPOLATE_LANCZOS)
	return image
