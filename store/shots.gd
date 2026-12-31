extends SceneTree
## The real game screens for the store pictures; run by build.py.
## env: OUT folder, SCENES comma list, ORDEK_FRESH=1. Writes <scene>_tr.png and <scene>_en.png.
## The app itself is only in Turkish: for _en the words on the screen are exchanged with EN just for the picture.

const EN := {
	"Sen": "You", "Yürü: 1 kare": "Walk: 1 tile", "Uç: düz 3 kare": "Fly: 3 tiles straight", "GÜM!": "BAM!", "Sıra sende!": "Your turn!", "Rakibe dokun: GÜM!": "Tap your rival: BAM!", "Boğa koşacak!\n2 hamle kaldı": "The bull will charge!\n2 moves left",
	"Raunt 1": "Round 1", "Raunt 2": "Round 2", "Raunt 3": "Round 3", "Raunt 2\nKızgın Boğa": "Round 2\nAngry Bull", "Raunt 2\nKurbağa Kral": "Round 2\nFrog King",
	"Her yöne 3 kare uç!": "Fly 3 tiles any way!", "KAZANDIN!": "YOU WIN!", "Tekrar oyna": "Play again",
	"Rakibinin gidecek karesi kalmadı.": "Your rival has nowhere to go.", "Rakibini tahtadan düşürdün.": "You knocked your rival off.",
	"Altın · 90 puan": "Gold · 90 points", "Altın 80 · Dünya 5.": "Gold 80 · World #5", "Altın 65 · Dünya 7.": "Gold 65 · World #7",
	"Mağaza": "Shop", "Tavuğum": "My chicken", "Ana menü": "Home", "Sıralama": "Ranking", "Ayarlar": "Settings",
	"Tavuk": "Bird", "Renk": "Color", "Yüz": "Face", "Şapka": "Hat", "Fular": "Scarf", "Tema": "Theme", "VS": "VS",
	"Pamuk": "Fluffy", "Cesur": "Nugget",
}
const SCARVES := ["dots", "plaid", "stars", "hearts", "zigzag", "bowtie"]
var main; var online; var menu; var vs
var seq := 100
var theme := "sun"
var words := EN.duplicate()


func _initialize() -> void:
	run()


func secs(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame
		main._frames = 0 # the slow machine must not turn the effects off
		main._took = 0


func english() -> Array:
	var was := []
	for n in root.find_children("*", "", true, false):
		if not (n is Label or n is Button or n is Label3D) or not n.text or (n is CanvasItem and not n.is_visible_in_tree()):
			continue
		if words.has(n.text):
			was.append([n, n.text])
			n.text = words[n.text]
		elif n.text.to_lower() != n.text.to_upper(): # has letters
			push_error("no English for: " + n.text)
	return was


func save(called: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), called])


func shot(called: String, settle: float) -> void:
	main.turn_ends = Time.get_ticks_msec() + 60000
	await secs(settle)
	if vs.visible:
		vs._ends = Time.get_ticks_msec() + 2900
	main.turn_ends = Time.get_ticks_msec() + 7900
	await secs(.4)
	for c in root.find_children("*", "Chicken", true, false): # eyes open, also in the round pictures
		if c._anim and c._anim.current_animation == "idle":
			c._anim.seek(.2, true)
		if c.get_parent() is SubViewport:
			c.get_parent().render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	paused = true
	RenderingServer.render_loop_enabled = true
	await save(called + "_tr")
	var was := english()
	await save(called + "_en")
	for w in was:
		w[0].text = w[1]
	RenderingServer.render_loop_enabled = false
	paused = false
	print(called)


func snap(d: Dictionary) -> void:
	if main.mode:
		main.show_menu()
	seq += 1
	online.matches = 9 # no line of rules
	var me := {"name": "Pamuk", "loadout": {"color": "white", "neck": "scarf_red", "theme": theme, "versus": "istanbul"}, "rank": {"league": "gold", "points": 65, "goal": 100}, "place": 7}
	var foe := {"name": "Cesur", "loadout": {"color": "sky", "hat": "straw", "neck": "scarf_blue", "versus": "paris"}, "rank": {"league": "gold", "points": 80, "goal": 100}, "place": 5}
	online.snapshot.emit({"code": "KMZ4TR", "mode": "online", "seq": seq, "you": 0, "phase": "playing", "players": [me, foe], "score": [1, 0], "round": 2,
		"blocked": [1, 34, 16, 19, 31, 32, 4, 10], "bales": [1, 34, 16, 19], "pos": [26, 9], "turn": 0, "items": [], "shield": [0, 0], "wings": [false, false],
		"ms_left": 60000, "talk": [], "chat": true}.merged(d, true))


func dress(to: String) -> void:
	theme = to
	main.show_menu()
	online.profile.loadout.theme = to
	main.wear(online.profile.loadout)


func run() -> void:
	await process_frame
	online = root.get_node("Online")
	seed(7)
	for i in Chicken.catalog().items:
		words[i.name.tr] = i.name.en
	online.token = "x"
	online.profile = {"username": "Pamuk", "name": "Pamuk", "loadout": Chicken.outfit({"color": "white", "hat": "pirate", "neck": "scarf_red", "theme": "sun"}),
		"owned": SCARVES.map(func(id): return {"slot": "neck", "id": id}) + [{"slot": "hat", "id": "pirate"}], "rank": {"league": "gold", "points": 65, "goal": 100}, "played": 48, "won": 29, "place": 7, "crumbs": 420, "pearls": 35}
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	root.scaling_3d_scale = 1
	# Drawn only for a picture. Real time passes, so no --fixed-fps.
	RenderingServer.render_loop_enabled = false
	menu = main.menu
	vs = main.versus
	var scenes := {
		"hit": func(): snap({"pos": [26, 21], "blocked": [1, 34, 16, 19, 31, 32, 4, 10, 25]}); await shot("hit", 2.5),
		"eggs": func(): snap({"pos": [14, 4], "blocked": [1, 34, 16, 19, 3, 5, 9, 10, 8, 13, 20, 26, 27, 33, 31]}); await shot("eggs", 2.5),
		"bull": func():
			snap({"boss": {"kind": "bull", "at": 0, "goal": 35, "danger": [7, 14, 21, 28, 35], "wait": 2, "broken": []}, "items": [{"kind": "shield", "at": 22}, {"kind": "wings", "at": 18}]})
			await shot("bull", 4.),
		"power": func(): snap({"wings": [true, false], "shield": [2, 1], "items": [{"kind": "corn", "at": 8}, {"kind": "shield", "at": 24}]}); await shot("power", 4.),
		"wardrobe": func():
			main.show_menu()
			menu.open_wardrobe()
			menu._slot = "neck"
			menu._draw_wardrobe()
			for b in menu.get_node("%Slots").get_children():
				b.set_pressed_no_signal(b.text == menu.SLOTS.neck)
			await shot("wardrobe", 2.5),
		"versus": func(): snap({"phase": "starting", "mode": "ranked", "round": 0, "score": [0, 0]}); await shot("versus", 2.5),
		"win": func():
			snap({"mode": "ranked", "phase": "finished", "score": [2, 1], "round": 3, "chat": false, "result": {"winner": 0, "reason": "hit", "earned": [20, 8], "ranks": [{"league": "gold", "points": 90, "goal": 100}, {"league": "gold", "points": 60, "goal": 100}]}})
			while not main.stage.visible:
				await process_frame
			await shot("win", 4.),
		"night": func():
			dress("night")
			snap({"boss": {"kind": "frog", "at": 12, "goal": 15, "danger": [13, 14, 15], "wait": 1, "broken": [32]}, "items": [{"kind": "corn", "at": 27}]})
			words[main.get_node("%Message").text] = "Frog King will jump!\n1 move left"
			await shot("night", 4.),
		"lotus": func(): dress("lotus"); snap({}); await shot("lotus", 3.),
	}
	for s in OS.get_environment("SCENES").split(","):
		await scenes[s].call()
	print("DONE")
	quit()
