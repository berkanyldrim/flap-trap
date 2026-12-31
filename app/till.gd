class_name Till
extends RefCounted
## Sells İnci through the phone's app store: Google Play or the App Store. It
## takes no money and gives nothing itself. A paid purchase goes to our server,
## which asks the store about it; only when the player has the pearls is the
## store told so. Until then the store names the purchase again at every start.
## Anywhere but on a phone nothing is sold. Setup: docs/STORE.md.

signal changed ## the prices came, or a purchase began or ended
signal claimed(claim: Dictionary) ## paid: `store`, `product` and `proof` for the server, `asked` when the player waits for it
signal stopped(why: String) ## no purchase came of it; "" when the player closed the store's window

static var _shared: Till

var store := "" ## the server's name for it, or "" where there is none
var prices := {} ## by product, as the store writes them
var busy := false
var _shop: Object
var _account := ""
var _told := {} ## the purchases that the server is asked about, or has refused


## One for the whole run.
static func shared() -> Till:
	if not _shared:
		_shared = Till.new()
		if Engine.has_singleton("GodotGooglePlayBilling"):
			_shared.start("google", GooglePlay.new(Engine.get_singleton("GodotGooglePlayBilling")))
		elif OS.has_feature("ios") and ClassDB.class_exists("StoreKitManager"):
			_shared.start("apple", AppStore.new(ClassDB.instantiate("StoreKitManager"))) # by name: only iPhone builds carry it
	return _shared


func start(called: String, shop: Object) -> void:
	store = called
	_shop = shop
	_shop.priced.connect(func(found: Dictionary) -> void:
		prices = found
		changed.emit())
	_shop.paid.connect(_on_paid)
	_shop.ended.connect(func(why: String) -> void:
		_rest()
		stopped.emit(why))


## A player is signed in: gets the prices, and the purchases still owed.
## account: whom the store should name to our server.
func open(account: String, products: PackedStringArray) -> void:
	if not _shop:
		return
	if account != _account:
		_account = account
		_told.clear()
	_shop.refresh(products)


func sells() -> bool:
	return _account != "" and not prices.is_empty()


func buy(product: String) -> void:
	if busy or not prices.has(product):
		return
	busy = true
	_told.clear() # one that was refused may be what the store answers with
	changed.emit()
	_shop.buy(product, _account)


## The server's answer to a claim. One that was not paid for stays with the store.
func settle(claim: Dictionary, paid: bool, again := false) -> void:
	if paid:
		_shop.finish(claim.proof)
	if again:
		_told.erase(claim.proof)
	if claim.asked:
		_rest()


func _on_paid(product: String, proof: String) -> void:
	if _told.has(proof):
		return
	_told[proof] = true
	claimed.emit({"store": store, "product": product, "proof": proof, "asked": busy})


func _rest() -> void:
	busy = false
	changed.emit()


## Google Play, through the Godot Foundation's plugin. Its signals come from
## the phone's own thread, so everything is deferred.
class GooglePlay:
	signal priced(found: Dictionary)
	signal paid(product: String, proof: String)
	signal ended(why: String)

	const OK_CODE := 0
	const CANCELLED := 1
	const ALREADY_OWNED := 7
	const PAID := 1
	const PENDING := 2

	var _sdk: Object
	var _wanted: PackedStringArray
	var _priced := false

	func _init(sdk: Object) -> void:
		_sdk = sdk
		_sdk.initPlugin()
		_sdk.connected.connect(_ask, CONNECT_DEFERRED)
		_sdk.query_product_details_response.connect(_on_details, CONNECT_DEFERRED)
		_sdk.query_purchases_response.connect(func(r: Dictionary) -> void: _take(r.get("purchases", [])), CONNECT_DEFERRED)
		_sdk.on_purchase_updated.connect(_on_bought, CONNECT_DEFERRED)

	func refresh(products: PackedStringArray) -> void:
		_wanted = products
		if _sdk.isReady():
			_ask()
		else:
			_sdk.startConnection()

	func buy(product: String, account: String) -> void:
		_sdk.setObfuscatedAccountId(account)
		var r: Dictionary = _sdk.purchase(product, "", "", false)
		if r.response_code != OK_CODE:
			_fail(r.response_code)

	## A pack can be bought again only once it is used up.
	func finish(proof: String) -> void:
		_sdk.consumePurchase(proof)

	func _ask() -> void:
		if not _priced:
			_sdk.queryProductDetails(_wanted, "inapp")
		_sdk.queryPurchases("inapp", false)

	func _on_details(r: Dictionary) -> void:
		var found := {}
		for p: Dictionary in r.get("product_details", []):
			var offers: Variant = p.one_time_purchase_offer_details_list
			if offers:
				found[p.product_id] = offers[0].formatted_price
		_priced = not found.is_empty()
		if _priced:
			priced.emit(found)

	func _on_bought(r: Dictionary) -> void:
		if r.response_code != OK_CODE:
			_fail(r.response_code)
		elif not _take(r.get("purchases", [])):
			ended.emit("pending") # for example to be paid in cash; it comes when it is

	func _take(bought: Array) -> bool:
		var any := false
		for p: Dictionary in bought:
			if p.purchase_state == PAID:
				any = true
				paid.emit(p.product_ids[0], p.purchase_token)
		return any

	func _fail(code: int) -> void:
		if code == ALREADY_OWNED: # paid before, but the server has not heard of it
			_sdk.queryPurchases("inapp", false)
			ended.emit("owed")
		else:
			ended.emit("" if code == CANCELLED else "store_failed")


## The App Store, through GodotApplePlugins.
class AppStore:
	signal priced(found: Dictionary)
	signal paid(product: String, proof: String)
	signal ended(why: String)

	enum { DONE, CANCELLED = 4, PENDING = 5 }

	var _kit: Object
	var _products := {}
	var _open := {} ## transactions that are not finished
	var _started := false

	func _init(kit: Object) -> void:
		_kit = kit
		_kit.products_request_completed.connect(_on_products)
		_kit.transaction_updated.connect(_take)
		_kit.purchase_completed.connect(func(t: Object, status: int, _message: String) -> void:
			if status == DONE:
				_take(t)
			else:
				ended.emit({CANCELLED: "", PENDING: "pending"}.get(status, "store_failed")))

	func refresh(products: PackedStringArray) -> void:
		if _started:
			_kit.fetch_unfinished_transactions()
		else:
			_started = true
			_kit.start() # this fetches them too
		if not _products:
			_kit.request_products(products)

	func buy(product: String, account: String) -> void:
		var whom: Object = ClassDB.class_call_static("StoreProductPurchaseOption", "app_account_token", account)
		_kit.purchase_with_options(_products[product], Array([whom], TYPE_OBJECT, "StoreProductPurchaseOption", null))

	func finish(proof: String) -> void:
		if _open.has(proof):
			_open[proof].finish()
			_open.erase(proof)

	func _on_products(list: Array, _status: int) -> void:
		var found := {}
		for p: Object in list:
			_products[p.product_id] = p
			found[p.product_id] = p.display_price
		if found:
			priced.emit(found)

	func _take(t: Object) -> void:
		if t.revocation_date > 0: # refunded: nothing is owed
			t.finish()
			return
		_open[str(t.transaction_id)] = t
		paid.emit(t.product_id, str(t.transaction_id))
