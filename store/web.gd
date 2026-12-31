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


func take(called: String, cut := false) -> void:
	await secs(1.5)
	RenderingServer.render_loop_enabled = true
	await save(called)
	if cut:
		var path := "%s/%s.png" % [OS.get_environment("OUT"), called]
		var image := Image.load_from_file(path)
		image.get_region(image.get_used_rect()).save_png(path)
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
		"hero": func(): # the white one lands on the blue one; the words go on their left, on phones above them
			empty()
			var red := bird(RED, Vector3(.35, 1.25, 1.2), .75, "fly", .45)
			var blue := bird(BLUE.merged({"face": "wow"}), Vector3(2.35, 0, 1.2), -.55)
			look(Vector2i(3200, 1280), Vector3(0, 1.5, 8.6), Vector3(0, 1.45, 0), 29)
			await take("hero")
			red.position = Vector3(-.75, .75, 1.2)
			blue.position = Vector3(.8, Chicken.REST, 1.2)
			look(Vector2i(1000, 1900), Vector3(0, 1.6, 8.6), Vector3(0, 2.2, 0), 44)
			await take("hero_tall"),
		"board": func():
			snap({"pos": [20, 23], "blocked": [1, 34, 16, 19, 3, 9, 10, 8, 13, 26, 27, 33, 31]})
			await secs(2.5)
			bare()
			main.board.show()
			look(Vector2i(2000, 1700), Vector3(0, 9.4, 9.8), Vector3(0, 0, .1), 34)
			await take("board", true),
		"night": func():
			dress("night")
			empty()
			main.board.hide()
			look(Vector2i(3200, 1100), Vector3(0, 1.5, 8.6), Vector3(0, 1.9, 0), 26)
			await take("night"),
		"lotus": func():
			dress("lotus")
			empty()
			main.board.hide()
			look(Vector2i(3200, 1100), Vector3(0, 1.5, 8.6), Vector3(0, 1.9, 0), 26)
			await take("lotus"),
		"cast": func():
			empty()
			bare()
			look(Vector2i(1100, 1100), Vector3(0, 1.0, 8), Vector3(0, .75, 0), 16)
			for k in ["mole", "bull", "frog", "crow"]:
				var m: Node3D = load("res://models/%s.scn" % k).instantiate()
				main.add_child(m)
				if k == "bull":
					Props.horns(m.find_child("head", true, false))
				m.rotation.y = .25
				await take(k, true)
				m.free()
			for i in FLOCK.size():
				var c := bird(FLOCK[i], Vector3.ZERO, (3 - i) * .1)
				await take("bird%d" % i, true)
				c.free()
			var champion := bird(RED.merged({"hat": "crown", "face": "happy"}, true), Vector3.ZERO, .3, "win", .05)
			await take("winner", true)
			champion.free()
			var loser := bird(BLUE, Vector3.ZERO, -.35, "sad", .5)
			loser.egg(0)
			await take("loser", true),
	}
	for s in OS.get_environment("SCENES").split(","):
		await scenes[s].call()
	print("DONE")
	quit()


## Only what stands on the board, with nothing behind it.
func bare() -> void:
	for n in ["Garden", "Extra", "Board", "Shafts", "Motes", "Panels", "Vignette"]:
		main.get_node(n).hide()
	main._you.hide()
	var air: Environment = main.get_node("Air").environment
	air.background_mode = Environment.BG_CLEAR_COLOR
	air.glow_enabled = false
	air.fog_enabled = false
	root.transparent_bg = true
