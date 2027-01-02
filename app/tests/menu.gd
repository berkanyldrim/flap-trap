extends SceneTree
## godot --headless --path app -s tests/menu.gd
## The world is drawn only where a chicken shows, and the history lists matches.

var failed := 0


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func run() -> void:
	OS.set_environment("ORDEK_FRESH", "1")
	await process_frame
	var online := root.get_node("Online")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var menu: Control = main.menu
	await main.prepare(func() -> void: pass)
	check(not root.disable_3d and main._kept.is_empty(), "the home screen shows the chicken, and the match is not ready yet")
	menu.open_shop()
	var page: Control = menu.get_node("%Page")
	check(root.disable_3d, "the shop rests the world")
	check(page.visible and page.color.a == 1 and page.get_global_rect().encloses(root.get_visible_rect()), "the shop is a page that covers the whole screen")
	check(main.chickens[0].process_mode == Node.PROCESS_MODE_DISABLED and OS.low_processor_usage_mode, "nothing moves behind it")
	menu.open_wardrobe()
	check(not root.disable_3d and not page.visible, "the wardrobe shows the chicken")
	check(main.chickens[0].process_mode == Node.PROCESS_MODE_INHERIT and not OS.low_processor_usage_mode, "and it moves")
	menu.open_settings()
	check(root.disable_3d, "the settings rest the world")
	for sheet in ["Board", "FriendSheet", "WaitSheet", "AccountSheet"]:
		menu.show_sheet(menu.get_node("%" + sheet))
		check(page.visible and root.disable_3d, sheet + " is a page")
	main.start_match("easy")
	check(main.chickens[0].process_mode == Node.PROCESS_MODE_INHERIT and not OS.low_processor_usage_mode, "a match started from a page moves")
	check(not root.disable_3d, "the first VS screen makes the match ready")
	await main.armed
	check(root.disable_3d and main.versus.visible and not main._kept.is_empty(), "then the world rests behind it")
	main.versus.hide()
	await process_frame
	check(not root.disable_3d and main.duel.boss != "", "the match shows")
	main.start_match("hard")
	check(root.disable_3d, "no later VS screen draws the world")
	main.versus.hide()
	await process_frame

	online.history.clear()
	for i in 60:
		online.remember(i % 2 == 0, "easy")
		online.history[0].at += i # not all in one second
	check(online.history.size() == 50 and not online.history[0].won, "the last fifty are kept, the newest first")
	main.show_menu()
	menu.open_history()
	await process_frame
	var rows := menu.get_node("%Rows").get_children()
	check(rows.size() == 50 and rows[0].get_node("Row/Points").text == "Kaybettin" and "Bot" in rows[0].get_node("Row/Name").text, "the history lists them")
	check(menu.back() and menu.get_node("%Settings").visible, "and leads back to the settings")
	online.history.clear()
	menu.open_history()
	check(menu.get_node("%BoardNote").visible, "an empty history says so")
	var now := Time.get_unix_time_from_system()
	check([menu.ago(now), menu.ago(now - 125), menu.ago(now - 7300), menu.ago(now - 200000)] == ["az önce", "2 dk önce", "2 saat önce", "2 gün önce"], "how long ago")
	main.clear_round()
	print("failed: %d" % failed if failed else "ok")
	quit(mini(failed, 1))
