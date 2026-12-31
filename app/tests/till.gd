extends SceneTree
## godot --headless --path app -s tests/till.gd
## Buying İnci, with stand-ins for the phones' stores and for our server.

const WARES: PackedStringArray = ["pearls_100", "pearls_250"]

var count := 0
var failures := 0


class Play: ## the Google plugin
	signal connected
	signal query_product_details_response(r: Dictionary)
	signal query_purchases_response(r: Dictionary)
	signal on_purchase_updated(r: Dictionary)
	var ready := false
	var account := ""
	var owned := [] ## paid or pending, and not used up
	var answer := 0 ## of the next purchase

	func initPlugin() -> void:
		pass

	func isReady() -> bool:
		return ready

	func startConnection() -> void:
		ready = true
		connected.emit()

	func queryProductDetails(ids: PackedStringArray, _type: String) -> void:
		query_product_details_response.emit({"response_code": 0, "product_details": Array(ids).map(func(id: String) -> Dictionary:
			return {"product_id": id, "one_time_purchase_offer_details_list": [{"formatted_price": "₺" + id.get_slice("_", 1)}]})})

	func queryPurchases(_type: String, _suspended: bool) -> void:
		query_purchases_response.emit({"response_code": 0, "purchases": owned})

	func setObfuscatedAccountId(id: String) -> void:
		account = id

	func purchase(id: String, _option: String, _offer: String, _personal: bool) -> Dictionary:
		if answer == 7:
			return {"response_code": 7}
		if answer == 0 or answer == 2:
			owned.append({"purchase_state": 2 if answer else 1, "purchase_token": "t%d" % owned.size(), "product_ids": PackedStringArray([id])})
		on_purchase_updated.emit({"response_code": 0, "purchases": owned.slice(-1)} if answer in [0, 2] else {"response_code": answer})
		return {"response_code": 0}

	func consumePurchase(token: String) -> void:
		owned = owned.filter(func(p: Dictionary) -> bool: return p.purchase_token != token)


class Slip: ## Apple's transaction
	var transaction_id := 70
	var product_id := "pearls_100"
	var revocation_date := 0.0
	var finished := false

	func finish() -> void:
		finished = true


class Ware:
	var product_id := "pearls_100"
	var display_price := "₺29,99"


class Kit: ## Apple's plugin
	signal products_request_completed(products: Array, status: int)
	signal transaction_updated(t: Object)
	signal purchase_completed(t: Object, status: int, message: String)
	var slips := []

	func start() -> void:
		fetch_unfinished_transactions()

	func fetch_unfinished_transactions() -> void:
		for s: Slip in slips:
			if not s.finished:
				transaction_updated.emit(s)

	func request_products(_ids: PackedStringArray) -> void:
		products_request_completed.emit([Ware.new()], 0)


class Server extends Node: ## answers every call with the next of `answers`, the last one again and again
	var port := TCPServer.new()
	var answers := []
	var asked := []

	func _process(_dt: float) -> void:
		while port.is_connection_available():
			_serve(port.take_connection())

	func _serve(c: StreamPeerTCP) -> void:
		var got := ""
		while not "\r\n\r\n" in got or "Content-Length: " in got and got.get_slice("\r\n\r\n", 1).length() < int(got.get_slice("Content-Length: ", 1).get_slice("\r\n", 0)):
			await get_tree().process_frame
			c.poll()
			if c.get_available_bytes():
				got += c.get_string(c.get_available_bytes())
		asked.append(got.get_slice(" HTTP", 0) + " " + got.get_slice("\r\n\r\n", 1))
		var a: Array = answers.pop_front() if answers.size() > 1 else answers[0]
		var body := JSON.stringify(a[1])
		c.put_data(("HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [a[0], body.to_utf8_buffer().size(), body]).to_utf8_buffer())


func check(ok: bool, what: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAILED: ", what)


func _initialize() -> void:
	run.call_deferred()


func wait(frames := 4) -> void:
	for i in frames:
		await process_frame


func run() -> void:
	await google()
	await apple()
	await game()
	check(count == 31, "every part ran to its end")
	print("till: %d checks, %d failures" % [count, failures])
	quit(1 if failures else 0)


func google() -> void:
	var none := Till.new()
	none.open("ann", WARES)
	none.buy("pearls_100")
	check(not none.sells() and not none.busy, "without a store nothing is sold")
	var play := Play.new()
	var till := Till.new()
	var claims := []
	var ends := []
	till.claimed.connect(func(c: Dictionary) -> void: claims.append(c))
	till.stopped.connect(func(why: String) -> void: ends.append(why))
	till.start("google", Till.GooglePlay.new(play))
	check(not till.sells(), "not before somebody signs in")
	till.open("ann", WARES)
	await wait()
	check(till.sells() and till.prices.pearls_250 == "₺250", "the store's own prices")
	till.buy("pearls_100")
	check(till.busy, "one at a time")
	till.buy("pearls_250")
	await wait()
	check(play.account == "ann" and claims.size() == 1 and claims[0] == {"store": "google", "product": "pearls_100", "proof": "t0", "asked": true}, "the server hears of it")
	till.open("ann", WARES)
	await wait()
	check(claims.size() == 1, "once while it is being asked")
	till.settle(claims[0], false, true)
	check(not till.busy and play.owned.size() == 1, "without the pearls it stays with the store")
	till.open("ann", WARES)
	await wait()
	check(claims.size() == 2 and not claims[1].asked, "and is told again")
	till.settle(claims[1], true)
	check(play.owned.is_empty(), "then it is used up")
	for how: Array in [[1, ""], [3, "store_failed"], [2, "pending"], [7, "owed"]]:
		play.answer = how[0]
		till.buy("pearls_100")
		await wait()
		check(ends == [how[1]] and not till.busy, "ends with " + how[1])
		ends.clear()
	check(claims.size() == 2, "what is not paid is not told")
	play.owned[0].purchase_state = 1
	till.open("ann", WARES)
	await wait()
	check(claims.size() == 3, "paid later")
	till.settle(claims[2], false)
	till.open("ann", WARES)
	await wait()
	check(claims.size() == 3, "a refused one is not told again and again")
	till.open("bob", WARES)
	await wait()
	check(claims.size() == 4, "but another player may be the one")


func apple() -> void:
	var kit := Kit.new()
	kit.slips = [Slip.new(), Slip.new()]
	kit.slips[1].revocation_date = 5.0
	var till := Till.new()
	var claims := []
	var ends := []
	till.claimed.connect(func(c: Dictionary) -> void: claims.append(c))
	till.stopped.connect(func(why: String) -> void: ends.append(why))
	till.start("apple", Till.AppStore.new(kit))
	till.open("ann", WARES)
	check(till.prices == {"pearls_100": "₺29,99"}, "only what the store sells")
	check(claims.size() == 1 and claims[0].proof == "70" and claims[0].store == "apple", "one left from last time")
	check(kit.slips[1].finished and not kit.slips[0].finished, "a refunded one is closed")
	till.settle(claims[0], true)
	check(kit.slips[0].finished, "finished once the pearls are there")
	till.open("ann", WARES)
	check(claims.size() == 1, "and not told again")
	for how: Array in [[4, ""], [2, "store_failed"], [5, "pending"]]:
		kit.purchase_completed.emit(null, how[0], "")
	check(ends == ["", "store_failed", "pending"], "no purchase")
	var slip := Slip.new()
	slip.transaction_id = 71
	kit.purchase_completed.emit(slip, 0, "")
	check(claims.size() == 2 and claims[1].proof == "71", "bought")


func game() -> void:
	var play := Play.new()
	Till._shared = Till.new()
	Till._shared.start("google", Till.GooglePlay.new(play))
	var online := root.get_node("Online")
	Till._shared.claimed.connect(online._claim)
	var server := Server.new()
	server.port.listen(0, "127.0.0.1")
	root.add_child(server)
	var before: Dictionary = online.profile
	var kept := [online.url, online.token]
	var me: Dictionary = before.merged({"loadout": Chicken.outfit({}), "username": "Ann", "pearls": 0, "ads": {"every": 5}, "stores": ["google"], "account": "ann-account"}, true)
	server.answers = [[200, me]]
	online.url = "http://127.0.0.1:%d" % server.port.get_local_port()
	online.token = "x"
	online.profile = me
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait()
	var menu: Node = main.menu
	menu.open()
	menu.open_shop(menu._goods("pack")[0])
	await create_timer(.5).timeout
	var buy: Button = menu.get_node("%Buy")
	check(buy.text == "100 İnci al: ₺100" and not buy.disabled, "a pack with its price: " + buy.text)
	server.answers = [[503, {"error": "try"}], [200, me.merged({"pearls": 100, "owned": []}, true)]]
	server.asked.clear()
	buy.pressed.emit()
	await create_timer(1).timeout
	check(buy.disabled and play.owned.size() == 1, "waits while the server does not answer")
	await create_timer(3).timeout
	check(play.owned.is_empty() and online.profile.pearls == 100 and server.asked.size() == 2, "asked again, then paid")
	check("+100 İnci" in menu.get_node("%Say").text and "\"proof\":\"t0\"" in server.asked[1], "and the player reads it")
	menu._choose(menu._goods("pack")[-1])
	check("200 İnci daha" in buy.text and not buy.disabled, "too few pearls: " + buy.text)
	buy.pressed.emit()
	check(menu._offer.slot == "pack", "leads to the packs")
	online.profile.pearls = 300
	menu._choose(menu._goods("pack")[-1])
	server.answers = [[200, me.merged({"pearls": 0, "owned": [{"slot": "ads", "id": "free"}], "ads": {"every": 0}}, true)]]
	buy.pressed.emit()
	await create_timer(.5).timeout
	check(online.profile.ads.every == 0 and buy.disabled and buy.text == "Reklamsız oynuyorsun" and not online.profile.loadout.has("ads"), "no more ads: " + buy.text)
	main.free()
	online.url = kept[0]
	online.token = kept[1]
	online.profile = before
	online._save()
	Till._shared = null
