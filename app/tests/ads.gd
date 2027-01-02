extends SceneTree
## godot --headless --path app -s tests/ads.gd
## When ads load, show and pay, with stand-ins for the AdMob plugin.

var count := 0
var failures := 0


class Late extends Ads:
	var late := 0

	func now() -> int:
		return super() + late


class Sdk:
	signal on_initialization_complete(status: Dictionary)

	func set_request_configuration(_config: Dictionary, _devices: PackedStringArray) -> void:
		pass

	func initialize() -> void:
		on_initialization_complete.emit({})


class Shelf:
	var online := true
	var loads := 0
	var shows := 0

	func create() -> int:
		return 0

	func show(_id: int) -> void:
		shows += 1


class Breaks extends Shelf:
	signal on_interstitial_ad_loaded(id: int)
	signal on_interstitial_ad_failed_to_load(id: int, error: Dictionary)
	signal on_interstitial_ad_dismissed_full_screen_content(id: int)
	signal on_interstitial_ad_failed_to_show_full_screen_content(id: int, error: Dictionary)

	func load(_unit: String, _request: Dictionary, _keywords: PackedStringArray, id: int) -> void:
		loads += 1
		if online:
			on_interstitial_ad_loaded.emit(id)
		else:
			on_interstitial_ad_failed_to_load.emit(id, {})


class Videos extends Shelf:
	signal on_rewarded_ad_loaded(id: int)
	signal on_rewarded_ad_failed_to_load(id: int, error: Dictionary)
	signal on_rewarded_ad_user_earned_reward(id: int, item: Dictionary)
	signal on_rewarded_ad_dismissed_full_screen_content(id: int)
	signal on_rewarded_ad_failed_to_show_full_screen_content(id: int, error: Dictionary)
	var user := ""

	func load(_unit: String, _request: Dictionary, _keywords: PackedStringArray, id: int) -> void:
		loads += 1
		if online:
			on_rewarded_ad_loaded.emit(id)
		else:
			on_rewarded_ad_failed_to_load.emit(id, {})

	func set_server_side_verification_options(_id: int, options: Dictionary) -> void:
		user = options.user_id


class Consent:
	signal on_consent_info_updated_success
	signal on_consent_info_updated_failure(error: Dictionary)
	var status := 1
	var known := true

	func update(_request: Dictionary) -> void:
		if known:
			on_consent_info_updated_success.emit()
		else:
			on_consent_info_updated_failure.emit({})

	func get_consent_status() -> int:
		return status

	func get_privacy_options_requirement_status() -> int:
		return 2 if status > 1 else 1


class Forms:
	signal on_consent_form_load_success_listener(id: int)
	signal on_consent_form_dismissed(id: int, error: Dictionary)
	var shown := 0

	func load_consent_form() -> void:
		on_consent_form_load_success_listener.emit(0)

	func show(_id: int) -> void:
		shown += 1


func check(ok: bool, what: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAILED: ", what)


func _initialize() -> void:
	run.call_deferred()


func wait() -> void:
	for i in 4:
		await process_frame


func ads(breaks := Breaks.new(), videos := Videos.new(), asked := Consent.new(), forms := Forms.new()) -> Late:
	var made := Late.new()
	made.start({"break": "b", "video": "v"}, Sdk.new(), breaks, videos, asked, forms)
	await wait()
	return made


func run() -> void:
	var kept := FileAccess.get_file_as_string(Ads.COUNT) if FileAccess.file_exists(Ads.COUNT) else ""
	await rhythm()
	await video()
	await consent()
	await game()
	DirAccess.remove_absolute(Ads.COUNT)
	if kept:
		FileAccess.open(Ads.COUNT, FileAccess.WRITE).store_string(kept)
	check(count == 29, "every part ran to its end")
	print("ads: %d checks, %d failures" % [count, failures])
	quit(1 if failures else 0)


func rhythm() -> void:
	DirAccess.remove_absolute(Ads.COUNT)
	var breaks := Breaks.new()
	var made := await ads(breaks)
	check(range(5).map(func(_i: int) -> bool: return made.due(5)) == [false, false, false, false, true], "after the fifth match")
	made.show_break()
	check(breaks.shows == 1 and breaks.loads == 1, "nothing loads over an open ad")
	breaks.on_interstitial_ad_dismissed_full_screen_content.emit(0)
	await wait()
	check(breaks.loads == 2 and not made.due(5), "counts from the start again")
	check(not made.due(0), "0 is never")
	made.late = Ads.KEEP + 10
	check(not range(6).any(func(_i: int) -> bool: return made.due(5)), "a stale ad is not shown")
	await wait()
	check(breaks.loads == 3 and made.due(5), "a new one is")
	breaks = Breaks.new()
	breaks.online = false
	made = await ads(breaks)
	check(not made.due(5), "no network, no ad")
	await wait()
	breaks.online = true
	check(not made.due(5), "the next match tries again")
	await wait()
	check(made.due(5), "then it is there")
	var none := Ads.new()
	check(not none.due(1) and not none.can_watch() and not none.has_choices(), "without the plugin nothing happens")


func video() -> void:
	var videos := Videos.new()
	var made := await ads(Breaks.new(), videos)
	var paid := [0]
	made.watched.connect(func() -> void: paid[0] += 1)
	check(videos.loads == 0, "a video loads only when one is offered")
	made.load_video()
	await wait()
	check(made.video == Ads.READY, "ready")
	made.watch("ann")
	made.watch("ann")
	check(videos.shows == 1 and videos.user == "ann", "opens once and names the player")
	videos.on_rewarded_ad_dismissed_full_screen_content.emit(0)
	await wait()
	check(paid[0] == 0 and made.video == Ads.NONE, "closed early: nothing")
	for order: Array in [["on_rewarded_ad_user_earned_reward", "on_rewarded_ad_dismissed_full_screen_content"], ["on_rewarded_ad_dismissed_full_screen_content", "on_rewarded_ad_user_earned_reward"]]:
		paid[0] = 0
		made.load_video()
		await wait()
		made.watch("ann")
		for what: String in order:
			if what == "on_rewarded_ad_user_earned_reward":
				videos.emit_signal(what, 0, {})
			else:
				videos.emit_signal(what, 0)
			await wait()
		check(paid[0] == 1 and made.video == Ads.NONE, "watched, told in either order")
	videos.online = false
	made.load_video()
	await wait()
	check(made.video == Ads.NONE, "no network, no video")


func consent() -> void:
	var asked := Consent.new()
	asked.status = 2
	var forms := Forms.new()
	var breaks := Breaks.new()
	var made := await ads(breaks, Videos.new(), asked, forms)
	check(forms.shown == 1 and breaks.loads == 0 and not made.can_watch(), "nothing loads before the answer")
	check(made.has_choices(), "the answer can be changed in the settings")
	forms.on_consent_form_dismissed.emit(0, {})
	await wait()
	check(breaks.loads == 0, "closed without an answer: no ads")
	asked.status = 3
	forms.on_consent_form_dismissed.emit(0, {})
	await wait()
	check(breaks.loads == 1, "after the answer")
	var unknown := Consent.new()
	unknown.known = false
	unknown.status = 0
	breaks = Breaks.new()
	await ads(breaks, Videos.new(), unknown)
	check(breaks.loads == 1, "no form set up in AdMob: ads load")


func game() -> void:
	DirAccess.remove_absolute(Ads.COUNT)
	var breaks := Breaks.new()
	var videos := Videos.new()
	Ads._shared = await ads(breaks, videos)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait()
	var online := root.get_node("Online")
	for i in 5:
		main.mode = "bot"
		main.duel.reason = "blocked"
		main.score.assign([1, 1])
		check(not await main.ad_break(), "not between the rounds") if i == 0 else null
		main.score.assign([2, 1])
		main._on_back()
		check(not main.mode, "back in the menu") if i == 0 else null
	check(breaks.shows == 0, "a moment to put the finger away")
	await create_timer(1.3).timeout
	check(breaks.shows == 1 and not main.mode, "the ad opens over the menu")
	var before: Dictionary = online.profile
	online.token = "x"
	online.profile = before.merged({"ads": {"every": 5, "reward": 25, "left": 3, "user": "ann"}}, true)
	main.menu.open_shop()
	await wait()
	var button: Button = main.menu.get_node("%Watch")
	check(button.visible and not button.disabled and "+25" in button.text, "the shop offers a video")
	button.pressed.emit()
	check(videos.user == "ann" and button.disabled, "and shows it")
	online.token = ""
	online.profile = before
	main.free()
	Ads.close()
	var held := 0
	for plugin: Object in [Ads._shared._sdk, breaks, videos, Ads._shared._consent, Ads._shared._forms]:
		for sig: Dictionary in plugin.get_signal_list():
			held += plugin.get_signal_connection_list(sig.name).size()
	check(held == 0, "the plugin lets go of everything before the game ends")
	Ads._shared = null
