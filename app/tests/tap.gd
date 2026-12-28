extends SceneTree
## godot --headless --path app -s tests/tap.gd
## Every place that the board shows as a move takes a tap.

var main: Node
var failed := 0


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


## Whether a tap at `where`, with these cells blocked, moves the player there.
func goes(from: int, to: int, rival: int, gone: Array, where: Vector3) -> bool:
	main.place(Duel.from_server(gone, [from, rival] as Array[int], 0))
	main.show_state()
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = main.camera.unproject_position(where)
	root.push_input(tap, true)
	return main.busy and main.duel.pos[0] == to


func run() -> void:
	await process_frame
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_match("easy")
	main.versus.hide()
	for size: Vector2i in [Vector2i(390, 694), Vector2i(390, 870)]:
		root.size = size
		for i in 4:
			await process_frame
		for a in Duel.CELLS:
			for b in Duel.reach[a]:
				var others := Array(Duel.reach[a]).filter(func(c: int) -> bool: return c != b)
				check(goes(a, b, (a + 18) % Duel.CELLS if (a + 18) % Duel.CELLS != b else a, others, Board.at(b)), "%d to %d" % [a, b])
				for gone: Array in [others, []]: # as the only move, and among others
					for up: float in [.1, .6, 1.2, 1.55, 1.75]:
						check(goes(a, b, b, gone, Board.at(b) + Vector3.UP * up), "%d hits %d, tapped at height %.2f" % [a, b, up])
		check(not goes(14, 15, 15, Array(Duel.reach[14]).filter(func(c: int) -> bool: return c != 15), Board.at(16)), "a tap on another tile does nothing")
	main.clear_round()
	print("failed: %d" % failed if failed else "ok")
	quit(mini(failed, 1))
