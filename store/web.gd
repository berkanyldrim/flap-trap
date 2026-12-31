extends "shots.gd"
## The website's pictures: the game's own farm, seen by other cameras.
## env: OUT folder, SCENES comma list, ORDEK_FRESH=1. Run by store/web.sh.

const Props := preload("props.gd")
const RED := {"color": "white", "neck": "scarf_red", "face": "angry"}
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
		"hero": func(): # the white one lands on the blue one; the words go between them
			empty()
			var red := bird(RED, Vector3.ZERO, .75, "fly", .45)
			var blue := bird(BLUE.merged({"face": "wow"}), Vector3.ZERO, -.55)
			red.position = Vector3(-2.15, 1.0, 1.2)
			blue.position = Vector3(2.2, Chicken.REST, 1.2)
			look(Vector2i(2400, 1350), Vector3(0, 1.5, 8.6), Vector3(0, 1.75, 0), 32)
			await take("hero")
			red.position = Vector3(-.75, .75, 1.2)
			blue.position = Vector3(.8, Chicken.REST, 1.2)
			look(Vector2i(1000, 1900), Vector3(0, 1.6, 8.6), Vector3(0, 2.2, 0), 44)
			await take("hero_tall"),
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
	}
	for s in OS.get_environment("SCENES").split(","):
		await scenes[s].call()
	print("DONE")
	quit()

