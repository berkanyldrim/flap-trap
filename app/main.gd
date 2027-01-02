extends Node3D
## The board, and the match on it: against the bot on this phone, or online,
## where the server decides and this only shows what it says.

signal armed ## everything that a match shows is ready

const WINS := 2
const BOT := {"color": "brown", "hat": "straw", "neck": "scarf_red"} # as on the server
const MAX_WIDTH := 480.0
const TAKEN := { # what an item does, for the player and for the rival
	"wings": ["Her yöne 3 kare uç!", "%s altın kanat aldı"],
	"shield": ["İlk tehlikede korunursun", "%s kalkan aldı"],
	"corn": ["Bir hamle daha yap!", "%s bir daha oynuyor"],
}
const UNPAID := { # why the server gave nothing for a match, beside the day's limit
	"short": "Rakibin hemen bıraktı, bu maç sayılmadı",
	"again": "Bu rakiple bugünlük bu kadar, maç sayılmadı",
}
const TURN_MS := 10_000.0 ## for a move, as on the server
const LESSONS := 3 ## so many matches show how to move
const SPEED := "user://speed.cfg"
const WEEK := 7 * 24 * 3600
const LIMITS := [55.0, 40.0, 40.0, 30.0] ## frames a second under which the next step of ease_off is due
const MENU_CELL := 20 ## where the player's chicken stands behind the menu

var mode := "" ## "" in the menu, "bot", "lesson", or a mode of the server
var level := "medium"
var duel: Duel
var names: Array[String] = ["Sen", "Bot"]
var score: Array[int] = [0, 0]
var first := 0
var step := 0 ## of the lesson
var straw := 0 ## the bales of a match with the bot
var busy := false ## a move is playing out
var game := 0 ## goes up with every round, so a wait from an older one can tell
var chickens: Array[Chicken] = []
var shake := 0.0
var latest := {} ## the server's newest state of an online match
var shown_round := 0
var sent_seq := 0 ## the state our last move answered; anything up to it is old news
var turn_ends := 0
var _rest := Transform3D() ## the camera when nothing shakes it
var _aim := Transform3D() ## where it glides to in the menu
var _guide := false ## the key to the marks is shown
var _climbed := 0 ## the round after which the league bar moved
var _you := Label3D.new() ## a sign over the player's chicken
var _slow := 0 ## how many effects are off, because the phone could not keep up
var _kept: Array[PackedScene] = [] ## what a match brings in, loaded once
var _late := 0 ## how many times in a row it was too slow
var _frames := 0
var _took := 0.0
var _still := false ## the phone asks for less motion
var _alike := false ## the two chickens have one colour
var _note := "" ## what the last move picked up
var _got := "" ## and its kind
var _begun := false ## the menu is ready, and boot.gd is done with it
var _arming := false
var _party := 0 ## the round whose end is celebrated

@onready var board: Board = $Board
@onready var boss: Boss = $Boss
var _boss := randi() % Duel.BOSSES.size() ## the last one the bot matches had
@onready var stage: Stage = $Stage
@onready var camera: Camera3D = $Camera
@onready var top: Control = %Top
@onready var low: Control = %Low
@onready var menu: Menu = %Menu
@onready var versus: Versus = %Versus
@onready var talk: Talk = %Talk


func _ready() -> void:
	randomize()
	add_child(Sound.new())
	%Mute.pressed.connect(func() -> void:
		Sound.turn(not Sound.effects)
		show_sound())
	_still = DisplayServer.accessibility_should_reduce_animation() == 1
	for i in 2:
		chickens.append(Chicken.new())
		add_child(chickens[i])
	_you.text = "Sen"
	_you.font_size = 64
	_you.outline_size = 24
	_you.pixel_size = .006
	_you.modulate = Color("ffce2e")
	_you.outline_modulate = Color("12444b")
	_you.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_you)
	%Next.pressed.connect(_on_next)
	%Again.pressed.connect(_on_next)
	%ToMenu.pressed.connect(_on_back)
	%Help.pressed.connect(func() -> void:
		_guide = not _guide
		show_state())
	%Skip.pressed.connect(_on_back)
	%LessonHome.pressed.connect(_on_back)
	%FirstMatch.pressed.connect(func() -> void: start_match("easy"))
	%Stay.pressed.connect(func() -> void: %Leave.hide())
	%Quit.pressed.connect(_quit_match)
	%Join.pressed.connect(func() -> void:
		show_menu()
		menu.sign_in_first(Callable()))
	%Back.pressed.connect(_on_back)
	talk.chickens = chickens
	talk.use(%EmoteButton, %ChatButton)
	talk.emote.connect(_on_emote)
	talk.text.connect(func(line: String) -> void:
		var wrong := await Online.tell("say", {"text": line})
		if wrong:
			talk.refused(line, Menu.PROBLEMS.get(wrong, Menu.PROBLEMS.offline)))
	talk.block.connect(func() -> void: _shun(["block"]))
	talk.report.connect(func() -> void: _shun(["report", "block"]))
	menu.play_bot.connect(start_match)
	menu.learn.connect(start_lesson)
	menu.arranged.connect(fit)
	menu.arranged.connect(show_world)
	menu.visibility_changed.connect(show_world)
	menu.petted.connect(_on_petted)
	menu.spun.connect(func(by: float) -> void: chickens[0].facing += by)
	menu.released.connect(func() -> void:
		if not menu.dressing():
			chickens[0].facing = 0)
	menu.look_changed.connect(wear)
	menu.preview.connect(func(loadout: Dictionary) -> void: versus.open_briefly(loadout, BOT))
	Online.profile_changed.connect(func() -> void: # the server may know a newer look
		if not mode and not menu.dressing():
			wear(Online.profile.loadout))
	Online.snapshot.connect(_on_snapshot)
	Online.room_closed.connect(_on_room_closed)
	Online.cut_off.connect(func() -> void:
		if online():
			show_state())
	get_tree().quit_on_go_back = false
	get_viewport().scaling_3d_scale = minf(1, 900.0 / DisplayServer.window_get_size().x)
	var speed := ConfigFile.new()
	if not OS.has_environment("ORDEK_FRESH") and speed.load(SPEED) == OK:
		var slow: int = speed.get_value("speed", "slow", 0)
		# After a week it tries one step less: the phone may only have been hot.
		if Time.get_unix_time_from_system() - speed.get_value("speed", "at", 0) > WEEK:
			slow -= 1
			keep_speed(slow)
		while _slow < mini(LIMITS.size(), slow):
			ease_off()
		$Sun.shadow_enabled = _slow < 4
	# A board game needs no 120 frames a second: a strong phone stays cool.
	var rate := DisplayServer.screen_get_refresh_rate()
	if rate >= 100:
		Engine.max_fps = roundi(rate / 2)
	versus.visibility_changed.connect(show_world)
	get_viewport().size_changed.connect(fit)
	top.resized.connect(fit)
	low.resized.connect(fit)
	show_menu()


## The player's own look: the chicken's clothes and the theme of everything else.
func wear(loadout: Dictionary) -> void:
	chickens[0].wear(loadout)
	if Look.of(loadout) != Look.current:
		Look.paint(Look.of(loadout))
		Look.dress(self)
		_you.font = Look.loud()
		boss.use_font(_you.font)
		stage.use_font(_you.font)


func show_menu() -> void:
	mode = ""
	clear_round()
	Online.unwatch()
	duel = Duel.new()
	board.reset(duel)
	board.mark(0, 0, [])
	boss.follow(duel)
	wear(Online.profile.loadout)
	chickens[0].stand(Board.at(MENU_CELL))
	chickens[0].facing = 0
	chickens[1].hide()
	_you.hide()
	versus.hide()
	%Leave.hide()
	$Panels.hide()
	menu.open()
	fit()
	_rest = _aim


## The world is the heaviest thing to draw: it rests behind the VS screen and
## the pages of the menu, where nothing in it moves either.
func show_world() -> void:
	var waits := versus.visible and mode != "" and not _kept # its first match is made ready there
	if _begun and waits:
		arm()
	get_viewport().disable_3d = _begun and not waits and (versus.visible or not mode and not menu.shows_chicken())
	var page := _begun and not mode and not menu.shows_chicken()
	for thing: Node in [board, boss, stage, $Garden, $Extra, $Motes] + chickens:
		thing.process_mode = PROCESS_MODE_DISABLED if page else PROCESS_MODE_INHERIT
	$Vignette.visible = not page
	$Sun.directional_shadow_max_distance = 26.0 if mode else 9.0 # the menu looks at one chicken from near
	OS.low_processor_usage_mode = page # a page is drawn again only when something on it changes
	if not mode:
		RenderingServer.set_default_clear_color($Air.environment.background_color)


## Draws what the menu shows, while boot.gd covers the screen: a phone prepares
## each effect the first time it sees it, and that must not happen on a tap.
## `done` is called after each kind of paint, and twice more.
func prepare(done: Callable) -> void:
	await get_tree().process_frame # the menu, the sky and the glow
	await get_tree().process_frame
	done.call()
	await _paint(range(Paints.KINDS.size()).filter(func(i: int) -> bool: return i not in Paints.LATE), done)
	_begun = true
	show_world()
	done.call()


## Draws these kinds of paint out of sight, one a frame, so that a bar can move.
func _paint(kinds: Array, done: Callable) -> void:
	const SCRAPS := 1 << 19 # a layer that nothing else is on
	var seen := camera.cull_mask
	var casting: int = $Sun.shadow_caster_mask
	camera.cull_mask = SCRAPS
	$Sun.shadow_caster_mask = SCRAPS
	$Sun.layers |= SCRAPS # or the camera takes the scraps for unlit, and other shaders with them
	var at := 0
	var many := 1
	while at < kinds.size():
		var since := Time.get_ticks_msec()
		var scraps := Node3D.new()
		add_child(scraps)
		scraps.global_transform = camera.global_transform.translated_local(Vector3(0, 0, -8))
		for i in mini(many, kinds.size() - at):
			var scrap := Paints.scrap(kinds[at])
			for n: GeometryInstance3D in scrap.get_children():
				n.layers = SCRAPS
			scraps.add_child(scrap)
			at += 1
			done.call()
		await get_tree().process_frame
		await get_tree().process_frame # drawn by now
		scraps.queue_free()
		many = Paints.pace(many, since)
	camera.cull_mask = seen
	$Sun.shadow_caster_mask = casting


## The same for what only a match shows, so that no move waits for it.
func arm(done := func() -> void: pass) -> void:
	if _arming:
		return
	_arming = true
	await _paint(Paints.LATE, done)
	var all := Node3D.new()
	add_child(all)
	for other: Node3D in [chickens[0]._dome, _you, boss._counts[0], board._target]:
		all.add_child(other.duplicate())
		all.get_child(-1).show()
		if other is Label3D:
			all.get_child(-1).text = "1"
	await get_tree().process_frame
	await get_tree().process_frame
	done.call()
	var kept: Array[PackedScene] = []
	for path in ["models/wings", "models/shield", "models/corn", "models/splat", "models/stars", "models/egg", "models/bale", "models/stone", "models/dust", "models/plumes"] + Duel.BOSSES.map(func(b: String) -> String: return "models/" + b):
		kept.append(load("res://%s.scn" % path))
		all.add_child(kept[-1].instantiate())
	for look in Mark.LOOKS.size():
		all.add_child(Mark.new())
		all.get_child(-1).put(0, look)
	for bits: CPUParticles3D in all.find_children("*", "CPUParticles3D", true, false):
		bits.emitting = true
	stage.show()
	stage.get_node("Model/confetti").emitting = true
	for i in 3:
		await get_tree().process_frame
	all.queue_free()
	stage.close()
	fit()
	_kept = kept
	show_world()
	done.call()
	armed.emit()


func _on_petted() -> void:
	if chickens[0].happy():
		Sound.play("cluck%d" % randi_range(1, 3), .1)


func show_sound() -> void:
	%Mute.icon = preload("res://icons/sound.svg") if Sound.effects else preload("res://icons/sound_off.svg")
	%Mute.accessibility_name = "Sesi kapat" if Sound.effects else "Sesi aç"


func enter_match(kind: String, called: Array[String], looks: Array) -> void:
	mode = kind
	names = called
	show_sound()
	for i in 2:
		chickens[i].wear(looks[i])
		chickens[i].show()
		[%MyFace, %RivalFace][i].draw_chicken(looks[i])
	# Two chickens of one colour are hard to tell apart.
	var default: Dictionary = Chicken.catalog()["default"]
	_alike = looks[0].get("color", default.color) == looks[1].get("color", default.color)
	%Me.get_node("Row/Box/Name").text = names[0]
	%Rival.get_node("Row/Box/Name").text = names[1]
	menu.close()
	talk.begin(kind == "bot")
	_guide = kind != "lesson" and Online.matches < LESSONS
	if kind != "lesson":
		Online.count_match()
	%Leave.hide()
	$Panels.show()
	fit()


## Stops whatever still plays out.
func clear_round() -> void:
	game += 1
	busy = false
	shake = 0
	Engine.time_scale = 1
	set_stage(false)


## The first thing a new player sees is how to play.
func welcome() -> void:
	if not Online.taught and menu.idle():
		start_lesson()


func start_lesson() -> void:
	score = [0, 0] # of the last match with the bot
	enter_match("lesson", ["Sen", "Bot"], [Online.profile.loadout, BOT])
	if _begun and not _kept:
		var veil: ColorRect = $Vignette/Veil
		veil.color = $Air.environment.background_color
		veil.modulate.a = 1
		veil.show()
		if _arming:
			await armed
		else:
			await arm()
		veil.hide()
		if mode != "lesson": # left meanwhile
			return
	teach(0)


func teach(which: int) -> void:
	step = which
	var now: Dictionary = Lesson.STEPS[step]
	if now.has("me"):
		place(Lesson.board(now))
	elif step < Lesson.STEPS.size() - 1: # goes on where the last step ended
		duel.turn = 0
	else:
		Online.end_lesson()
	%LessonTitle.text = now.title
	%LessonText.text = now.text
	%LessonIcon.visible = now.has("icon")
	if now.has("icon"):
		%LessonIcon.texture = load("res://icons/%s.%s" % [now.icon, "png" if now.has("boss") else "svg"])
		%LessonIcon.self_modulate = Color(now.get("tint", "ffffff"))
	%Powers.visible = now.has("items")
	%Ready.visible = step == Lesson.STEPS.size() - 1
	%Skip.visible = not %Ready.visible
	show_state()


## The player did what the step asked for.
func learned() -> void:
	duel.turn = 1 # corn leaves the turn with the player
	show_state()
	%LessonTitle.text = "Harika!"
	if await wait(1.6 if duel.reason else .9, game):
		teach(step + 1)


func start_match(with: String) -> void:
	level = with
	score = [0, 0]
	first = randi() % 2
	straw = Duel.new_bales()
	enter_match("bot", ["Sen", "Bot"], [Online.profile.loadout, BOT])
	place(Duel.new(first, straw))
	var id := game
	versus.open_briefly(Online.profile.loadout, BOT)
	await versus.hidden
	if _begun and not _kept:
		await armed
	if id == game: # not left meanwhile
		start_round()


func start_round() -> void:
	if score.max() == WINS:
		score = [0, 0]
		straw = Duel.new_bales()
	var next := Duel.new(first, straw)
	first = 1 - first
	_boss = (_boss + 1) % Duel.BOSSES.size()
	next.enter(Duel.BOSSES[_boss])
	next.drop()
	place(next)
	next_turn()


func place(there: Duel) -> void:
	clear_round()
	duel = there
	board.reset(duel)
	boss.follow(duel)
	for i in 2:
		chickens[i].stand(Board.at(duel.pos[i]))
	_note = ""
	show_gear()
	face_off()


## The powers that the chickens hold.
func show_gear() -> void:
	for i in 2:
		chickens[i].hold(duel.wings[i], duel.shield[i])


## A finished match is left: now and then for an ad, which opens over the menu
## so that no match runs behind it.
func ad_break() -> bool:
	if duel.reason == "" or not (latest.phase == "finished" if online() else score.max() == WINS):
		return false
	var every: int = Online.profile.get("ads", {}).get("every", Chicken.catalog().ads.every)
	if not Ads.shared().due(every):
		return false
	show_menu()
	menu.say("Kısa bir reklam geliyor…")
	await get_tree().create_timer(1.0).timeout # so that a second tap does not land on it
	if not mode:
		menu.say("")
		Ads.shared().show_break()
	return true


func _on_next() -> void:
	if await ad_break():
		return
	if mode == "bot":
		start_round()
	elif mode == "friend":
		show_menu()
	else:
		var again := mode
		show_menu()
		menu.seek(again)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if versus.visible and not mode:
			versus.hide()
		elif versus.visible and online():
			return # five seconds, and leaving would lose the match
		elif mode:
			_on_back()
		elif not menu.back():
			get_tree().quit()


func _on_back() -> void:
	if %Leave.visible:
		%Leave.hide()
	elif talk.back():
		return
	elif online() and latest.phase != "finished":
		%Leave.show()
		if not _still:
			%Sheet.pivot_offset = %Sheet.size / 2
			create_tween().tween_property(%Sheet, "scale", Vector2.ONE, .25).from(Vector2.ONE * .8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_quit_match()


func _quit_match() -> void:
	if await ad_break():
		return
	if online():
		Online.leave()
	elif mode == "lesson":
		Online.end_lesson()
	show_menu()


# ---- talk ----

func _on_emote(id: String) -> void:
	if online():
		Online.tell("say", {"emote": id})
	else:
		talk.pop({"seat": 0, "emote": id})
	var against_bot: bool = not online() or in_seats(latest.players)[1].has("bot")
	if against_bot and randf() < .6:
		var here := mode
		await get_tree().create_timer(randf_range(.8, 1.8)).timeout
		if mode == here and not versus.visible:
			talk.pop({"seat": 1, "emote": Talk.EMOTES.keys().pick_random()})


func _shun(calls: Array) -> void:
	for call: String in calls:
		var wrong := await Online.tell(call)
		if wrong:
			talk.say(Menu.PROBLEMS.get(wrong, Menu.PROBLEMS.offline))
			return
	talk.back()
	%Message.text = "Oyuncu engellendi." if calls.size() == 1 else "Şikâyetin bize ulaştı, oyuncu engellendi."


# ---- online ----

func online() -> bool:
	return mode not in ["", "bot", "lesson"]


## Seats are the server's; on the screen the player is always 0.
func seat(server_seat: float) -> int:
	return int(server_seat) if latest.you == 0 else 1 - int(server_seat)


func in_seats(pair: Array) -> Array:
	return pair if latest.you == 0 else [pair[1], pair[0]]


func _on_snapshot(s: Dictionary) -> void:
	var only_talk: bool = online() and s.code == latest.code and s.seq == latest.seq
	latest = s
	if only_talk:
		take_talk()
		return
	if s.phase == "waiting":
		menu.waiting(s)
		return
	turn_ends = Time.get_ticks_msec() + int(s.ms_left)
	var players := in_seats(s.players)
	if not online():
		shown_round = 0
		sent_seq = 0
		enter_match(s.mode, [players[0].name, players[1].name], players.map(func(p: Dictionary) -> Dictionary: return p.loadout))
		place(Duel.from_server(s.blocked, [8, 27] as Array[int], 0, {}, [], [0, 0], [false, false], s.bales)) # until the first round, which never comes if the rival leaves
	take_talk()
	if s.phase == "starting":
		versus.open(players, s.mode == "ranked", int(s.ms_left))
		return
	versus.hide()
	if not busy:
		follow()


func take_talk() -> void:
	var lines: Array = latest.talk.map(func(l: Dictionary) -> Dictionary: return l.merged({"seat": seat(l.seat)}, true))
	talk.take(lines, latest.chat, latest.get("quiet", false), latest.phase == "finished")


## Moves the board towards the server's newest state: plays the last move when
## that is all that is missing, and otherwise jumps there.
func follow() -> void:
	var s := latest
	if s.seq <= sent_seq:
		return
	var there := Duel.from_server(s.blocked, [int(in_seats(s.pos)[0]), int(in_seats(s.pos)[1])] as Array[int], seat(s.turn), s.get("boss", {}), s.items, in_seats(s.shield), in_seats(s.wings), s.bales)
	var last: Variant = s.get("last")
	if s.round != shown_round:
		shown_round = s.round
		place(there)
	elif last and not duel.reason and duel.turn == seat(last.seat) and duel.pos[duel.turn] == int(last.from) and duel.moves(duel.turn).has(int(last.to)):
		play(int(last.to))
		return
	elif s.round and (duel.pos != there.pos or duel.blocked != there.blocked or duel.boss_at != there.boss_at):
		place(there)
	elif duel.danger != there.danger: # the boss has chosen
		duel.goal = there.goal
		duel.danger = there.danger
		duel.boss_wait = there.boss_wait
		boss.aim(duel)
	duel.items = there.items
	board.serve(duel.items)
	score.assign(in_seats(s.score))
	if s.get("result") and not duel.reason:
		duel.reason = s.result.reason
		duel.winner = seat(s.result.winner)
		pose_end()
	show_state()


func _on_room_closed() -> void:
	if not mode:
		menu.room_closed()
	elif latest.phase != "finished":
		show_menu()
		menu.say("Maç kapandı.")


## Each chicken looks at its rival, but turned enough for its face to be seen.
func face_off() -> void:
	for i in 2:
		var d := (Board.at(duel.pos[1 - i]) - Board.at(duel.pos[i])).normalized()
		chickens[i].facing = atan2(d.x * .7, d.z * .5 + .9)
		chickens[i].calm(duel.moves(i).size() < 3)


func next_turn() -> void:
	if mode == "lesson":
		learned()
		return
	show_state()
	if mode == "bot" and not duel.reason and duel.turn == 1:
		bot_turn()


func bot_turn() -> void:
	var id := game
	var here := duel
	var strength := level
	var answer: Array[int] = []
	# The hard bot thinks long enough to drop frames, so it does not think on this thread.
	var task := WorkerThreadPool.add_task(func() -> void: answer.append(here.choose(strength)))
	await get_tree().create_timer(.7).timeout
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if id == game:
		play(answer[0])


func play(to: int) -> void:
	var id := game
	var me := duel.turn
	var from := duel.pos[me]
	var lair := duel.boss_at
	var end := duel.goal
	var aimed := duel.danger
	var got: String = duel.items.get(to, "")
	if busy or not duel.play(to):
		return
	busy = true
	_note = ""
	_got = ""
	show_state()
	var chicken := chickens[me]
	var a := Board.at(from)
	var b := Board.at(to)
	var fly := Duel.is_fly(from, to)
	var walk := not fly and duel.reason != "hit" # it jumps on a rival
	var time := .85 if fly else .62 if walk else .42
	var leaves := time * .6 if walk else .18 # when it is off the tile, after the crouch
	if duel.shield[me] != Duel.RAISED: # moving used it up
		chicken.lower()
	chicken.facing = atan2(b.x - a.x, b.z - a.z)
	chicken.act("fly" if fly else "walk" if walk else "hop")
	Sound.play("fly" if fly else "cluck%d" % randi_range(1, 3), .08)
	chicken.travel(b, .12, time, 1.55 if fly else 0.0 if walk else .45)
	if not await wait(.12, id):
		return
	board.push(from, -.5 if walk else -1.6)
	if fly:
		board.burst(chicken.new_plumes(), a + Vector3.UP * .5)
	if not await wait(leaves, id):
		return
	board.lay(from)
	Sound.play("lay", .06)
	board.shock(a, .2 if walk else .5)
	if not await wait(time - leaves, id):
		return
	if walk:
		chicken.calm()
	else:
		chicken.act("land")
	board.push(to, -2.6 if fly else -.6 if walk else -1.5)
	board.shock(b, 1.0 if fly else .25 if walk else .6)
	board.wave(b, 1.0 if fly else .5)
	Sound.play("land" if fly else "step", .08)
	if fly:
		board.dust(b)
	if got:
		board.take(to)
		Sound.play(got)
		_got = got
		_note = TAKEN[got][0] if me == 0 else TAKEN[got][1] % names[1]
	show_gear()
	if duel.reason == "hit":
		if not await knock_off(chickens[1 - me], b, b - a, id):
			return
	elif not await wait(.3, id):
		return
	if duel.danger == aimed:
		boss.aim(duel)
	elif not await boss_strikes(lair, end, Duel.cells(aimed), id):
		return
	busy = false
	if duel.reason:
		if mode == "bot":
			score[duel.winner] += 1
			if score.max() == WINS:
				Online.remember(duel.winner == 0, level)
		pose_end()
	else:
		face_off()
		if mode == "bot": # online the server aims
			duel.aim()
			boss.aim(duel)
			duel.drop()
			board.serve(duel.items)
	next_turn()
	if online():
		follow()


## The boss strikes `cells`: tiles break, and whoever it catches is thrown off. A
## shield throws it back when it would land on one.
func boss_strikes(from: int, end: int, cells: PackedInt32Array, id: int) -> bool:
	var a := Boss.home(from)
	var b := Boss.home(end)
	var thrown := end != duel.boss_at
	if thrown:
		b = b.move_toward(a, .8) if duel.boss == "bull" else b + Vector3.UP * 1.05
	var hurt: Chicken = chickens[1 - duel.winner] if duel.reason == "boss" else null
	var where := Board.at(duel.pos[1 - duel.winner]) if hurt else b
	boss.aim(duel) # takes the old marks away
	boss.strike(b, cells)
	if duel.boss in ["frog", "mole"] and not thrown:
		board.push(from, -2)
		board.drop(from)
	if from != Duel.NONE:
		board.dust(a)
		board.shock(a, .9)
	if hurt and cells.has(duel.pos[duel.winner]) and not duel.saved.has(duel.winner): # both are in its way, but the winner jumps clear
		var lucky := duel.pos[duel.winner]
		chickens[duel.winner].act("fly")
		chickens[duel.winner].travel(Board.at(lucky), .1, Boss.TIME, 1.4, .75 if lucky == duel.boss_at else 0.0)
	# The boss reaches a loser on its way before the end of it.
	if not await wait(Boss.TIME * (minf(1, a.distance_to(where) / a.distance_to(b)) if hurt and duel.boss in ["bull", "frog"] else 1.0), id):
		return false
	Sound.play("stone" if duel.boss == "crow" else "land")
	for i in duel.saved:
		chickens[i].block()
	if thrown:
		boss.bounce(Boss.home(duel.boss_at))
	board.wave(b if from != Duel.NONE else Board.at(cells[0]), 1)
	for cell in cells if duel.boss == "crow" else PackedInt32Array([end]):
		board.push(cell, -3)
		board.shock(Board.at(cell), 1.2)
		if duel.boss != "crow":
			board.dust(Board.at(cell))
		elif duel.broken >> cell & 1 and (not hurt or cell != duel.pos[duel.winner]):
			board.drop(cell)
	if hurt:
		return await knock_off(hurt, where, where - a, id)
	return await wait(.25, id)


## The loser tumbles off the board, head first into the lawn.
func knock_off(chicken: Chicken, from: Vector3, push: Vector3, id: int) -> bool:
	# In front of the board or behind it: the sides are out of the picture.
	var side := Vector3(clampf(from.x + signf(push.x) * .7, -2.6, 2.6), Board.GROUND, 3.95 if from.z > -1 else -3.95)
	chicken.hold(false, 0)
	chicken.act("fall")
	chicken.travel(side, 0, .95, 2)
	board.burst(chicken.new_plumes(18), from + Vector3.UP * .6)
	pop_hit()
	Sound.play("hit")
	Input.vibrate_handheld(60)
	if not _still:
		shake = .14
		Engine.time_scale = .3
		await get_tree().create_timer(.35, true, false, true).timeout
		if id != game:
			return false
		Engine.time_scale = 1
	Sound.play("fall")
	if not await wait(.85, id):
		return false
	chicken.soak()
	board.burst(chicken.new_splash(), side)
	if not _still:
		shake = .12
	return await wait(.6, id)


func pop_hit() -> void:
	var hit: Label = %Hit
	hit.pivot_offset = hit.size / 2
	hit.modulate.a = 1
	hit.scale = Vector2.ONE * (1.0 if _still else .2)
	var t := create_tween()
	t.tween_property(hit, "scale", Vector2.ONE, .4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(hit, "modulate:a", 0, .3).set_delay(.7)


## False if another round started meanwhile, and the caller must stop.
func wait(time: float, id: int) -> bool:
	await get_tree().create_timer(time).timeout
	return id == game


func pose_end() -> void:
	chickens[duel.winner].facing = 0
	chickens[duel.winner].act("win")
	if not duel.reason in ["hit", "boss"]:
		chickens[1 - duel.winner].act("sad")
	# After the last round the egg waits for the stage.
	if latest.phase == "finished" if online() else score.max() == WINS:
		return
	if not duel.reason in ["hit", "boss"]:
		chickens[1 - duel.winner].egg(.4)


## A won match ends on the stage, a moment after its last move.
func celebrate() -> void:
	if _party == game:
		return
	_party = game
	var id := game
	if not await wait(1.7, id):
		return
	var veil: ColorRect = $Vignette/Veil
	veil.color = $Air.environment.background_color
	veil.modulate.a = 0
	veil.show()
	var t := create_tween()
	t.tween_property(veil, "modulate:a", 1, .22)
	t.tween_callback(func() -> void:
		if id == game:
			set_stage(true)
			stage.open(chickens, duel.winner, names, _still)
			if duel.winner == 0: # an egg breaks on a loser's head
				Sound.play("won")
			fit()
			show_state())
	t.tween_property(veil, "modulate:a", 0, .4)
	t.tween_callback(veil.hide)


## Shows the stage in place of the board, or the board again.
func set_stage(on: bool) -> void:
	for n: Node3D in [board, $Garden, $Extra]:
		n.visible = not on
	$Shafts.visible = not on and _slow < 1
	var lesson := mode == "lesson"
	_you.visible = (_alike or lesson) and not on
	%Ribbon.visible = not on
	for panel: Control in [%Help, %Card, %Talks]:
		panel.visible = not on and not lesson
	%Back.visible = not lesson
	%Skip.visible = lesson
	%Lesson.visible = lesson
	%Gap.visible = on
	%Outcome.visible = on
	%EndCard.visible = on
	if on:
		boss.hide()
	elif stage.visible:
		stage.close()
		fit()


# ---- panels ----

func show_state() -> void:
	var over := duel.reason != "" and not busy
	var mine := open_moves() if my_turn() else PackedInt32Array()
	board.mark(duel.pos[0], duel.pos[1], mine, duel.danger)
	%Score.text = "%d – %d" % score
	%Title.text = Boss.WORDS[duel.boss].name if duel.boss else ""
	%Title.text = "Raunt %d" % maxi(1, shown_round if online() else score[0] + score[1] + int(not over)) + ("\n" + %Title.text if duel.boss else "")
	if mode == "lesson":
		%Title.text = "Öğretici %d/%d" % [step + 1, Lesson.STEPS.size()]
	%Boss.visible = duel.boss != ""
	if duel.boss:
		%Boss.texture = load("res://icons/boss_%s.png" % duel.boss)
	for i in 2:
		var panel: PanelContainer = [%Me, %Rival][i]
		Look.light_up(panel, not duel.reason and duel.turn == i)
		var line: Node = panel.get_node("Row/Box/Line")
		line.get_node("Moves").text = str(duel.moves(i).size())
		line.get_node("Moves").accessibility_name = "%d hamle" % duel.moves(i).size()
		for n in WINS:
			line.get_node("Egg%d" % (n + 1)).self_modulate = Color.WHITE if score[i] > n else Color(1, 1, 1, .3)
	if over and score.max() == WINS:
		celebrate()
		show_outcome()
	show_clock()
	%Key.visible = _guide and not stage.visible
	%Next.visible = over and not stage.visible and mode == "bot" and score.max() < WINS
	var icon: Texture2D
	var alarm := false
	if over:
		say(ending())
	elif online() and Online.cut:
		say("Bağlantın koptu, yeniden bağlanıyor…")
	elif my_turn():
		if mine.has(duel.pos[1]):
			say("Rakibe dokun: GÜM!")
			icon = preload("res://icons/hit.svg")
		elif _got == "corn" and _note:
			say(_note)
		elif duel.danger:
			say("%s\n%d hamle kaldı" % [Boss.WORDS[duel.boss].warn, duel.boss_wait])
			icon = %Boss.texture
			alarm = true
		elif _note:
			say(_note)
		elif duel.wings[0]:
			say(TAKEN.wings[0])
			icon = preload("res://icons/item_wings.png")
		else:
			say("Sıra sende!")
	elif duel.reason:
		say("GÜM!" if duel.reason == "hit" else Boss.WORDS[duel.boss].now if duel.reason == "boss" else "")
	elif duel.turn == 1:
		say(_note if _note else "%s düşünüyor…" % names[1])
	if _got and %Message.text == _note:
		icon = load("res://icons/item_%s.png" % _got)
	%MessageIcon.texture = icon
	%MessageIcon.visible = icon != null
	%Message.add_theme_font_size_override("font_size", 15 if alarm else 17)
	%Pill.theme_type_variation = "Alarm" if alarm else "Pill"


func say(text: String) -> void:
	%Message.text = text


## The end of a match: who won, what it did to the league, and what it paid.
func show_outcome() -> void:
	var won := duel.winner == 0
	var finished: bool = online() and latest.phase == "finished"
	%Verdict.text = "KAZANDIN!" if won else "KAYBETTİN"
	%Final.text = "%d – %d" % score
	%Why.text = why()
	%Again.text = "Menüye dön" if mode == "friend" else "Tekrar oyna"
	%ToMenu.visible = mode != "friend"
	%Join.visible = won and mode == "bot" and not Online.token and Online.url != ""
	var earned: int = in_seats(latest.result.earned)[0] if finished and latest.result.get("earned") else 0
	var capped: bool = finished and latest.result.get("earned") and not earned and (won or duel.reason != "forfeit")
	%Prize.visible = earned > 0 or capped
	%Icon.visible = earned > 0
	%PrizeText.text = "+%d" % earned if earned else UNPAID.get(latest.result.get("unpaid", "") if finished else "", "Bugünkü kırıntı sınırına ulaştın")
	%PrizeText.accessibility_name = "+%d Ekmek kırıntısı" % earned if earned else %PrizeText.text
	%PrizeText.add_theme_font_size_override("font_size", 26 if earned else 16)
	%Ladder.visible = finished and mode == "ranked"
	%Up.hide()
	if not %Ladder.visible:
		return
	var was: Dictionary = in_seats(latest.players)[0].rank
	if not latest.result.get("ranks"):
		%League.text = "Lig puanın hesaplanıyor…"
		%LeagueBadge.texture = Online.league_badge(was)
		%Gain.text = ""
		Online.fill(%ClimbBar, was)
		return
	var now: Dictionary = in_seats(latest.result.ranks)[0]
	var moved: bool = now.league != was.league
	%Gain.text = "" if moved else "%+d" % (now.points - was.points)
	%Gain.add_theme_color_override("font_color", Look.color("good") if won else Color("d63a40"))
	%UpText.text = "%s ligine %s" % [Online.league_name(now), "çıktın!" if won else "düştün"]
	if not stage.visible or _climbed == game:
		return
	_climbed = game
	var show_now := func() -> void:
		%League.text = "%s · %d puan" % [Online.league_name(now), now.points]
		%LeagueBadge.texture = Online.league_badge(now)
		Online.fill(%ClimbBar, now)
		%Up.visible = moved
	show_now.call()
	if _still or not was.has("goal"):
		return
	%Up.hide()
	%LeagueBadge.texture = Online.league_badge(was)
	Online.fill(%ClimbBar, was)
	var id := game
	var t := create_tween()
	t.tween_property(%ClimbBar, "value", now.points if not moved else was.goal if won else 0, .8).set_delay(.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		if id == game:
			show_now.call()
			%LeagueBadge.pivot_offset = %LeagueBadge.size / 2)
	t.tween_property(%LeagueBadge, "scale", Vector2.ONE, .35).from(Vector2.ONE * 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func ending() -> String:
	return "%s %s" % [why(), "Raunt senin!" if duel.winner == 0 else "Raunt rakibin."]


func why() -> String:
	var won := duel.winner == 0
	match duel.reason:
		"hit":
			return "Rakibini tahtadan düşürdün." if won else "Rakibin üstüne kondu."
		"stuck":
			return "Rakibinin gidecek karesi kalmadı." if won else "Gidecek karen kalmadı."
		"boss":
			return Boss.WORDS[duel.boss]["won" if won else "lost"]
		"forfeit":
			return "Rakibin maçı bıraktı." if won else "Üç kez süren doldu."
	return ""


## Online every move has a time limit; it runs around the picture of whoever is
## to move, whose picture is larger too.
func show_clock() -> void:
	var runs := online() and not busy and not duel.reason and not versus.visible
	var left := maxf(0, turn_ends - Time.get_ticks_msec())
	for i in 2:
		var face: Face = [%MyFace, %RivalFace][i]
		var on: bool = duel.turn == i and not duel.reason
		face.left = clampf(left / TURN_MS, 0, 1) if runs and on else -1.0
		face.pivot_offset = face.size / 2
		var size_ := 1.12 if on else 1.0
		if face.left >= 0 and left < 3000 and not _still:
			size_ += .05 * absf(sin(left * .006))
		face.scale = Vector2.ONE * size_ # the row sets it back whenever it is laid out
	if runs and duel.turn == 0 and left < 3000 and my_turn():
		say("Acele et! %d" % ceili(left / 1000))


func my_turn() -> bool:
	return mode != "" and not versus.visible and not busy and not duel.reason and duel.turn == 0 and not (online() and Online.cut)


## Where the player may go now.
func open_moves() -> PackedInt32Array:
	return Lesson.moves(Lesson.STEPS[step], duel) if mode == "lesson" else duel.moves(0)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and my_turn()):
		return
	var cell_px := camera.unproject_position(Vector3(.5, 0, 0)).distance_to(camera.unproject_position(Vector3(-.5, 0, 0)))
	var pick := -1
	var near := maxf(26, cell_px * .6)
	for to in open_moves():
		var foot := camera.unproject_position(Board.at(to) + Vector3.UP * .1)
		var d := foot.distance_to(event.position)
		if to == duel.pos[1]: # the whole rival counts, up to the badge over its head
			d = Geometry2D.get_closest_point_to_segment(event.position, foot, camera.unproject_position(board.badge())).distance_to(event.position)
			if d < cell_px * .4: # the badge hangs over the tile behind; the hit wins the round
				pick = to
				break
		if d < near:
			near = d
			pick = to
	if pick < 0:
		return
	if online():
		var seq: int = latest.seq
		sent_seq = seq
		send(seq, pick)
	play(pick)


## The move is already on the screen; if the server refuses it, go back.
func send(seq: int, to: int) -> void:
	if not await Online.move(seq, to) and online() and sent_seq == seq:
		sent_seq = 0
		if not busy:
			follow()


# ---- camera ----

## Turns effects off while the picture stays under 55 frames a second, and draws
## fewer pixels under 40. Twice in a row, so that one hiccup does not count.
func keep_up(dt: float) -> void:
	if _slow == LIMITS.size() or dt > .5 or get_viewport().disable_3d or versus.visible or not _begun: # a scene being loaded says nothing, nor does a world that is not drawn
		return
	_frames += 1
	_took += dt
	if _frames < 120 and _took < 3: # a very slow phone need not wait for 120 frames
		return
	var rate := _frames / _took
	_late = _late + 1 if rate < LIMITS[_slow] else 0
	if _late == 2:
		_late = 0
		ease_off()
		if _slow == 1 and rate < 30: # far off: the effects alone will not do
			ease_off()
		keep_speed(_slow)
	_frames = 0
	_took = 0


## The next start need not find out again.
func keep_speed(slow: int) -> void:
	var speed := ConfigFile.new()
	speed.set_value("speed", "slow", slow)
	speed.set_value("speed", "at", Time.get_unix_time_from_system())
	speed.save(SPEED)


## The shadows, the last step, go at the next start: to draw without them the
## phone has to prepare every paint again.
func ease_off() -> void:
	_slow += 1
	match _slow:
		1:
			$Air.environment.glow_enabled = false
			$Shafts.hide()
			$Motes.hide()
		2, 3:
			get_viewport().scaling_3d_scale *= .8


func _process(dt: float) -> void:
	keep_up(dt)
	_you.position = chickens[0].position + Vector3.UP * 1.5
	show_clock()
	shake = maxf(0, shake - dt * .3)
	if not mode:
		_rest = _aim if _still else _rest.interpolate_with(_aim, 1 - exp(-9 * dt))
	camera.transform = _rest.translated(Vector3(randf_range(-shake, shake), randf_range(-shake, shake), 0))


## Keeps the panels off the notch and the board as large as fits between them.
func fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var px := view.x / DisplayServer.window_get_size().x
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var window := Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var phone := OS.has_feature("mobile")
	top.offset_top = 10 + (maxf(0, safe.position.y - window.position.y) * px if phone else 0.0)
	low.offset_bottom = -12 - (maxf(0, window.end.y - safe.end.y) * px if phone else 0.0)
	menu.offset_top = top.offset_top
	menu.offset_bottom = low.offset_bottom
	var half := minf(view.x - 24, MAX_WIDTH) / 2
	for panel in [top, low, menu]:
		panel.offset_left = -half
		panel.offset_right = half
	talk.fit(half, low.offset_bottom, low.position.y - view.y)

	if not mode: # the player's chicken, whole, in the space that the menu leaves
		var room := menu.free_space()
		if not menu.shows_chicken() or room.size.y < 60: # or not laid out yet
			return
		camera.fov = 42
		var unit := 2 * tan(deg_to_rad(21)) / view.y # at a distance of 1
		var away := maxf(1.64 / (unit * room.size.y), 1.75 / (unit * view.x))
		var from := Vector3(0, 1.7, 5.2).normalized()
		_aim = Transform3D(Basis.looking_at(-from), Board.at(MENU_CELL) + Vector3(0, .72, 0) + from * away)
		_aim.origin += _aim.basis.y * (room.get_center().y - view.y / 2) * unit * away
		return
	if stage.visible: # both stands, with the arch behind them
		camera.fov = 42
		var away := Vector3(0, .16, 1) * maxf(7, 2.05 / tan(deg_to_rad(21)) / view.aspect())
		_rest = Transform3D(Basis.looking_at(-away), Vector3(.12, 1.1, 0) + away)
		return
	var upper := top.position.y + top.size.y
	var lower := view.y - (low.size.y + 8 if mode == "lesson" else 118.0) + low.offset_bottom
	camera.fov = 42 if view.x < view.y else 34
	var dist := 6.0
	while dist < 32:
		dist *= 1.02
		var at := Vector3(0, dist * .72, dist * .694)
		_rest = Transform3D(Basis.looking_at(-at), at)
		camera.transform = _rest
		var box := Rect2(camera.unproject_position(Vector3(-3.15, 0, 2.6)), Vector2.ZERO)
		for p in [Vector3(3.15, 0, 2.6), Vector3(-3.45, .1, 3.45), Vector3(3.45, .1, 3.45), Vector3(3, .9, -3)]:
			box = box.expand(camera.unproject_position(p))
		if box.size.x < view.x - 8 and box.size.y < lower - upper:
			# Slide the picture so the board sits midway between the panels.
			var unit := 2 * at.length() * tan(deg_to_rad(camera.fov) / 2) / view.y
			_rest.origin += _rest.basis.y * ((upper + lower) / 2 - box.get_center().y) * unit
			return
