extends SceneTree
## godot --headless --path app -s tests/lesson.gd
## The lesson can be played to its end, by any of the moves it offers.

var main: Node
var failed := 0


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


## Waits until the lesson is at `step` and the player can act, or gives up.
func reaches(step: int) -> bool:
	var end := Time.get_ticks_msec() + 15_000
	while Time.get_ticks_msec() < end:
		if main.step == step and not main.busy and (main.duel.turn == 0 or main.get_node("%Ready").visible):
			return true
		await process_frame
	return false


func run() -> void:
	OS.set_environment("ORDEK_FRESH", "1")
	await process_frame
	var online := root.get_node("Online")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(390, 780)
	await process_frame
	var last := Lesson.STEPS.size() - 1
	for s: Dictionary in Lesson.STEPS.slice(0, last):
		if s.has("me"):
			var d := Lesson.board(s)
			check(not d.is_blocked(s.me) and not d.is_blocked(s.rival), "%s: a chicken stands on an egg" % s.title)
			for c: int in s.to if s.get("to") is Array else []:
				check(d.moves(0).has(c), "%s: %d is a move" % [s.title, c])
			for c in Lesson.moves(s, d):
				var after := Lesson.board(s)
				after.play(c)
				check(after.winner != 1, "%s: %d does not lose" % [s.title, c])
				check(after.reason == {"GÜM!": "hit", "Kaçacak yer bırakma": "stuck"}.get(s.title, ""), "%s: %d ends as the text says" % [s.title, c])
	for from: int in Lesson.moves(Lesson.STEPS[0], Lesson.board(Lesson.STEPS[0])):
		var d := Lesson.board(Lesson.STEPS[0])
		d.play(from)
		check(not Lesson.moves(Lesson.STEPS[1], d).is_empty() and not d.moves(0).has(d.pos[1]), "it can fly on from %d, not onto the rival" % from)

	main.score.assign([2, 0]) # a match with the bot is over
	main.welcome()
	check(main.score.max() == 0, "the lesson does not end the last match again")
	check(main.mode == "lesson", "a new player starts with the lesson")
	for step in last:
		if not await reaches(step):
			check(false, "step %d came" % step)
			break
		for i in 3:
			await process_frame
		var open: PackedInt32Array = main.open_moves()
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = true
		for c in main.duel.moves(0): # a move that this step does not teach
			if not open.has(c) and not main.busy and Array(open).all(func(o: int) -> bool: return absi(o % 6 - c % 6) > 1 or absi(o / 6 - c / 6) > 1):
				tap.position = main.camera.unproject_position(Board.at(c))
				root.push_input(tap, true)
				check(not main.busy, "step %d refuses %d" % [step, c])
		tap.position = main.camera.unproject_position(Board.at(open[-1]) + Vector3.UP * .1)
		root.push_input(tap, true)
		check(main.busy and main.duel.pos[0] == open[-1], "step %d takes a tap" % step)
	check(await reaches(last), "the last step came")
	check(online.taught and online.matches == 0, "the lesson is done, and is no match")
	check(main.get_node("%FirstMatch").is_visible_in_tree(), "it leads to a match")
	main._on_back()
	main.welcome()
	check(main.mode == "", "it does not start twice")
	main.menu.learn.emit()
	check(main.mode == "lesson", "it can be played again")
	main.start_match("easy")
	check(main.mode == "bot" and not main.get_node("%Lesson").visible and main.get_node("%Card").visible, "a match follows it")
	main.clear_round()
	print("failed: %d" % failed if failed else "ok")
	quit(mini(failed, 1))
